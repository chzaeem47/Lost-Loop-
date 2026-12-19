import express from "express";

import rateLimit from "express-rate-limit";

import upload from "../middlewares/upload.middleware.js";

import { protect } from "../middlewares/auth.middleware.js";

import {
    verifyAppCheck
} from "../middlewares/appCheck.middleware.js";

import {
    generateListing
} from "../controllers/listingAi.controller.js";

const router = express.Router();

// Limit requests before expensive verification
const ipLimiter = rateLimit({

    windowMs: 60 * 1000,

    limit: 20,

    message: {
        success: false,
        message: "Too many requests"
    }
});

// Limit requests per authenticated user
const userLimiter = rateLimit({

    windowMs: 60 * 1000,

    limit: 3,

    keyGenerator: (req) => req.user.uid,

    message: {
        success: false,
        message: "Please wait before generating again"
    }
});

// Protect our shared AI quota
const dailyLimiter = rateLimit({

    windowMs: 24 * 60 * 60 * 1000,

    limit: 80,

    keyGenerator: () => "lostloop-ai-global",

    message: {
        success: false,
        message: "Daily AI limit reached"
    }
});

router.post(

    "/generate-listing",

    ipLimiter,

    protect,

    verifyAppCheck,

    userLimiter,

    upload.array("images", 2),

    dailyLimiter,

    generateListing
);

export default router;