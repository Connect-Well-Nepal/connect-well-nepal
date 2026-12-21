const test = require("node:test");
const assert = require("node:assert/strict");
const { slots, ticket, nextStatus, handle } = require("./visits");
const doctor = {
  name: "Clinician",
  role: "doctor",
  isVerifiedDoctor: true,
  availableTimeStart: "09:00",
  availableTimeEnd: "10:15",
  availableDays: ["Monday"],
};
const monday = Date.parse("2030-01-07T03:15:00Z");
const visit = {
  patientId: "p",
  doctorId: "d",
  startMs: monday,
  status: "confirmed",
  type: "video",
  room: "room",
};
test("Nepal Monday, full slots only, exclude elapsed times", () => {
  assert.deepEqual(slots(doctor, "2030-01-07", monday - 1), [
    monday,
    monday + 1800000,
  ]);
  assert.deepEqual(slots(doctor, "2030-01-07", monday), [monday + 1800000]);
  assert.deepEqual(slots(doctor, "2030-01-08", monday), []);
  assert.throws(() => slots(doctor, "2030-02-30", monday));
});
test("only assigned clinician confirms and completes", () => {
  const pending = { ...visit, status: "pending" };
  assert.throws(() => nextStatus(pending, "p", "confirm", monday));
  assert.equal(nextStatus(pending, "d", "confirm", monday), "confirmed");
  assert.throws(() => nextStatus(visit, "d", "complete", monday - 1));
  assert.equal(nextStatus(visit, "d", "complete", monday), "completed");
  assert.throws(() =>
    nextStatus({ ...visit, status: "cancelled" }, "d", "confirm", monday),
  );
});
test("bound call credentials share channel and expire with visit", () => {
  const config = { appId: "a".repeat(32), certificate: "b".repeat(32) };
  const get = (uid, time, v = visit) => ticket(v, uid, time, config);
  const a = get("p", monday - 600000),
    b = get("d", monday + 1799000);
  assert.equal(a.channel, b.channel);
  assert.notEqual(a.uid, b.uid);
  assert.ok(a.token.startsWith("007"));
  assert.equal(b.ttl, 1);
  assert.throws(() => get("p", monday - 600001));
  assert.throws(() => get("p", monday + 1800000));
  assert.throws(() => get("other", monday));
  for (const status of ["pending", "completed", "cancelled"])
    assert.throws(() => get("p", monday, { ...visit, status }));
  assert.throws(() => get("d", monday, { ...visit, type: "chat" }));
});
test(
  "competing bookings, atomic moves, release and privacy",
  { skip: !process.env.FIRESTORE_EMULATOR_HOST },
  async () => {
    const { Firestore } = require("firebase-admin/firestore");
    const db = new Firestore({ projectId: "demo-connect-well" });
    const date = new Date(Date.now() + 86400000 * 7);
    date.setUTCDate(date.getUTCDate() + ((8 - date.getUTCDay()) % 7));
    const day = date.toISOString().slice(0, 10);
    const run = (uid, action, body = {}) =>
      handle(db, uid, { action, ...body });
    try {
      for (const [key, value] of Object.entries({
        d: { ...doctor, licenseNumber: "private" },
        p: { name: "P", role: "patient" },
        q: { name: "Q", role: "patient" },
      }))
        await db.doc("users/" + key).set(value);
      const args = { date: day, doctorId: "d", type: "video" };
      assert.equal(
        (await run("p", "directory")).doctors[0].licenseNumber,
        undefined,
      );
      const { times } = await run("p", "slots", args);
      const results = await Promise.allSettled(
        ["p", "q"].map((uid) =>
          run(uid, "book", { ...args, startMs: times[0] }),
        ),
      );
      assert.equal(
        results.filter((r) => r.status === "fulfilled").length,
        1,
        JSON.stringify(results),
      );
      const win = results[0].status === "fulfilled" ? "p" : "q";
      const other = win === "p" ? "q" : "p";
      const appointmentId = results.find((r) => r.value).value.id;
      await assert.rejects(run(other, "cancel", { appointmentId }));
      await run("d", "confirm", { appointmentId });
      await assert.rejects(
        run(win, "reschedule", {
          ...args,
          appointmentId,
          startMs: times[1] + 1,
        }),
      );
      assert.deepEqual((await run(other, "slots", args)).times, [times[1]]);
      await run(win, "reschedule", {
        ...args,
        appointmentId,
        startMs: times[1],
      });
      assert.equal(
        (await db.doc("appointments/" + appointmentId).get()).get("status"),
        "pending",
      );
      assert.deepEqual((await run(other, "slots", args)).times, [times[0]]);
      await run(win, "cancel", { appointmentId });
      assert.deepEqual((await run(other, "slots", args)).times, times);
    } finally {
      await db.terminate();
    }
  },
);

