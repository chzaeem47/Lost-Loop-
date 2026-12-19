import "dotenv/config";
import express from "express";
import helmet from "helmet";
import multer from "multer";

import listingAiRoutes from "./routes/listingAi.routes.js";

const app = express();

app.use(helmet());

app.use(express.json());

// Health check
app.get("/", (req, res) => {
    res.status(200).json({
        success: true,
        message: "LostLoop Backend is running"
    });
});

// AI listing routes
app.use("/api/ai", listingAiRoutes);

// Error handling middleware
app.use((error, req, res, next) => {

    if (error instanceof multer.MulterError) {
        return res.status(400).json({
            success: false,
            message: error.message
        });
    }

    if (error.message === "Invalid image format") {
        return res.status(400).json({
            success: false,
            message: error.message
        });
    }

    console.error("Server error:", error.message);

    return res.status(500).json({
        success: false,
        message: "Internal server error"
    });
});

const PORT = process.env.PORT || 5000;

app.listen(PORT, "127.0.0.1", () => {
    console.log(`LostLoop server running on port ${PORT}`);
});