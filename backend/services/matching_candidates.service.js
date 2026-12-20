import { scoreListingPair } from "./matching.service.js";

function validId(id) {
    return typeof id === "string" &&
        id.trim().length > 0 &&
        !id.includes("/") &&
        id !== "." &&
        id !== "..";
}

// Extract the fields required for matching.
function listingFromSnapshot(doc) {
    const data = doc.data();

    return {
        id: doc.id,
        ownerId: data.ownerId,
        type: data.type,
        status: data.status,
        title: data.title,
        description: data.description,
        category: data.category,
        location: data.location,
        latitude: data.latitude,
        longitude: data.longitude,
        incidentDate: data.incidentDate,

        imageUrls: Array.isArray(data.imageUrls)
            ? data.imageUrls
                .filter(url => typeof url === "string")
                .slice(0, 2)
            : [],
    };
}

// Retrieve and score matching candidates.
export async function findMatchingCandidates(
    db,
    listingId,
    { pageSize = 50, afterId = null } = {}
) {

    // Validate arguments.
    if (
        !validId(listingId) ||
        (afterId !== null && !validId(afterId))
    ) {
        throw new TypeError("Invalid listing ID or cursor.");
    }

    if (
        !Number.isInteger(pageSize) ||
        pageSize < 1 ||
        pageSize > 100
    ) {
        throw new RangeError(
            "pageSize must be between 1 and 100."
        );
    }

    const listings = db.collection("listings");

    // Retrieve the original listing.
    const sourceDoc = await listings.doc(listingId).get();

    if (!sourceDoc.exists) {
        return {
            status: "not_found",
            source: null,
            candidates: [],
            nextCursor: null,
            scanned: 0,
        };
    }

    const source = listingFromSnapshot(sourceDoc);

    // Ensure the original listing is eligible.
    if (
        source.status !== "active" ||
        !["lost", "found"].includes(source.type) ||
        typeof source.ownerId !== "string" ||
        !source.ownerId.trim() ||
        typeof source.title !== "string" ||
        !source.title.trim()
    ) {
        return {
            status: "ineligible",
            source: null,
            candidates: [],
            nextCursor: null,
            scanned: 0,
        };
    }

    // Lost items are compared with found items, and vice versa.
    const oppositeType =
        source.type === "lost" ? "found" : "lost";

    let query = listings
        .where("type", "==", oppositeType)
        .where("status", "==", "active")
        .orderBy("__name__");

    // Continue from the previous batch when necessary.
    if (afterId !== null) {
        query = query.startAfter(afterId);
    }

    const snapshot = await query
        .limit(pageSize + 1)
        .get();

    const page = snapshot.docs.slice(0, pageSize);

    const candidates = [];

    // Compare each listing using our Phase 10.2 algorithm.
    for (const doc of page) {

        const listing = listingFromSnapshot(doc);

        const matching = scoreListingPair(
            source,
            listing
        );

        if (!matching.eligible) {
            continue;
        }

        candidates.push({
            listing,
            matching,
        });
    }

    // Sort candidates by highest matching score.
    candidates.sort((a, b) =>
        b.matching.score - a.matching.score ||
        (
            a.listing.id < b.listing.id
                ? -1
                : a.listing.id > b.listing.id
                    ? 1
                    : 0
        )
    );

    return {
        status: "ok",
        source,
        candidates,
        scanned: page.length,

        nextCursor:
            snapshot.docs.length > pageSize
                ? page.at(-1).id
                : null,
    };
}