import { generateListingDetails } from "../services/groq.service.js";
import { validateDraft } from "../services/listing_validation.js";

export const generateListing = async (req, res) => {
    try {
        if (!Array.isArray(req.files) || req.files.length === 0) {
            return res.status(400).json({
                success: false,
                message: "Please upload at least one image"
            });
        }

        const details = validateDraft(await generateListingDetails(req.files));

        return res.status(200).json({
            success: true,
            data: details
        });
    } catch (error) {
        // Provider status is useful. Error messages may contain user data.
        const status = Number.isInteger(error?.status) ? error.status : null;
        console.error("Groq generation failed", { providerStatus: status });

        if (status === 429) {
            return res.status(429).json({
                success: false,
                message: "AI usage limit reached. Try again later."
            });
        }

        return res.status(502).json({
            success: false,
            message: "AI could not generate listing details"
        });
    }
};
