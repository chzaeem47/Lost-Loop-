import { getMessaging } from "firebase-admin/messaging";
import { notifyOwner } from "./services/match_push.js";
// Run as a standalone Node process, never import into server.js.
import { createHash } from "node:crypto";
import { db } from "./config/firebase.js";
import { scoreListingPair } from "./services/matching.service.js";
import { fingerprintListingPhotos, compareListingPhotos } from "./services/photo_matching.service.js";

const active = new Map();
const cache = new Map();
const pending = new Set();
let busy = false;

async function photos(item) {
    const urls = Array.isArray(item.imageUrls) ? item.imageUrls.slice(0, 2) : [];
    if (!urls.length) return [];
    const key = JSON.stringify(urls);
    const saved = cache.get(item.id);
    if (saved?.key === key && saved.until > Date.now()) return saved.photos;
    const result = await fingerprintListingPhotos({ imageUrls: urls });
    if (active.get(item.id) === item) {
        cache.set(item.id, {
            key, photos: result.fingerprints,
            until: result.failed ? Date.now() + 60000 : Infinity
        });
    }
    if (result.failed) console.warn("Some photos unavailable. Using available evidence.");
    return result.fingerprints;
}

// Historical observations only. Revalidate both revisions before future delivery.
async function saveStrongPair(source, row) {
    const [lost, found] = source.type === "lost"
        ? [source, row.item] : [row.item, source];
    const id = createHash("sha256")
        .update(JSON.stringify([lost.id, found.id])).digest("hex");
    const ref = db.collection("listingMatches").doc(id);
    const listings = db.collection("listings");
    const outcome = await db.runTransaction(async tx => {
        const a = await tx.get(listings.doc(lost.id));
        const b = await tx.get(listings.doc(found.id));
        if (!a.exists || !b.exists ||
            !a.updateTime.isEqual(lost.revision) ||
            !b.updateTime.isEqual(found.revision)) return "stale";
        const left = { ...a.data(), id: a.id };
        const right = { ...b.data(), id: b.id };
        const score = scoreListingPair(left, right);
        if (left.type !== "lost" || right.type !== "found" ||
            !score.eligible || score.decision !== "strong_candidate") return "skipped";

        const previous = await tx.get(ref);
        const old = previous.data();
        const same = old?.lostRevision?.isEqual?.(a.updateTime) &&
            old?.foundRevision?.isEqual?.(b.updateTime);
        if (same && old.rankScore >= row.rankScore) return "unchanged";
        const record = {
            lostId: a.id, foundId: b.id,
            lostRevision: a.updateTime, foundRevision: b.updateTime,
            textScore: score.score, rankScore: row.rankScore,
            visual: row.visual, decision: score.decision,
            observedAt: a.readTime
        };
        if (previous.exists) {
            tx.update(ref, record);
            return "updated";
        }
        tx.create(ref, { ...record, createdAt: a.readTime });
        return "created";
    });
    if (process.env.LOSTLOOP_MATCH_PUSH === "1" &&
        ["created","updated","unchanged"].includes(outcome)) {
        try {
            await notifyOwner(db, getMessaging(), id, lost.id, found.id);
        } catch (error) {
            console.warn("Push check failed", error.code ?? "unknown");
        }
    }
    return outcome;
}

async function match(source) {
    const ranked = [];
    for (const item of active.values()) {
        if (item.type === source.type) continue;
        const result = scoreListingPair(source, item);
        if (result.eligible && result.score >= 50) {
            ranked.push({ item, result });
        }
    }
    ranked.sort((a, b) => b.result.score - a.result.score ||
        a.item.id.localeCompare(b.item.id));
    const shortlist = ranked.slice(0, 3);
    const first = shortlist.length ? await photos(source) : [];
    const output = [];
    for (const { item, result } of shortlist) {
        if (active.get(source.id) !== source) return;
        if (active.get(item.id) !== item) continue;
        const visual = first.length ?
            compareListingPhotos(first, await photos(item)) : null;
        if (active.get(source.id) !== source) return;
        if (active.get(item.id) !== item) continue;
        const bonus = visual?.evidence === "exact_image" ? 5 :
            visual?.evidence === "near_duplicate" ? 3 : 0;
        output.push({
            item,
            textScore: result.score,
            visual: visual?.evidence ?? "unavailable",
            rankScore: Math.min(100, result.score + bonus),
            decision: result.decision
        });
    }
    if (active.get(source.id) !== source) return;
    for (const row of output) {
        if (row.decision !== "strong_candidate") continue;
        if (active.get(source.id) !== source) return;
        if (active.get(row.item.id) !== row.item) continue;
        const status = await saveStrongPair(source, row);
        console.log("Pair storage:", status);
    }
    const candidates = output.filter(row => active.get(row.item.id) === row.item)
        .sort((a, b) => b.rankScore - a.rankScore)
        .map(({ item, ...scores }) => ({ candidateId: item.id, ...scores }));
    console.log(JSON.stringify({ listingId: source.id, candidates }));
}

async function drain() {
    if (busy) return;
    busy = true;
    try {
        while (pending.size) {
            const id = pending.values().next().value;
            pending.delete(id);
            const source = active.get(id);
            if (!source) continue;
            try {
                await match(source);
            } catch {
                console.error("Matching failed for listing", id);
            }
        }
    } finally {
        busy = false;
    }
}

let initial = true;
const stop = db.collection("listings").where("status", "==", "active")
    .onSnapshot(snapshot => {
        for (const change of snapshot.docChanges()) {
            const doc = change.doc;
            if (change.type === "removed") {
                active.delete(doc.id);
                pending.delete(doc.id);
                cache.delete(doc.id);
                continue;
            }
            const item = { ...doc.data(), id: doc.id, revision: doc.updateTime };
            active.set(doc.id, item);
            // Optional catch-up scans only one side of each lost/found pair.
            if (!initial || (process.argv.includes("--catch-up") && item.type === "lost")) {
                pending.add(doc.id);
            }
        }
        if (initial) console.log("Matching ready. Active listings:", active.size);
        initial = false;
        void drain();
    }, error => {
        console.error("Listing listener stopped", error.code ?? "unknown");
        process.exit(1);
    });

process.once("SIGINT", () => { stop(); process.exit(0); });
