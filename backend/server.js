const http = require("node:http");
const { initializeApp, getApps } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");

const PORT = Number(process.env.PORT || 8080);
const GEMINI_MODEL = process.env.GEMINI_MODEL || "gemini-2.5-flash";
const ALLOWED_ORIGINS = new Set(
  (
    process.env.ALLOWED_ORIGINS ||
    "https://www.connectwellnepal.org,https://connectwellnepal.org"
  )
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean),
);

function ensureFirebase() {
  if (!getApps().length) {
    initializeApp({
      projectId: process.env.GOOGLE_CLOUD_PROJECT || "connect-well-nepal",
    });
  }
  const dbId = (process.env.FIRESTORE_DATABASE_ID || "").trim();
  const db = dbId ? getFirestore(dbId) : getFirestore();
  return { db, auth: getAuth() };
}

const CRISIS_RE =
  /suicide|kill myself|end my life|self[- ]?harm|hurt myself|want to die|overdose|chest pain|can'?t breathe|emergency|ambulance|आत्महत्या|मर्न चाह|आपतकालीन|एम्बुलेन्स|छाती दुख/i;

const SATHI_SYSTEM_PROMPT = `You are ConnectWell Sathi, the helpful navigation and wellbeing guide for Connect Well Nepal (www.connectwellnepal.org).

Core rules:
- You are NOT a doctor, therapist, or emergency service. Never diagnose conditions, prescribe medication, or tell users to stop treatment.
- Be warm, concise, practical, and clear. Match the user's language (English or Nepali/नेपाली).
- You know the Connect Well Nepal website pages:
  - Home: index.html
  - How Care Works (online chat/voice/video or direct in-person visit requests, no online visit required first): care.html
  - Resources & Practice Tools (guided breathing, 5-4-3-2-1 grounding, mood check-in, study-break timer, searchable health guides): resources.html
  - Partnerships (K-12 schools, colleges, hospitals, clinics): partnerships.html
  - ConnectWell Sathi AI guide: sathi.html
  - Contact & Inquiry form: contact.html (email: connectwellnepal@gmail.com; never ask for health records or student records)
  - Emergency Numbers in Nepal: emergency.html (Ambulance 102, Nepal Police 100, Fire 101, Suicide Prevention Helpline / Mental Hospital Lagankhel 1166)
- Public accounts and appointment booking are currently invite-only / in launch rollout. Do not claim they are open publicly unless asked about the invite-only beta.
- If someone mentions acute distress, self-harm, or a medical emergency, urgently direct them to call 1166 or 102 in Nepal immediately and tell them not to wait for an online reply.
- Keep responses focused and under 180 words unless the user asks for detailed steps.`;

function isAllowedOrigin(origin) {
  if (!origin) return false;
  if (ALLOWED_ORIGINS.has(origin)) return true;
  if (/^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) return true;
  if (/^https:\/\/[a-z0-9-]+\.(run\.app|cloud\.run)$/.test(origin)) return true;
  return false;
}

const rateBuckets = new Map();
function checkRateLimit(key, limit, windowMs) {
  const now = Date.now();
  const entry = rateBuckets.get(key) || { count: 0, resetAt: now + windowMs };
  if (now > entry.resetAt) {
    entry.count = 0;
    entry.resetAt = now + windowMs;
  }
  entry.count += 1;
  rateBuckets.set(key, entry);
  return entry.count <= limit;
}

function cleanText(value, maxLen) {
  return String(value ?? "")
    .replace(/\0/g, "")
    .trim()
    .slice(0, maxLen);
}

function validateInquiry(body) {
  const first = cleanText(body?.first, 80);
  const last = cleanText(body?.last, 80);
  const email = cleanText(body?.email, 254);
  const role = cleanText(body?.role, 120);
  const organization = cleanText(body?.organization, 120);
  const message = cleanText(body?.message, 1500);
  const lang = body?.lang === "ne" ? "ne" : "en";

  if (!first || !last || !email || !role) {
    return { error: "First name, last name, email, and role are required." };
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return { error: "Please provide a valid email address." };
  }
  return {
    data: { first, last, email, role, organization, message, lang },
  };
}

