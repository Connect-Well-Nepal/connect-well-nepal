const { RtcRole, RtcTokenBuilder } = require("agora-token");
const { createHash } = require("node:crypto");

const minute = 60000,
  duration = 30 * minute,
  offset = 345 * minute;
const days = [
  "Sunday",
  "Monday",
  "Tuesday",
  "Wednesday",
  "Thursday",
  "Friday",
  "Saturday",
];
class VisitError extends Error {}
function check(ok, message = "Visit unavailable.") {
  if (!ok) throw new VisitError(message);
}
function id(value) {
  check(typeof value === "string" && /^[a-zA-Z0-9_-]{1,128}$/.test(value));
  return value;
}
function verified(d) {
  return (
    d?.isVerifiedDoctor === true && ["doctor", "careProvider"].includes(d.role)
  );
}
function minutes(text) {
  check(/^([01]\d|2[0-3]):[0-5]\d$/.test(text), "Invalid clinic hours.");
  return Number(text.slice(0, 2)) * 60 + Number(text.slice(3));
}
// A clinician can opt in for one hour. Offer five-minute boundaries
// inside the next ten minutes without crossing the calendar partition.
function clinicVisit(provider, config) {
  const c = provider?.inPersonBooking;
  const text = (s, limit) =>
    typeof s === "string" && s.trim().length > 0 && s.length <= limit;
  if (!config.inPerson || !c || !text(c.name, 150) ||
      !text(c.address, 250) || !Array.isArray(c.availableDays) ||
      !c.availableDays.length || !c.availableDays.every((d) => days.includes(d)))
    return null;
  try {
    if (minutes(c.availableTimeEnd) - minutes(c.availableTimeStart) < 30)
      return null;
  } catch (error) {
    if (error instanceof VisitError) return null;
    throw error;
  }
  return c;
}
const publicLocation = (c) => ({ name: c.name.trim(), address: c.address.trim() });
function quickTimes(provider, date, now) {
  const changed = provider.availableSince?.toMillis?.();
  if (
    !provider.isAvailableNow ||
    !(changed <= now && changed + 60 * minute > now)
  )
    return [];
  const start = (Math.floor(now / (5 * minute)) + 1) * 5 * minute;
  const day = (t) => new Date(t + offset).toISOString().slice(0, 10);
  return [start, start + 5 * minute].filter(
    (t) =>
      day(t) === date &&
      day(t + duration - 1) === date &&
      t < changed + 60 * minute,
  );
}
function slots(provider, date, now) {
  const midnight = Date.parse(date + "T00:00:00Z");
  check(
    /^\d{4}-\d{2}-\d{2}$/.test(date) &&
      Number.isFinite(midnight) &&
      new Date(midnight).toISOString().startsWith(date),
    "Invalid date.",
  );
  const starts = quickTimes(provider, date, now);
  if (!provider.availableDays?.includes(days[new Date(midnight).getUTCDay()]))
    return starts;
  const end = minutes(provider.availableTimeEnd);
  for (let m = minutes(provider.availableTimeStart); m + 30 <= end; m += 30) {
    const time = midnight - offset + m * minute;
    if (time > now && time <= now + 90 * 86400000) starts.push(time);
  }
  return [...new Set(starts)].sort((a, b) => a - b);
}
function nextStatus(visit, uid, action, now) {
  const doctor = visit.doctorId === uid;
  const patient = visit.patientId === uid;
  const open = ["pending", "confirmed"].includes(visit.status);
  if (action === "decline" && doctor && visit.status === "pending" && now < visit.startMs)
    return "declined";
  if (
    action === "cancel" &&
    (doctor || patient) &&
    open &&
    now < visit.startMs + duration
  )
    return "cancelled";
  if (
    action === "confirm" &&
    doctor &&
    visit.status === "pending" &&
    now < visit.startMs + duration
  )
    return "confirmed";
  if (
    action === "complete" &&
    doctor &&
    visit.status === "confirmed" &&
    now >= visit.startMs
  )
    return "completed";
  throw new VisitError("This action is no longer available.");
}
function ticket(visit, uid, now, config) {
  const rtcUid = uid === visit.doctorId ? 1 : uid === visit.patientId ? 2 : 0;
  const remaining = Math.floor((visit.startMs + duration - now) / 1000);
  check(
    rtcUid &&
      visit.status === "confirmed" &&
      ["video", "voice"].includes(visit.type) &&
      now >= visit.startMs - 10 * minute &&
      remaining > 0,
    "Call unavailable. Check your appointment time.",
  );
  const channel =
    "cwn_" + createHash("sha256").update(visit.room).digest("hex").slice(0, 40);
  const ttl = Math.min(remaining, 600);
  const token = RtcTokenBuilder.buildTokenWithUid(
    config.appId,
    config.certificate,
    channel,
    rtcUid,
    RtcRole.PUBLISHER,
    ttl,
    ttl,
  );
  check(token, "Call credentials unavailable.");
  return { appId: config.appId, channel, uid: rtcUid, token, ttl, remaining };
}

