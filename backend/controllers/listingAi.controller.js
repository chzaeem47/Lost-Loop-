import {
    generateListingDetails
} from "../services/groq.service.js";

export const generateListing = async (req, res) => {

    try {

        if (!req.files || req.files.length === 0) {
            return res.status(400).json({
                success: false,
                message: "Please upload at least one image"
            });
        }

        const details = await generateListingDetails(req.files);

        return res.status(200).json({
            success: true,
            data: details
        });

    } catch (error) {

        console.error(
            "Groq AI error:",
            error.status,
            error.code,
            error.message
        );

        if (error.status === 429) {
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