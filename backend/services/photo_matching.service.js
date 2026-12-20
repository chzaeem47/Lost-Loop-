import { createHash } from "node:crypto";

const CLOUD_NAME = "f78ev84w";
const MAX_BYTES = 6 * 1024 * 1024;
const VERSION = 1;

// Accept only LostLoop Cloudinary image URLs.
function checkedUrl(value) {
    const url = new URL(value);

    const prefix = `/${CLOUD_NAME}/image/upload/`;

    if (
        url.origin !== "https://res.cloudinary.com" ||
        url.username ||
        url.password ||
        url.search ||
        url.hash ||
        !url.pathname.startsWith(prefix) ||
        !/^v\d+\/(?:[\w-]+\/)*[\w.-]+\.(?:jpe?g|png|webp)$/i
            .test(url.pathname.slice(prefix.length))
    ) {
        throw new Error("Unsupported listing photo URL");
    }

    return url.href;
}

// Download an image with size and timeout protection.
async function downloadPhoto(value) {

    const response = await fetch(checkedUrl(value), {
        redirect: "error",
        signal: AbortSignal.timeout(8000),
    });

    if (!response.ok || !response.body) {
        throw new Error("Photo unavailable");
    }

    const reader = response.body.getReader();

    const chunks = [];
    let size = 0;

    try {
        while (true) {

            const { done, value } = await reader.read();

            if (done) break;

            size += value.length;

            if (size > MAX_BYTES) {
                throw new Error("Photo too large");
            }

            chunks.push(Buffer.from(value));
        }
    } finally {
        await reader.cancel().catch(() => {});
        reader.releaseLock();
    }

    if (!size) {
        throw new Error("Empty image");
    }

    return Buffer.concat(chunks, size);
}

// Generate a fingerprint from raw image pixels.
export function fingerprintPixels(gray, rgb, digest) {

    if (gray.length !== 72 || rgb.length !== 3072) {
        throw new Error("Unexpected image dimensions");
    }

    let hash = 0n;
    let min = 255;
    let max = 0;

    for (const pixel of gray) {
        min = Math.min(min, pixel);
        max = Math.max(max, pixel);
    }

    // Generate difference hash.
    for (let y = 0; y < 8; y++) {
        for (let x = 0; x < 8; x++) {

            const i = y * 9 + x;

            hash = (hash << 1n) |
                (gray[i] > gray[i + 1] ? 1n : 0n);
        }
    }

    // Generate color histogram.
    const histogram = Array(64).fill(0);

    for (let i = 0; i < rgb.length; i += 3) {

        const bin =
            (rgb[i] >> 6) * 16 +
            (rgb[i + 1] >> 6) * 4 +
            (rgb[i + 2] >> 6);

        histogram[bin]++;
    }

    return {
        version: VERSION,
        digest,
        hash: hash.toString(16).padStart(16, "0"),
        contrast: max - min,

        histogram: histogram.map(
            count => count / 1024
        ),
    };
}

// Process an uploaded photograph.
export async function createPhotoFingerprint(buffer) {

    if (
        !Buffer.isBuffer(buffer) ||
        !buffer.length ||
        buffer.length > MAX_BYTES
    ) {
        throw new Error("Invalid photo size");
    }

    const { default: sharp } = await import("sharp");

    const image = sharp(buffer, {
        limitInputPixels: 12_000_000,
        failOn: "warning",
        animated: false,
    });

    const info = await image.metadata();

    if (
        !["jpeg", "png", "webp"].includes(info.format) ||
        !info.width ||
        !info.height ||
        (info.pages ?? 1) > 1
    ) {
        throw new Error("Unsupported photo");
    }

    const base = image
        .rotate()
        .flatten({ background: "#ffffff" });

    const gray = await base
        .clone()
        .resize(9, 8, { fit: "fill" })
        .greyscale()
        .raw()
        .toBuffer();

    const rgb = await base
        .clone()
        .resize(32, 32, { fit: "fill" })
        .toColourspace("srgb")
        .removeAlpha()
        .raw()
        .toBuffer();

    const digest = createHash("sha256")
        .update(buffer)
        .digest("hex");

    return fingerprintPixels(gray, rgb, digest);
}

// Create fingerprints for up to two listing photos.
export async function fingerprintListingPhotos(listing) {

    const urls = Array.isArray(listing.imageUrls)
        ? [...new Set(listing.imageUrls)].slice(0, 2)
        : [];

    const fingerprints = [];

    let failed = 0;

    for (const url of urls) {
        try {

            const buffer = await downloadPhoto(url);

            const fingerprint =
                await createPhotoFingerprint(buffer);

            fingerprints.push(fingerprint);

        } catch {
            failed++;
        }
    }

    return {
        fingerprints,
        failed,
    };
}

// Validate a previously generated fingerprint.
function validFingerprint(f) {

    return f?.version === VERSION &&

        typeof f.digest === "string" &&
        /^[a-f0-9]{64}$/.test(f.digest) &&

        typeof f.hash === "string" &&
        /^[a-f0-9]{16}$/.test(f.hash) &&

        Number.isFinite(f.contrast) &&
        f.contrast >= 0 &&
        f.contrast <= 255 &&

        Array.isArray(f.histogram) &&
        f.histogram.length === 64 &&

        f.histogram.every(
            n => Number.isFinite(n) && n >= 0 && n <= 1
        ) &&

        Math.abs(
            f.histogram.reduce((sum, n) => sum + n, 0) - 1
        ) < 0.001;
}

// Compare two image fingerprints.
export function comparePhotoFingerprints(a, b) {

    if (
        !validFingerprint(a) ||
        !validFingerprint(b)
    ) {
        return null;
    }

    let bits =
        BigInt("0x" + a.hash) ^
        BigInt("0x" + b.hash);

    let distance = 0;

    while (bits) {
        bits &= bits - 1n;
        distance++;
    }

    const colorOverlap = a.histogram.reduce(
        (sum, n, i) =>
            sum + Math.min(n, b.histogram[i]),
        0
    );

    const exact = a.digest === b.digest;

    const nearDuplicate =
        !exact &&
        a.contrast >= 20 &&
        b.contrast >= 20 &&
        distance <= 8 &&
        colorOverlap >= 0.75;

    return {

        score: Math.round(
            70 * (1 - distance / 64) +
            30 * colorOverlap
        ),

        evidence: exact
            ? "exact_image"
            : nearDuplicate
                ? "near_duplicate"
                : "inconclusive",

        hashDistance: distance,

        colorOverlap: Math.round(
            colorOverlap * 100
        ),
    };
}

// Compare multiple photos from two listings.
export function compareListingPhotos(left, right) {

    if (
        !Array.isArray(left) ||
        !Array.isArray(right)
    ) {
        return null;
    }

    const priority = {
        exact_image: 2,
        near_duplicate: 1,
        inconclusive: 0,
    };

    let best = null;

    for (const a of left.slice(0, 2)) {
        for (const b of right.slice(0, 2)) {

            const result =
                comparePhotoFingerprints(a, b);

            if (
                result &&
                (
                    !best ||
                    priority[result.evidence] >
                        priority[best.evidence] ||
                    (
                        priority[result.evidence] ===
                            priority[best.evidence] &&
                        result.score > best.score
                    )
                )
            ) {
                best = result;
            }
        }
    }

    return best;
}