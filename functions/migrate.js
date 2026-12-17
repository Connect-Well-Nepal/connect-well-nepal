// Offline maintenance tool. Only apply individually reviewed legacy visits.
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { randomUUID } = require("node:crypto");

function legacyTime(raw) {
  if (typeof raw?.toMillis === "function") return raw.toMillis();
  if (typeof raw !== "string" || !/^\d{4}-\d\d-\d\dT\d\d:\d\d/.test(raw))
    return NaN;
  return Date.parse(/[zZ]|[+-]\d\d:?\d\d$/.test(raw) ? raw : raw + "+05:45");
}
async function migrate(db, ref, apply) {
  return db.runTransaction(async (tx) => {
    const a = (await tx.get(ref)).data();
    if (!a || !["pending", "confirmed"].includes(a.status) || a.startMs != null)
      return "ignored";
    const startMs = legacyTime(a.dateTime ?? a.appointmentTime);
    if (!Number.isSafeInteger(startMs)) return "invalid date";
    if (startMs + 1800000 <= Date.now()) return "history";
    const date = new Date(startMs + 345 * 60000).toISOString().slice(0, 10);
    if (
      new Date(startMs + 345 * 60000).getUTCHours() === 23 &&
      new Date(startMs + 345 * 60000).getUTCMinutes() > 30
    )
      return "crosses midnight";
    const people = [a.doctorId, a.patientId];
    if (
      people[0] === people[1] ||
      people.some(
        (p) => typeof p !== "string" || !p.match(/^[a-zA-Z0-9_-]{1,128}$/),
      )
    )
      return "invalid participants";
    const [d, p] = await tx.getAll(
      ...people.map((uid) => db.doc("users/" + uid)),
    );
    if (
      !d.get("isVerifiedDoctor") ||
      p.get("role") !== "patient" ||
      !["video", "voice", "chat"].includes(a.type)
    )
      return "review required";
    const docs = await tx.getAll(
      ...people.map((uid) => db.doc("calendars/" + uid + "_" + date)),
    );
    for (const doc of docs) {
      const entries = doc.get("entries") ?? [];
      if (entries.some((e) => Math.abs(e.startMs - startMs) < 1800000))
        return "conflict";
    }
    if (!apply) return "ready";
    for (const doc of docs)
      tx.set(doc.ref, {
        entries: [...(doc.get("entries") ?? []), { id: ref.id, startMs }],
      });
    tx.update(ref, { date, startMs, room: randomUUID() });
    return "migrated";
  });
}
async function run() {
  const [projectId, flag, visitId] = process.argv.slice(2);
  if (!projectId || (flag && (flag !== "--apply" || !visitId)))
    throw Error("Provide project ID and optionally --apply VISIT_ID");
  const db = getFirestore(initializeApp({ projectId }));
  const visits = db.collection("appointments");
  if (flag) {
    console.log(visitId, await migrate(db, visits.doc(visitId), true));
    return;
  }
  for await (const doc of visits
    .where("status", "in", ["confirmed", "pending"])
    .stream()) {
    const result = await migrate(db, doc.ref, false);
    if (!["ignored", "history"].includes(result)) console.log(doc.id, result);
  }
}
if (require.main === module)
  run().catch((e) => {
    console.error(e.message);
    process.exitCode = 1;
  });
module.exports = { legacyTime, migrate };
