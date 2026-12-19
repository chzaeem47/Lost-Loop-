import express from "express";
import rateLimit from "express-rate-limit";

import upload, { validatePhotos } from "../middlewares/upload.middleware.js";
import { protect } from "../middlewares/auth.middleware.js";
import { verifyAppCheck } from "../middlewares/appCheck.middleware.js";
import { reserveAiRequest } from "../middlewares/quota.middleware.js";
import { generateListing } from "../controllers/listingAi.controller.js";

const router = express.Router();

// Use a shared budget before verifying a request. It does not trust forwarded
// IP headers supplied by a client or require a proxy topology assumption.
const requestLimiter = rateLimit({
    windowMs: 60 * 1000,
    limit: 30,
    keyGenerator: () => "lostloop-incoming",
    message: { success: false, message: "Too many requests" }
});

const userLimiter = rateLimit({
    windowMs: 60 * 1000,
    limit: 3,
    keyGenerator: req => req.user.uid,
    message: { success: false, message: "Please wait before generating again" }
});

// Bound simultaneous requests per function instance.
let inFlight = 0;
function limitConcurrency(req, res, next) {
    if (inFlight >= 2) {
        return res.status(429).json({
            success: false,
            message: "AI is busy. Try again later."
        });
    }

    inFlight++;
    let released = false;
    const release = () => {
        if (released) return;
        released = true;
        inFlight--;
    };

    res.once("finish", release);
    res.once("close", release);
    next();
}

router.post(
    "/generate-listing",
    requestLimiter,
    protect,
    verifyAppCheck,
    userLimiter,
    limitConcurrency,
    upload.array("images", 2),
    validatePhotos,
    reserveAiRequest,
    generateListing
);

export default router;