test(
  "rules isolate participants, privilege fields, slots and chat",
  { skip: !process.env.FIRESTORE_EMULATOR_HOST },
  async () => {
    const project = "demo-connect-well";
    const base =
      "http://" +
      process.env.FIRESTORE_EMULATOR_HOST +
      "/v1/projects/" +
      project +
      "/databases/(default)/documents/";
    const { Firestore } = require("firebase-admin/firestore");
    const db = new Firestore({ projectId: project });
    const enc = (value) =>
      Buffer.from(JSON.stringify(value)).toString("base64url");
    async function access(uid, path, code, fields) {
      const token =
        enc({ alg: "none", typ: "JWT" }) +
        "." +
        enc({
          sub: uid,
          user_id: uid,
          aud: project,
          email_verified: true,
          email: uid + "@example.org",
          iat: Math.floor(Date.now() / 1000),
          exp: Math.floor(Date.now() / 1000) + 600,
          iss: "https://securetoken.google.com/" + project,
        }) +
        ".";
      const response = await fetch(base + path, {
        headers: {
          authorization: "Bearer " + token,
          "content-type": "application/json",
        },
        method: fields ? "PATCH" : "GET",
        body: fields ? JSON.stringify({ fields }) : undefined,
      });
      assert.equal(response.status, code, path + ":" + (await response.text()));
    }
    try {
      await db
        .doc("appointments/example")
        .set({ ...visit, startMs: Date.now() });
      await db
        .doc("appointments/example/messages/m")
        .set({ body: "personal", senderId: "p" });
      await db.doc("users/p").set({ role: "patient", isAdmin: false });
      await db.doc("calendars/private").set({ entries: [] });
      const doctorProfile = {
        id: { stringValue: "newDoc" },
        email: { stringValue: "newDoc@example.org" },
        name: { stringValue: "Test doctor" },
        role: { stringValue: "doctor" },
        isAdmin: { booleanValue: false },
        isVerifiedDoctor: { booleanValue: false },
      };
      await db.doc("users/newDoc").delete();
      await access("newDoc", "users/newDoc", 403, {
        ...doctorProfile,
        isVerifiedDoctor: { booleanValue: true },
      });
      await access("newDoc", "users/newDoc", 200, doctorProfile);
      await access(
        "newDoc",
        "users/newDoc?updateMask.fieldPaths=isVerifiedDoctor",
        403,
        { isVerifiedDoctor: { booleanValue: true } },
      );
      await access("p", "appointments/example", 200);
      await access("d", "appointments/example/messages/m", 200);
      await access("q", "appointments/example", 403);
      await access("q", "appointments/example/messages/m", 403);
      await access("q", "appointments", 403);
      await access("p", "users/p?updateMask.fieldPaths=isAdmin", 403, {
        isAdmin: { booleanValue: true },
      });
      await access("p", "users/p?updateMask.fieldPaths=name", 200, {
        name: { stringValue: "Patient" },
      });
      await access("d", "users/p", 403);
      await access("p", "appointments/example", 403, {
        status: { stringValue: "confirmed" },
      });
      await access("p", "calendars/private", 403);
    } finally {
      await db.terminate();
    }
  },
);
test("old Nepal wall clock and UTC bookings resolve to the same instant", () => {
  const { legacyTime } = require("./migrate");
  assert.equal(legacyTime("2030-01-07T09:00:00.000"), monday);
  assert.equal(legacyTime("2030-01-07T03:15:00Z"), monday);
  assert.equal(legacyTime("2030-01-07T09:00:00+05:45"), monday);
  assert.ok(Number.isNaN(legacyTime(null)));
});
test("short-notice opt-in expires and never crosses midnight", () => {
  const d = {
    ...doctor,
    availableDays: [],
    isAvailableNow: true,
    availableSince: { toMillis: () => monday },
  };
  assert.deepEqual(slots(d, "2030-01-07", monday), [
    monday + 300000,
    monday + 600000,
  ]);
  assert.deepEqual(slots(d, "2030-01-07", monday + 3600000), []);
  const late = monday + 14.75 * 3600000;
  assert.deepEqual(
    slots(
      { ...d, availableSince: { toMillis: () => late } },
      "2030-01-07",
      late,
    ),
    [],
  );
});

