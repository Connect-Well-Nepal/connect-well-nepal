const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");
const { onRequest } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { handle, VisitError } = require("./visits");
initializeApp();
const certificate = defineSecret("AGORA_CERTIFICATE");
exports.visits = onRequest(
  {
    region: "asia-south1",
    cors: true,
    secrets: [certificate],
    maxInstances: 10,
  },
  async (req, res) => {
    res.set("Cache-Control", "no-store");
    if (req.method !== "POST" || !req.is("application/json") || !req.body)
      return res.sendStatus(400);
    let user;
    try {
      user = await getAuth().verifyIdToken(
        (req.get("authorization") || "").replace(/^Bearer /, ""),
        true,
      );
    } catch {
      return res.status(401).json({ error: "Please sign in again." });
    }
    if (!user.email_verified)
      return res.status(403).json({ error: "Verify your email first." });
    try {
      const result = await handle(getFirestore(), user.uid, req.body, {
        appId: process.env.AGORA_APP_ID,
        certificate: certificate.value(),
      });
      res.json(result);
    } catch (e) {
      if (e instanceof VisitError)
        return res.status(409).json({ error: e.message });
      console.error("Visit request failed", e.code ?? e.name);
      res
        .status(500)
        .json({ error: "Could not process this request. Please retry." });
    }
  },
);
