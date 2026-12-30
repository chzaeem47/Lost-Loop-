import { createHash, randomUUID } from "node:crypto";
import { scoreListingPair } from "./matching.service.js";

export function tokenKey(token) {
  return createHash("sha256").update(token).digest("hex");
}

// One registration per token, owned by the currently authenticated account.
export function registerDevice(db) {
  return async (req, res) => {
    const { token, action } = req.body ?? {};
    if (typeof token !== "string" || !/^[a-zA-Z0-9_:.\-]{40,4096}$/.test(token)
        || !["register","remove"].includes(action)) return res.sendStatus(400);
    const ref = db.collection("matchDevices").doc(tokenKey(token));
    const uid = req.user.uid;
    try {
      await db.runTransaction(async tx => {
        const old = await tx.get(ref);
        if (action === "remove") {
          if (old.data()?.uid === uid) tx.delete(ref);
        } else {
          tx.set(ref, { uid, token, rich: req.body.rich === true, refreshedAt: old.readTime });
        }
      });
      res.sendStatus(204);
    } catch { res.sendStatus(503); }
  };
}

// Only server-side Admin SDK reads these private collections.
function currentMatch(m, a, b, uid) {
  const x = a.data(), y = b.data();
  return !!(m && x && y && x.ownerId === uid &&
      x.type === "lost" && y.type === "found" &&
      m.lostId === a.id && m.foundId === b.id &&
      m.decision === "strong_candidate" &&
      m.lostRevision?.isEqual?.(a.updateTime) &&
      m.foundRevision?.isEqual?.(b.updateTime) &&
      scoreListingPair({...x,id:a.id},{...y,id:b.id}).decision === "strong_candidate");
}

async function blocked(tx, db, a, b) {
  const users = db.collection("users");
  const [left,right] = await tx.getAll(
    users.doc(a).collection("blocked").doc(b),
    users.doc(b).collection("blocked").doc(a)
  );
  return left.exists || right.exists;
}

export function openMatch(db) {
  return async (req, res) => {
    const id = req.body?.matchId;
    if (typeof id !== "string" || !/^[a-f0-9]{64}$/.test(id))
      return res.sendStatus(400);
    try {
      const foundId = await db.runTransaction(async tx => {
        const pair = await tx.get(db.collection("listingMatches").doc(id));
        const m = pair.data();
        if (!m) return null;
        const listings = db.collection("listings");
        const [a,b] = await tx.getAll(listings.doc(m.lostId), listings.doc(m.foundId));
        if (!currentMatch(m,a,b,req.user.uid)) return null;
        if (await blocked(tx,db,a.data().ownerId,b.data().ownerId)) return null;
        return b.id;
      });
      if (!foundId) return res.sendStatus(404);
      res.json({ listingId: foundId });
    } catch {
      res.sendStatus(503);
    }
  };
}

// Each pair/device has its own claim, independent of which listing triggered it.
export async function notifyOwner(db, messaging, pairId, lostId, foundId) {
  const listings = db.collection("listings");
  const lost = listings.doc(lostId), found = listings.doc(foundId);
  const pair = db.collection("listingMatches").doc(pairId);
  // The inbox is independent of permission, device count and delivery retries.
  const owner = await db.runTransaction(async tx => {
    const [p,a,b] = await tx.getAll(pair,lost,found);
    const uid = a.data()?.ownerId, item = b.data();
    if (!uid || !currentMatch(p.data(),a,b,uid) ||
        await blocked(tx,db,uid,item.ownerId)) return null;
    const ref = db.collection("users").doc(uid).collection("matchInbox").doc(pairId);
    const before = await tx.get(ref);
    const score = scoreListingPair({...a.data(),id:a.id},{...item,id:b.id});
    const url = item.imageUrls?.[0];
    const preview = {
      title: item.title, location: item.location, meters: score.distanceMeters,
      photo: typeof url === "string" && url.startsWith("https://res.cloudinary.com/") &&
          url.length < 1800 ? url : ""
    };
    if (!before.exists) tx.create(ref, {...preview, createdAt:a.readTime, read:false});
    else if (Object.keys(preview).some(k => before.data()[k] !== preview[k]))
      tx.update(ref, preview);
    return before.data()?.read ? null : uid;
  });
  if (!owner || !messaging) return;
  const devices = await db.collection("matchDevices").where("uid","==",owner).limit(10).get();
  for (const device of devices.docs) {
    const log = pair.collection("pushDeliveries").doc(device.id);
    const claim = randomUUID();
    const delivery = await db.runTransaction(async tx => {
      const [p,a,b,d,s] = await tx.getAll(pair,lost,found,device.ref,log);
      const m = p.data(), x = a.data(), y = b.data(), v = d.data(), state = s.data();
      if (!x || !y || !v || v.uid !== owner || !currentMatch(m,a,b,owner) ||
          state?.sent || state?.next > Date.now() || (state?.attempts ?? 0) >= 4) return null;
      if (await blocked(tx,db,x.ownerId,y.ownerId)) return null;
      tx.set(log,{claim, attempts:(state?.attempts ?? 0)+1, next:Date.now()+300000});
      return {token:v.token, rich:v.rich};
    });
    if (!delivery) continue;
    const {token,rich} = delivery;
    let invalid = false, sent = false;
    try {
      await messaging.send(rich ? {
        token,
        data:{kind:"listing_match",matchId:pairId,recipientUid:owner},
        android:{priority:"high",ttl:3600000}
      } : {
        token,
        notification:{ title:"LostLoop", body:"A possible match is ready. Open LostLoop to review it." },
        data:{ kind:"listing_match", matchId:pairId },
        android:{ ttl:3600000, notification:{tag:pairId} }
      });
      sent = true;
    } catch (e) {
      invalid = ["messaging/registration-token-not-registered","messaging/invalid-registration-token"].includes(e.code);
      console.warn("FCM delivery error", e.code ?? "unknown");
    }
    await db.runTransaction(async tx => {
      const [current, registration] = await tx.getAll(log,device.ref);
      if (current.data()?.claim !== claim) return;
      if (invalid && registration.data()?.uid === owner && registration.data()?.token === token)
        tx.delete(device.ref);
      tx.update(log,{sent, checkedAt:current.readTime});
    });
  }
}

