import sharp from "sharp";

export const MAX_PHOTO_BYTES = 3 * 1024 * 1024;

function formatFromSignature(buffer) {
    if (buffer.length >= 8 &&
        buffer.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
        return "png";
    }
    if (buffer.length >= 3 && buffer[0] === 255 && buffer[1] === 216 && buffer[2] === 255) {
        return "jpeg";
    }
    if (buffer.length >= 12 &&
        buffer.toString("ascii", 0, 4) === "RIFF" &&
        buffer.toString("ascii", 8, 12) === "WEBP") {
        return "webp";
    }
    throw new Error("Invalid image format");
}

// Check the actual bytes, decode a bounded image and remove metadata.
// Only these normalized copies reach the AI provider.
export async function normalizePhoto(file) {
    if (!Buffer.isBuffer(file?.buffer) ||
        file.buffer.length === 0 ||
        file.buffer.length > MAX_PHOTO_BYTES) {
        throw new Error("Invalid image format");
    }

    const format = formatFromSignature(file.buffer);
    if (file.mimetype !== `image/${format}`) {
        throw new Error("Invalid image format");
    }

    const image = sharp(file.buffer, {
        limitInputPixels: 4_000_000,
        failOn: "warning",
        animated: false
    });

    const metadata = await image.metadata();
    if (metadata.format !== format ||
        !metadata.width ||
        !metadata.height ||
        metadata.width * metadata.height > 4_000_000 ||
        (metadata.pages ?? 1) > 1) {
        throw new Error("Invalid image format");
    }

    const buffer = await image
        .rotate()
        .resize({
            width: 896,
            height: 896,
            fit: "inside",
            withoutEnlargement: true
        })
        .flatten({ background: "#ffffff" })
        .jpeg({ quality: 88 })
        .toBuffer();

    if (!buffer.length || buffer.length > MAX_PHOTO_BYTES) {
        throw new Error("Invalid image format");
    }
    return { buffer, mimetype: "image/jpeg" };
}
