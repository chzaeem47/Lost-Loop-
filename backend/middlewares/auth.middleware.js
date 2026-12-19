import { auth } from "../config/firebase.js";

export const protect = async (req, res, next) => {

    try {

        const authorization = req.headers.authorization;

        if (!authorization ||
            !authorization.startsWith("Bearer ")) {

            return res.status(401).json({
                success: false,
                message: "Authentication required"
            });
        }

        const token = authorization.split(" ")[1];

        const decodedToken = await auth.verifyIdToken(
            token,
            true
        );

        req.user = decodedToken;

        next();

    } catch (error) {

        console.error("Authentication error:", error.code);

        return res.status(401).json({
            success: false,
            message: "Invalid or expired authentication token"
        });
    }
};