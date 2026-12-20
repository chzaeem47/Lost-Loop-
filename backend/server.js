import { db } from "./config/firebase.js";
import { protect } from "./middlewares/auth.middleware.js";
import { verifyAppCheck } from "./middlewares/appCheck.middleware.js";
import { registerDevice, openMatch } from "./services/match_push.js";
import { rateLimit } from "express-rate-limit";
import "dotenv/config";
import express from "express";
import helmet from "helmet";
import multer from "multer";

import listingAiRoutes from "./routes/listingAi.routes.js";

const app = express();
app.disable("x-powered-by");
app.use(helmet());

// The AI route only accepts multipart uploads. Do not parse arbitrary JSON.
app.get("/", (req, res) => {
    res.status(200).json({
        success: true,
        message: "LostLoop Backend is running"
    });
});

app.use("/api/ai", listingAiRoutes);

if (process.env.LOSTLOOP_MATCH_PUSH === "1") {
    app.post("/api/match-device",
        rateLimit({ windowMs: 60000, limit: 30 }),
        protect, verifyAppCheck, express.json({ limit: "6kb" }), registerDevice(db));
    app.post("/api/match-open",
        rateLimit({ windowMs: 60000, limit: 30 }),
        protect, verifyAppCheck, express.json({ limit: "1kb" }), openMatch(db));
}

app.use((req, res) => {
    res.status(404).json({
        success: false,
        message: "Route not found"
    });
});

app.use((error, req, res, next) => {
    if (res.headersSent) return next(error);

    if (error instanceof multer.MulterError) {
        return res.status(error.code === "LIMIT_FILE_SIZE" ? 413 : 400).json({
            success: false,
            message: "Invalid or oversized photo upload"
        });
    }

    if (error.message === "Invalid image format") {
        return res.status(400).json({
            success: false,
            message: "Invalid image format"
        });
    }

    // Never log request bodies, tokens, image bytes or provider replies.
    console.error("Backend request failed");

    return res.status(500).json({
        success: false,
        message: "Internal server error"
    });
});

// Vercel discovers this Express application.
export default app;

