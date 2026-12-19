import { appCheck } from "../config/firebase.js";

export const verifyAppCheck = async (req, res, next) => {

    try {

        const token = req.headers["x-firebase-appcheck"];

        if (!token) {

            return res.status(401).json({
                success: false,
                message: "App Check token required"
            });
        }

        const decodedToken = await appCheck.verifyToken(token);

        req.appCheck = decodedToken;

        next();

    } catch (error) {

        console.error("App Check error:", error.code);

        return res.status(401).json({
            success: false,
            message: "Invalid App Check token"
        });
    }
};