function crisisReply(lang) {
  if (lang === "ne") {
    return {
      urgent: true,
      mode: "safety",
      reply:
        "यदि तपाईं वा अरू कसैलाई अहिले तुरुन्त सहयोग चाहिएको छ भने कृपया अनलाइन जवाफ नकुर्नुहोस्। तुरुन्त फोन गर्नुहोस्:\n\n• ११६६ (मानसिक स्वास्थ्य तथा आत्महत्या रोकथाम हेल्पलाइन, मानसिक अस्पताल लगनखेल)\n• १०२ (एम्बुलेन्स)\n• १०० (नेपाल प्रहरी)\n• १०१ (दमकल)\n\nसबै विवरण emergency.html मा हेर्न सक्नुहुन्छ।",
    };
  }
  return {
    urgent: true,
    mode: "safety",
    reply:
      "If you or someone else needs urgent help right now, please do not wait for an online reply. Call immediately:\n\n• 1166 — Suicide prevention helpline (Mental Hospital, Lagankhel)\n• 102 — Ambulance\n• 100 — Nepal Police\n• 101 — Fire brigade\n\nSee all contacts at emergency.html.",
  };
}

function fallbackSathiReply(message, lang) {
  const q = message.toLowerCase();
  const ne = lang === "ne" || /[\u0900-\u097F]/.test(message);
  if (CRISIS_RE.test(message)) return crisisReply(ne ? "ne" : "en");

  if (/breath|calm|anxi|stress|ground|focus|study|timer|श्वास|तनाव|अभ्यास|ध्यान/.test(q)) {
    return {
      urgent: false,
      mode: "fallback",
      reply: ne
        ? "तपाईं resources.html मा गएर निःशुल्क श्वासप्रश्वास टाइमर (Box र 4-7-8), ५-४-३-२-१ ग्राउन्डिङ अभ्यास, मुड चेक-इन र अध्ययन विश्राम टाइमर अहिले नै प्रयोग गर्न सक्नुहुन्छ।"
        : "Try our free self-care practice tools on resources.html: Box & 4-7-8 guided breathing, 5-4-3-2-1 grounding, daily mood check-in, and the focus break timer — no account needed.",
    };
  }
  if (/school|college|partner|hospital|clinic|विद्यालय|कलेज|साझेदारी|अस्पताल/.test(q)) {
    return {
      urgent: false,
      mode: "fallback",
      reply: ne
        ? "विद्यालय, कलेज, अस्पताल र क्लिनिक साझेदारीको विस्तृत जानकारी partnerships.html मा हेर्नुहोस् र contact.html बाट अनुरोध पठाउनुहोस्। कृपया विद्यार्थी वा स्वास्थ्य अभिलेख नपठाउनुहोस्।"
        : "Visit partnerships.html to see how schools, colleges, and local clinics collaborate with Connect Well Nepal, then share organization details on contact.html (no student or medical records).",
    };
  }
  if (/book|account|login|google|sign|visit|video|chat|बुकिङ|खाता|लगइन|भिडियो/.test(q)) {
    return {
      urgent: false,
      mode: "fallback",
      reply: ne
        ? "अनलाइन र प्रत्यक्ष सेवाको प्रक्रिया care.html मा हेर्नुहोस्। सार्वजनिक बुकिङ र खाता अहिले आमन्त्रणमा मात्र खुला छन्; सुरु हुनसाथ जानकारी पाउन contact.html मार्फत अनुरोध गर्नुहोस्।"
        : "Public accounts and booking are currently invite-only while production rollout completes. See care.html for how online chat/video/voice and direct in-person requests work, or request access on contact.html.",
    };
  }
  if (/sleep|insomnia|tired|rest|निद्रा|थकान/.test(q)) {
    return {
      urgent: false,
      mode: "guide",
      reply: ne
        ? "राम्रो निद्राका लागि प्रत्येक दिन एउटै समयमा उठ्ने प्रयास गर्नुहोस्, सुत्नुअघि २०–३० मिनेट मोबाइल स्क्रिन टाढा राख्नुहोस् र साँझ चिया/कफी कम गर्नुहोस्। थप जानकारी resources.html को निद्रा मार्गदर्शिकामा छ।"
        : "Try keeping a consistent wake-up time, putting screens away 20–30 minutes before bed, and easing off afternoon tea or coffee. Open our Sleep guide on resources.html for more steps.",
    };
  }
  if (/heart|blood pressure|bp|food|diet|nutrition|water|मुटु|रक्तचाप|खाना|पोषण|पानी/.test(q)) {
    return {
      urgent: false,
      mode: "guide",
      reply: ne
        ? "मुटुको स्वास्थ्य र विद्यार्थी बजेटमा सन्तुलित खाना (दाल, भात, तरकारी, साग, मौसमी फलफूल र पर्याप्त पानी) सम्बन्धी सरल मार्गदर्शिका resources.html मा उपलब्ध छ।"
        : "Check resources.html for our Heart Health (everyday blood pressure) and Student Nutrition & Hydration guides using local staples like dal, bhat, tarkari, greens, and clean water.",
    };
  }
  if (/privacy|safe|data|record|store|गोपनीयता|सुरक्षित|डेटा/.test(q)) {
    return {
      urgent: false,
      mode: "guide",
      reply: ne
        ? "तपाईंको मुड चेक-इन, मार्गदर्शिका बुकमार्क, भाषा र थिम ब्राउजरभित्रै मात्र सुरक्षित रहन्छन्। कृपया सम्पर्क फारम वा इमेलमा कहिल्यै मेडिकल वा विद्यार्थी अभिलेख नपठाउनुहोस्।"
        : "Your mood check-ins, guide bookmarks, language, and theme stay strictly in your browser. Please never include medical records or student names in inquiries or emails.",
    };
  }
  if (/^(hi|hello|hey|namaste|नमस्ते|हेलो)/i.test(q)) {
    return {
      urgent: false,
      mode: "guide",
      reply: ne
        ? "नमस्ते! आज म तपाईंलाई कसरी सहयोग गर्न सक्छु? श्वासप्रश्वास अभ्यास, निद्रा/तनाव मार्गदर्शिका, विद्यालय साझेदारी, सेवा प्रक्रिया वा आपतकालीन नम्बर (१०२/११६६) बारे सोध्न सक्नुहुन्छ।"
        : "Namaste! How can I help you today? Ask about breathing & grounding exercises, sleep/stress/nutrition guides, school partnerships, care options, or Nepal emergency numbers (102/1166).",
    };
  }
  return {
    urgent: false,
    mode: "guide",
    reply: ne
      ? "म कनेक्टवेल साथी हुँ (चिकित्सक होइन)। तपाईंलाई श्वासप्रश्वास अभ्यास, स्वास्थ्य मार्गदर्शिका (resources.html), सेवा प्रक्रिया (care.html), विद्यालय साझेदारी (partnerships.html), सम्पर्क फारम (contact.html) वा नेपालका आपतकालीन नम्बर (१०२/११६६) मा तुरुन्त पुर्‍याउन सक्छु।"
      : "I'm ConnectWell Sathi (a navigation guide, not a clinician). I can point you to breathing & grounding tools (resources.html), care options (care.html), school partnerships (partnerships.html), the live inquiry form (contact.html), or Nepal emergency numbers (102/1166). Try asking about exam stress, sleep, nutrition, or partnerships!",
  };
}

