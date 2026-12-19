import app from "./server.js";

const port = Number(process.env.PORT || 5000);
if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error("Invalid PORT configuration");
}

app.listen(port, "127.0.0.1", () => {
    console.log(`LostLoop server running on http://127.0.0.1:${port}`);
});
