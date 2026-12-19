import express from "express";

import rateLimit from "express-rate-limit";

import upload from "../middlewares/upload.middleware.js";

import {
    generateListing
} from "../controllers/listingAi.controller.js";

const router = express.Router();

const aiLimiter = rateLimit({
    windowMs: 60 * 1000,
    limit: 5,

    message: {
        success: false,
        message: "Too many requests. Please try again later."
    }
});

router.post(
    "/generate-listing",
    aiLimiter,
    upload.array("images", 2),
    generateListing
);

export default router;