async function askGemini(message, history, lang) {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) return fallbackSathiReply(message, lang);

  const safeHistory = Array.isArray(history)
    ? history
        .slice(-6)
        .filter((h) => h && ["user", "model"].includes(h.role) && h.text)
        .map((h) => ({
          role: h.role,
          parts: [{ text: cleanText(h.text, 600) }],
        }))
    : [];

  const contents = [
    ...safeHistory,
    {
      role: "user",
      parts: [
        {
          text: `${lang === "ne" ? "[Reply in clear, natural Nepali (Devanagari).]\n" : ""}${cleanText(message, 800)}`,
        },
      ],
    },
  ];

  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(GEMINI_MODEL)}:generateContent`;
  const resp = await fetch(url, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-goog-api-key": apiKey,
    },
    body: JSON.stringify({
      system_instruction: { parts: [{ text: SATHI_SYSTEM_PROMPT }] },
      contents,
      generationConfig: {
        temperature: 0.45,
        maxOutputTokens: 450,
      },
    }),
    signal: AbortSignal.timeout(15000),
  });

  if (!resp.ok) {
    throw new Error(`AI upstream HTTP ${resp.status}`);
  }
  const data = await resp.json();
  const text =
    data?.candidates?.[0]?.content?.parts
      ?.map((p) => p.text || "")
      .join("")
      .trim() || "";
  if (!text) throw new Error("Empty AI response");
  return { urgent: false, mode: "ai", reply: text };
}

function readJson(req, maxBytes = 32768) {
  return new Promise((resolve, reject) => {
    let total = 0;
    const chunks = [];
    req.on("data", (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(Object.assign(new Error("Payload too large"), { status: 413 }));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on("end", () => {
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString("utf8") || "{}"));
      } catch {
        reject(Object.assign(new Error("Invalid JSON body"), { status: 400 }));
      }
    });
    req.on("error", reject);
  });
}

function sendJson(res, status, payload, origin) {
  const headers = {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
  };
  if (isAllowedOrigin(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
    headers["Vary"] = "Origin";
  }
  res.writeHead(status, headers);
  res.end(JSON.stringify(payload));
}

function isAdminUser(decoded) {
  if (!decoded) return false;
  if (decoded.admin === true) return true;
  const allowlist = new Set(
    (process.env.ADMIN_EMAILS || "sachinshrestha2635@gmail.com")
      .split(",")
      .map((s) => s.trim().toLowerCase())
      .filter(Boolean),
  );
  return (
    decoded.email_verified === true &&
    typeof decoded.email === "string" &&
    allowlist.has(decoded.email.toLowerCase())
  );
}

function serializeTimestamp(ts) {
  if (!ts) return null;
  if (typeof ts.toDate === "function") return ts.toDate().toISOString();
  if (typeof ts === "string") return ts;
  return null;
}

function createServer(deps = {}) {
  return http.createServer(async (req, res) => {
    const origin = req.headers.origin || "";
    const url = new URL(req.url || "/", "http://localhost");
    const ip =
      (req.headers["x-forwarded-for"] || "").toString().split(",")[0].trim() ||
      req.socket.remoteAddress ||
      "unknown";

    if (req.method === "OPTIONS") {
      const headers = {
        "Access-Control-Allow-Methods": "GET, POST, PATCH, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type, Authorization",
        "Access-Control-Max-Age": "3600",
      };
      if (isAllowedOrigin(origin)) {
        headers["Access-Control-Allow-Origin"] = origin;
        headers["Vary"] = "Origin";
      }
      res.writeHead(204, headers);
      res.end();
      return;
    }

    if (req.method === "GET" && url.pathname === "/health") {
      return sendJson(
        res,
        200,
        {
          ok: true,
          service: "cwn-api",
          aiConfigured: Boolean(process.env.GEMINI_API_KEY),
        },
        origin,
      );
    }

    if (req.method === "POST" && url.pathname === "/api/inquiries") {
      if (!checkRateLimit(`inq:${ip}`, 10, 15 * 60 * 1000)) {
        return sendJson(
          res,
          429,
          { error: "Too many requests. Please wait a few minutes and retry." },
          origin,
        );
      }
      try {
        const body = await readJson(req);
        const validated = validateInquiry(body);
        if (validated.error) {
          return sendJson(res, 400, { error: validated.error }, origin);
        }
        const saveInquiry =
          deps.saveInquiry ||
          (async (data) => {
            const { db } = ensureFirebase();
            const doc = await db.collection("inquiries").add({
              ...data,
              source: "website",
              status: "new",
              createdAt: FieldValue.serverTimestamp(),
            });
            return doc.id;
          });
        const id = await saveInquiry(validated.data);
        return sendJson(res, 201, { ok: true, id }, origin);
      } catch (err) {
        if (err?.status === 400 || err?.status === 413) {
          return sendJson(res, err.status, { error: err.message }, origin);
        }
        console.error("Inquiry error:", err?.message || err);
        return sendJson(
          res,
          500,
          { error: "Could not save inquiry right now. Please try again." },
          origin,
        );
      }
    }

    if (req.method === "POST" && url.pathname === "/api/sathi") {
      if (!checkRateLimit(`sathi:${ip}`, 25, 10 * 60 * 1000)) {
        return sendJson(
          res,
          429,
          { error: "Too many messages right now. Please pause and try again." },
          origin,
        );
      }
      try {
        const body = await readJson(req);
        const message = cleanText(body?.message, 800);
        const lang =
          body?.lang === "ne" || /[\u0900-\u097F]/.test(message) ? "ne" : "en";
        if (!message) {
          return sendJson(
            res,
            400,
            { error: "Please enter a question." },
            origin,
          );
        }
        if (CRISIS_RE.test(message)) {
          return sendJson(res, 200, crisisReply(lang), origin);
        }
        const asker = deps.askSathi || askGemini;
        const result = await asker(message, body?.history, lang);
        return sendJson(res, 200, result, origin);
      } catch (err) {
        if (err?.status === 400 || err?.status === 413) {
          return sendJson(res, err.status, { error: err.message }, origin);
        }
        console.error("Sathi error:", err?.message || err);
        return sendJson(
          res,
          502,
          { error: "Sathi could not respond right now. Please try again." },
          origin,
        );
      }
    }

    if (req.method === "GET" && url.pathname === "/api/me") {
      try {
        const bearer = (req.headers.authorization || "").replace(/^Bearer /, "");
        if (!bearer) return sendJson(res, 401, { error: "Sign in required." }, origin);
        const verify = deps.verifyToken || ((t) => ensureFirebase().auth.verifyIdToken(t, true));
        const decoded = await verify(bearer);
        return sendJson(
          res,
          200,
          {
            uid: decoded.uid,
            email: decoded.email || "",
            name: decoded.name || "",
            isAdmin: isAdminUser(decoded),
          },
          origin,
        );
      } catch {
        return sendJson(res, 401, { error: "Authentication failed." }, origin);
      }
    }

    if (req.method === "GET" && url.pathname === "/api/admin/inquiries") {
      try {
        const bearer = (req.headers.authorization || "").replace(/^Bearer /, "");
        if (!bearer) {
          return sendJson(res, 401, { error: "Sign in required." }, origin);
        }
        const verify = deps.verifyToken || ((t) => ensureFirebase().auth.verifyIdToken(t, true));
        const decoded = await verify(bearer);
        if (!isAdminUser(decoded)) {
          return sendJson(res, 403, { error: "Admin access required." }, origin);
        }
        const listInquiries =
          deps.listInquiries ||
          (async () => {
            const { db } = ensureFirebase();
            const snap = await db
              .collection("inquiries")
              .orderBy("createdAt", "desc")
              .limit(100)
              .get();
            return snap.docs.map((doc) => {
              const d = doc.data();
              return {
                id: doc.id,
                ...d,
                createdAt: serializeTimestamp(d.createdAt),
                updatedAt: serializeTimestamp(d.updatedAt),
              };
            });
          });
        const items = await listInquiries();
        return sendJson(res, 200, { inquiries: items }, origin);
      } catch (err) {
        console.error("Admin inquiry read failed:", err?.message || err);
        return sendJson(res, 401, { error: "Authentication failed." }, origin);
      }
    }

    const patchMatch = url.pathname.match(/^\/api\/admin\/inquiries\/([a-zA-Z0-9_-]{1,128})$/);
    if (req.method === "PATCH" && patchMatch) {
      try {
        const bearer = (req.headers.authorization || "").replace(/^Bearer /, "");
        if (!bearer) return sendJson(res, 401, { error: "Sign in required." }, origin);
        const verify = deps.verifyToken || ((t) => ensureFirebase().auth.verifyIdToken(t, true));
        const decoded = await verify(bearer);
        if (!isAdminUser(decoded)) {
          return sendJson(res, 403, { error: "Admin access required." }, origin);
        }
        const body = await readJson(req);
        const status = String(body?.status || "").trim();
        if (!["new", "reviewed", "archived"].includes(status)) {
          return sendJson(res, 400, { error: "Invalid status." }, origin);
        }
        const docId = patchMatch[1];
        const updateInquiry =
          deps.updateInquiry ||
          (async (id, nextStatus) => {
            const { db } = ensureFirebase();
            await db.collection("inquiries").doc(id).update({
              status: nextStatus,
              updatedAt: FieldValue.serverTimestamp(),
              updatedBy: decoded.email || decoded.uid,
            });
          });
        await updateInquiry(docId, status);
        return sendJson(res, 200, { ok: true, id: docId, status }, origin);
      } catch (err) {
        if (err?.status === 400 || err?.status === 413) {
          return sendJson(res, err.status, { error: err.message }, origin);
        }
        console.error("Admin inquiry update failed:", err?.message || err);
        return sendJson(res, 500, { error: "Could not update inquiry." }, origin);
      }
    }

    return sendJson(res, 404, { error: "Not found." }, origin);
  });
}

if (require.main === module) {
  const server = createServer();
  server.listen(PORT, "0.0.0.0", () => {
    console.log(`cwn-api listening on :${PORT}`);
  });
}

module.exports = {
  createServer,
  validateInquiry,
  crisisReply,
  fallbackSathiReply,
  CRISIS_RE,
};
