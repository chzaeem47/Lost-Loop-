export const MINUTE_MS = 60_000;
export const DAY_MS = 86_400_000;

function activeWindow(window, now, duration) {
    if (window === undefined || window === null) return { start: now, count: 0 };
    if (!Number.isSafeInteger(window.start) || window.start < 0 ||
        !Number.isSafeInteger(window.count) || window.count < 0) {
        throw new Error("Invalid quota state");
    }
    if (now >= window.start + duration) return { start: now, count: 0 };
    return { start: window.start, count: window.count };
}

// Reserve a request across all instances before contacting Groq.
export function reserveQuota(globalState, userState, now) {
    const minute = activeWindow(globalState?.minute, now, MINUTE_MS);
    const day = activeWindow(globalState?.day, now, DAY_MS);
    const userMinute = activeWindow(userState?.minute, now, MINUTE_MS);

    if (day.count >= 80) return { allowed: false, message: "Daily AI limit reached" };
    if (minute.count >= 5) return { allowed: false, message: "AI usage limit reached. Try again later." };
    if (userMinute.count >= 3) return { allowed: false, message: "Please wait before generating again" };

    return {
        allowed: true,
        global: { minute: { ...minute, count: minute.count + 1 }, day: { ...day, count: day.count + 1 } },
        user: { minute: { ...userMinute, count: userMinute.count + 1 } }
    };
}