async function handle(db, uid, data, config = {}) {
  const {
    action,
    appointmentId,
    doctorId,
    date,
    startMs,
    type,
    symptoms = "",
  } = data;
  const users = db.collection("users"),
    appointments = db.collection("appointments");
  if (action === "requestDeletion") {
    await db
      .collection("deletionRequests")
      .doc(uid)
      .set({ requestedAt: new Date(), uid });
    return {};
  }
  if (action === "directory") {
    const results = await users.where("isVerifiedDoctor", "==", true).get();
    return {
      doctors: results.docs
        .filter((doc) => verified(doc.data()))
        .map((doc) => {
          const {
            name,
            specialty,
            qualification,
            hospitalAffiliation,
            consultationFee,
            availableDays,
            bio,
            yearsOfExperience,
          } = doc.data();
          const clinic = clinicVisit(doc.data(), config);
          return {
            id: doc.id,
            ...(clinic ? { inPersonLocation: publicLocation(clinic) } : {}),
            quick:
              quickTimes(
                doc.data(),
                new Date(Date.now() + offset).toISOString().slice(0, 10),
                Date.now(),
              ).length > 0,
            name,
            specialty,
            qualification,
            hospitalAffiliation,
            consultationFee,
            availableDays,
            bio,
            yearsOfExperience,
          };
        }),
    };
  }
  // One private calendar per person and Nepal date. Reading both in the
  // transaction serializes competing bookings, including overlapping hours.
  const calendar = (person, day) =>
    db.collection("calendars").doc(id(person) + "_" + day);
  const readCalendar = async (tx, person, day) =>
    (await tx.get(calendar(person, day))).data()?.entries ?? [];
  const available = (entries, t) =>
    entries.every((e) => Math.abs(e.startMs - t) >= duration);
  return db.runTransaction(async (tx) => {
    const now = Date.now();
    const ref =
      action === "book"
        ? appointments.doc()
        : action === "slots"
          ? null
          : appointments.doc(id(appointmentId));
    const visit = ref && action !== "book" ? (await tx.get(ref)).data() : null;
    if (action !== "book" && action !== "slots") {
      check(
        visit &&
          [visit.patientId, visit.doctorId].includes(uid) &&
          visit.startMs,
      );
    }
    const providerId = visit?.doctorId ?? id(doctorId);
    const doctor = (await tx.get(users.doc(providerId))).data();
    if (action !== "cancel")
      check(verified(doctor), "Provider is unavailable.");
    if (action === "ticket") return ticket(visit, uid, now, config);
    if (action === "rate") {
      check(
        uid === visit.patientId &&
          visit.status === "completed" &&
          !visit.rating &&
          Number.isInteger(data.rating) &&
          data.rating >= 1 &&
          data.rating <= 5,
      );
      tx.update(ref, { rating: data.rating });
      return {};
    }
    const writes = new Map();
    async function load(person, day) {
      const key = calendar(person, day).path;
      if (!writes.has(key))
        writes.set(key, await readCalendar(tx, person, day));
      return writes.get(key);
    }
    async function release() {
      for (const person of [providerId, visit.patientId]) {
        const list = await load(person, visit.date);
        const i = list.findIndex((e) => e.id === ref.id);
        check(i >= 0, "Reservation requires review.");
        list.splice(i, 1);
      }
    }
    if (["book", "slots", "reschedule"].includes(action)) {
      const patient = (await tx.get(users.doc(uid))).data();
      check(patient?.role === "patient" && providerId !== uid);
      if (visit) {
        check(
          visit.patientId === uid &&
            ["confirmed", "pending"].includes(visit.status) &&
            now < visit.startMs &&
            startMs !== visit.startMs,
        );
        await release();
      }
      const inPerson = type === "in_person";
      const clinic = inPerson ? clinicVisit(doctor, config) : null;
      check(!inPerson || clinic, "This clinician does not offer in-person appointments.");
      check(!visit || (visit.type === "in_person") === inPerson,
        "To change between clinic and online care, request a new appointment.");
      const times = slots(clinic ? {
        availableDays: clinic.availableDays,
        availableTimeStart: clinic.availableTimeStart,
        availableTimeEnd: clinic.availableTimeEnd,
      } : doctor, date, now);
      const a = await load(providerId, date),
        b = await load(uid, date);
      const free = times.filter((t) => available(a, t) && available(b, t));
      if (action === "slots")
        return {
          times: free,
          quick: inPerson ? [] : quickTimes(doctor, date, now).filter((t) => free.includes(t)),
          ...(clinic ? { inPersonLocation: publicLocation(clinic) } : {}),
        };
      check(
        free.includes(startMs),
        "That time is unavailable. Choose another slot.",
      );
      check(
        (["video", "voice", "chat"].includes(type) || !!clinic) &&
          typeof symptoms === "string" &&
          symptoms.length <= 1500,
      );
      const appointment = {
        patientId: uid,
        patientName: patient.name,
        doctorId: providerId,
        doctorName: doctor.name,
        doctorSpecialty: doctor.specialty || "",
        consultationFee: doctor.consultationFee ?? null,
        date,
        startMs,
        dateTime: new Date(startMs).toISOString(),
        type,
        ...(clinic ? { inPersonLocation: publicLocation(clinic) } : {}),
        symptoms,
        status: "pending",
        updatedAt: new Date(now).toISOString(),
        room: require("node:crypto").randomUUID(),
      };
      if (visit) tx.update(ref, appointment);
      else tx.create(ref, { ...appointment, createdAt: appointment.updatedAt });
      for (const list of [a, b]) list.push({ id: ref.id, startMs });
    } else {
      const status = nextStatus(visit, uid, action, now);
      if (status === "cancelled" || status === "declined") await release();
      tx.update(ref, { status, updatedAt: new Date(now).toISOString() });
    }
    for (const [path, entries] of writes) tx.set(db.doc(path), { entries });
    return { id: ref.id };
  });
}
module.exports = { handle, slots, nextStatus, ticket, VisitError };
