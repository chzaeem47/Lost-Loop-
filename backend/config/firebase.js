import "dotenv/config";

import {
    initializeApp,
    applicationDefault
} from "firebase-admin/app";

import { getAuth } from "firebase-admin/auth";

import { getAppCheck } from "firebase-admin/app-check";

const firebaseApp = initializeApp({
    credential: applicationDefault(),
    projectId: process.env.FIREBASE_PROJECT_ID
});

export const auth = getAuth(firebaseApp);

export const appCheck = getAppCheck(firebaseApp);