test(
  "legacy migration requires explicit approval, reserves both calendars and detects conflicts",
  { skip: !process.env.FIRESTORE_EMULATOR_HOST },
  async () => {
    const { Firestore } = require("firebase-admin/firestore");
    const { migrate } = require("./migrate");
    const db = new Firestore({ projectId: "demo-connect-well" });
    const day = new Date(Date.now() + 4 * 86400000).toISOString().slice(0, 10);
    const record = {
      doctorId: "oldDoc",
      patientId: "oldPatient",
      appointmentTime: day + "T12:15:00",
      type: "video",
      status: "confirmed",
    };
    const first = db.doc("appointments/oldVisit");
    const second = db.doc("appointments/otherVisit");
    try {
      await db.doc("users/oldDoc").set(doctor);
      await db.doc("users/oldPatient").set({ role: "patient" });
      await first.set(record);
      await second.set(record);
      assert.equal(await migrate(db, first, false), "ready");
      assert.equal((await first.get()).get("startMs"), undefined);
      assert.equal(await migrate(db, first, true), "migrated");
      assert.equal(await migrate(db, first, true), "ignored");
      assert.equal(await migrate(db, second, true), "conflict");
      for (const uid of ["oldDoc", "oldPatient"]) {
        const calendar = await db.doc("calendars/" + uid + "_" + day).get();
        assert.deepEqual(calendar.get("entries"), [
          { id: "oldVisit", startMs: Date.parse(day + "T06:30:00Z") },
        ]);
      }
      await handle(db, "oldPatient", {
        action: "cancel",
        appointmentId: "oldVisit",
      });
      assert.equal(await migrate(db, second, true), "migrated");
      await handle(db, "oldPatient", {
        action: "cancel",
        appointmentId: "otherVisit",
      });
    } finally {
      await db.terminate();
    }
  },
);

test("in-person visits use clinic hours, trusted location, and the same provider calendar", async () => {
  const d = new Date(Date.now() + 7 * 86400000);
  const date = d.toISOString().slice(0, 10);
  const weekday = d.toLocaleDateString("en-US", { weekday: "long", timeZone: "UTC" });
  const docs = new Map(Object.entries({
    "users/d": { ...doctor, availableDays: [weekday], inPersonBooking: {
      name: "Fictional Clinic", address: "Test address",
      availableDays: [weekday],
      availableTimeStart: "09:00", availableTimeEnd: "09:30",
    } },
    "users/p": { role: "patient", name: "P" },
    "users/q": { role: "patient", name: "Q" },
  }));
  let serial = 0;
  const ref = (path) => ({ path, id: path.split("/").at(-1) });
  const db = {
    doc: ref,
    collection: (group) => ({ doc: (id = String(++serial)) => ref(group + "/" + id) }),
    runTransaction: async (run) => {
      const pending = new Map();
      const write = (r, v) => pending.set(r.path, structuredClone(v));
      const result = await run({
        get: async (r) => ({ data: () => structuredClone(docs.get(r.path)) }),
        create: write, set: write,
        update: (r, v) => write(r, { ...docs.get(r.path), ...v }),
      });
      for (const [path, value] of pending) docs.set(path, value);
      return result;
    },
  };
  const body = { date, doctorId: "d", type: "in_person" };
  const run = (uid, action, args = {}, config = { inPerson: true }) =>
    handle(db, uid, { ...body, action, ...args }, config);
  await assert.rejects(run("p", "slots", {}, {}), /does not offer/);
  const { times, quick, inPersonLocation } = await run("p", "slots");
  assert.equal(times.length, 1);
  assert.deepEqual(quick, []);
  assert.deepEqual(inPersonLocation, { name: "Fictional Clinic", address: "Test address" });
  const { id } = await run("p", "book", { startMs: times[0], inPersonLocation: { address: "Not trusted" } });
  assert.equal(docs.get("appointments/" + id).status, "pending");
  assert.deepEqual(docs.get("appointments/" + id).inPersonLocation, inPersonLocation);
  assert.equal((await run("q", "slots", { type: "chat" })).times.includes(times[0]), false);
  await assert.rejects(run("q", "book", { startMs: times[0], type: "chat" }), /unavailable/);
  await assert.rejects(run("p", "confirm", { appointmentId: id }));
  await assert.rejects(run("p", "decline", { appointmentId: id }));
  await assert.rejects(run("q", "decline", { appointmentId: id }));
  await run("d", "decline", { appointmentId: id });
  assert.equal(docs.get("appointments/" + id).status, "declined");
  await assert.rejects(run("d", "confirm", { appointmentId: id }));
  assert.deepEqual((await run("p", "slots")).times, times);
  const retry = await run("q", "book", { startMs: times[0] });
  await run("d", "confirm", { appointmentId: retry.id });
  assert.equal(docs.get("appointments/" + retry.id).status, "confirmed");
  await assert.rejects(run("d", "decline", { appointmentId: retry.id }));
  await run("q", "cancel", { appointmentId: retry.id });
  assert.deepEqual((await run("q", "slots")).times, times);
  docs.get("users/d").inPersonBooking.address = "";
  await assert.rejects(run("q", "book", { startMs: times[0] }), /does not offer/);
});
