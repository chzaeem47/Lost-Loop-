import multer from "multer";
import {
    MAX_PHOTO_BYTES,
    normalizePhoto
} from "../services/photo_validation.js";

const upload = multer({
    storage: multer.memoryStorage(),
    limits: {
        fileSize: MAX_PHOTO_BYTES,
        files: 2,
        fields: 0,
        parts: 3
    },
    fileFilter: (req, file, cb) => {
        const allowed = ["image/jpeg", "image/png", "image/webp"];
        if (!allowed.includes(file.mimetype)) {
            return cb(new Error("Invalid image format"));
        }
        cb(null, true);
    }
});

export async function validatePhotos(req, res, next) {
    if (!Array.isArray(req.files) ||
        req.files.length < 1 ||
        req.files.length > 2) {
        return res.status(400).json({
            success: false,
            message: "Please upload one or two images"
        });
    }

    try {
        const normalized = [];
        // Process sequentially to limit per-request memory consumption.
        for (const file of req.files) {
            normalized.push(await normalizePhoto(file));
        }
        req.files = normalized;
        return next();
    } catch {
        return res.status(400).json({
            success: false,
            message: "Invalid image format or dimensions"
        });
    }
}

export default upload;
