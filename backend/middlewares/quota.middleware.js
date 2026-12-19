import { createHash } from "node:crypto";
import { db } from "../config/firebase.js";
import { reserveQuota } from "../services/quota_policy.js";

export async function reserveAiRequest(req, res, next) {
    try {
        const uid = req.user?.uid;

        if (typeof uid !== "string" || !uid) {
            return res.status(401).json({
                success: false,
                message: "Authentication required"
            });
        }

        const userId = createHash("sha256").update(uid).digest("hex");
        const quota = db.collection("_serverAiQuota");
        const global = quota.doc("global");
        const user = quota.doc(`user-${userId}`);

        const result = await db.runTransaction(async tx => {
            const globalSnapshot = await tx.get(global);
            const userSnapshot = await tx.get(user);
            const decision = reserveQuota(globalSnapshot.data(), userSnapshot.data(), Date.now());

            if (decision.allowed) {
                tx.set(global, decision.global);
                tx.set(user, decision.user);
            }
            return decision;
        });

        if (!result.allowed) {
            return res.status(429).json({ success: false, message: result.message });
        }

        return next();
    } catch {
        // Fail closed if the shared quota store cannot be reached.
        console.error("AI quota reservation failed");
        return res.status(503).json({
            success: false,
            message: "AI temporarily unavailable. Try again later."
        });
    }
}
