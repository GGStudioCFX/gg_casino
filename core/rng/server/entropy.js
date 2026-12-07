const crypto = require("crypto");

exports("randomHex", (bytes) => {
    const count = Math.min(1024, Math.max(1, Math.floor(Number(bytes) || 32)));

    return crypto.randomBytes(count).toString("hex");
});
