import "dotenv/config";

import {
    initializeApp,
    applicationDefault,
    cert
} from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getAppCheck } from "firebase-admin/app-check";
import { getFirestore } from "firebase-admin/firestore";

const projectId = process.env.FIREBASE_PROJECT_ID;
if (!projectId) throw new Error("FIREBASE_PROJECT_ID is required");

function credentials() {
    const json = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;

    if (json) {
        try {
            const key = JSON.parse(json);
            if (key.project_id !== projectId || key.type !== "service_account") {
                throw new Error("Wrong Firebase project");
            }
            return cert(key);
        } catch {
            throw new Error("Invalid FIREBASE_SERVICE_ACCOUNT_JSON configuration");
        }
    }
    // Local development continues using GOOGLE_APPLICATION_CREDENTIALS.
    return applicationDefault();
}

const firebaseApp = initializeApp({
    credential: credentials(),
    projectId
});

export const auth = getAuth(firebaseApp);
export const appCheck = getAppCheck(firebaseApp);
export const db = getFirestore(firebaseApp);
