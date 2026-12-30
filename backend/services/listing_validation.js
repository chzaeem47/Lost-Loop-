const categories = [
    "Electronics", "Bags", "Wallets", "Keys", "Documents",
    "Clothing", "Accessories", "Books", "Phones", "Glasses", "Bottles", "Other"
];
const statuses = ["ready", "unclear", "different_items", "sensitive"];

// Matches the existing Flutter draft checks for common private identifiers.
const privateDetail = /@|https?:\/\/|www\.|(?:\d[\s().+-]*){6,}|\b(?:CNIC|IBAN|IMEI|password|PIN code)\b|\b(?:FA|SP)\d{2}-[A-Za-z]{2,6}-\d{2,5}\b/i;
const invisible = /[\x00-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2066-\u2069]/g;

function emptyDraft(status) {
    return {
        status,
        title: "",
        category: "Other",
        description: "",
        itemType: "",
        color: "",
        features: []
    };
}

function field(value, max, optional = false) {
    if (typeof value !== "string") throw new Error("Invalid draft");
    const clean = value.replace(invisible, " ").replace(/\s+/g, " ").trim();
    if ((!optional && !clean) || clean.length > max) {
        throw new Error("Invalid draft");
    }
    return clean;
}

// The Groq service still performs its own schema validation.
export function validateDraft(data) {
    if (!data || Array.isArray(data) || !statuses.includes(data.status)) {
        throw new Error("Invalid draft");
    }
    if (data.status !== "ready") return emptyDraft(data.status);

    const title = field(data.title, 65);
    const category = field(data.category, 32);
    const description = field(data.description, 350);
    const itemType = field(data.itemType, 50);
    const color = field(data.color, 40, true);

    if (!categories.includes(category) ||
        !Array.isArray(data.features) || data.features.length > 4) {
        throw new Error("Invalid draft");
    }

    const features = [...new Set(data.features.map(value => field(value, 72)))];
    const fields = [title, category, description, itemType, color, ...features];

    if (fields.some(value => privateDetail.test(value))) {
        return emptyDraft("sensitive");
    }

    // Return only expected fields. A model can never set the owner or publish.
    return { status: "ready", title, category, description, itemType, color, features };
}

