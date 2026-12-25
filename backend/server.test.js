const test = require("node:test");
const assert = require("node:assert/strict");
const {
  createServer,
  validateInquiry,
  CRISIS_RE,
} = require("./server");

test("validateInquiry enforces required fields and email format", () => {
  assert.ok(validateInquiry({ first: "Asha" }).error);
  assert.ok(
    validateInquiry({
      first: "Asha",
      last: "Shrestha",
      email: "bad-email",
      role: "Student",
    }).error,
  );
  const ok = validateInquiry({
    first: "Asha",
    last: "Shrestha",
    email: "asha@example.org",
    role: "School or college representative",
    organization: "Test School",
    message: "Interested in partnering",
    lang: "ne",
  });
  assert.equal(ok.error, undefined);
  assert.equal(ok.data.lang, "ne");
});

test("CRISIS_RE matches urgent English and Nepali phrases", () => {
  assert.equal(CRISIS_RE.test("I am thinking about suicide"), true);
  assert.equal(CRISIS_RE.test("मलाई आत्महत्याको विचार आइरहेको छ"), true);
  assert.equal(CRISIS_RE.test("Need an ambulance now"), true);
  assert.equal(CRISIS_RE.test("How do I breathe better?"), false);
});

test("HTTP endpoints handle health, inquiries, and Sathi crisis routing", async () => {
  const saved = [];
  const server = createServer({
    saveInquiry: async (data) => {
      saved.push(data);
      return "inq-123";
    },
    askSathi: async (msg, _hist, lang) => ({
      urgent: false,
      mode: "ai",
      reply: `echo:${lang}:${msg}`,
    }),
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    const h = await fetch(`${base}/health`);
    assert.equal(h.status, 200);
    assert.equal((await h.json()).ok, true);

    const bad = await fetch(`${base}/api/inquiries`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ first: "Only" }),
    });
    assert.equal(bad.status, 400);

    const good = await fetch(`${base}/api/inquiries`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        first: "Asha",
        last: "Shrestha",
        email: "asha@example.org",
        role: "Clinician or care provider",
        message: "Hello",
      }),
    });
    assert.equal(good.status, 201);
    assert.equal((await good.json()).id, "inq-123");
    assert.equal(saved.length, 1);

    const crisis = await fetch(`${base}/api/sathi`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ message: "I want to hurt myself", lang: "en" }),
    });
    const crisisBody = await crisis.json();
    assert.equal(crisisBody.urgent, true);
    assert.match(crisisBody.reply, /1166/);

    const normal = await fetch(`${base}/api/sathi`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ message: "hello", lang: "ne" }),
    });
    const normalBody = await normal.json();
    assert.equal(normalBody.reply, "echo:ne:hello");
  } finally {
    await new Promise((r) => server.close(r));
  }
});

test("admin routes enforce Firebase token and admin allowlist", async () => {
  const updated = [];
  const server = createServer({
    verifyToken: async (token) => {
      if (token === "admin-tok") {
        return {
          uid: "u1",
          email: "sachinshrestha2635@gmail.com",
          email_verified: true,
          name: "Sachin",
        };
      }
      if (token === "user-tok") {
        return {
          uid: "u2",
          email: "visitor@example.org",
          email_verified: true,
          name: "Visitor",
        };
      }
      throw new Error("Invalid token");
    },
    listInquiries: async () => [
      { id: "inq-1", first: "Asha", last: "S.", email: "a@b.com", role: "Other", status: "new" },
    ],
    updateInquiry: async (id, status) => {
      updated.push({ id, status });
    },
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    assert.equal((await fetch(`${base}/api/admin/inquiries`)).status, 401);
    assert.equal(
      (
        await fetch(`${base}/api/admin/inquiries`, {
          headers: { Authorization: "Bearer user-tok" },
        })
      ).status,
      403,
    );
    const meUser = await (
      await fetch(`${base}/api/me`, {
        headers: { Authorization: "Bearer user-tok" },
      })
    ).json();
    assert.equal(meUser.isAdmin, false);

    const listResp = await fetch(`${base}/api/admin/inquiries`, {
      headers: { Authorization: "Bearer admin-tok" },
    });
    assert.equal(listResp.status, 200);
    assert.equal((await listResp.json()).inquiries.length, 1);

    const patchResp = await fetch(`${base}/api/admin/inquiries/inq-1`, {
      method: "PATCH",
      headers: {
        Authorization: "Bearer admin-tok",
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ status: "reviewed" }),
    });
    assert.equal(patchResp.status, 200);
    assert.deepEqual(updated, [{ id: "inq-1", status: "reviewed" }]);
  } finally {
    await new Promise((r) => server.close(r));
  }
});
