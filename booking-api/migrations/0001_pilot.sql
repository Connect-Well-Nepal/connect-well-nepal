CREATE TABLE slots (id TEXT PRIMARY KEY, starts TEXT NOT NULL, open INTEGER NOT NULL DEFAULT 1);
CREATE TABLE challenges (
  id TEXT PRIMARY KEY, email TEXT NOT NULL, purpose TEXT NOT NULL, value TEXT NOT NULL,
  code_mac TEXT NOT NULL, issued INTEGER NOT NULL, expires INTEGER NOT NULL, attempts INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX challenge_email ON challenges(email,issued);
CREATE INDEX challenge_time ON challenges(issued);
CREATE TABLE bookings (
  id TEXT PRIMARY KEY, email TEXT NOT NULL, slot TEXT NOT NULL REFERENCES slots(id),
  status TEXT NOT NULL CHECK (status IN ('pending','confirmed','declined')), created INTEGER NOT NULL
);
CREATE UNIQUE INDEX one_active_booking ON bookings(slot) WHERE status IN ('pending','confirmed');
CREATE TABLE early_access (email TEXT NOT NULL, role TEXT NOT NULL, created INTEGER NOT NULL, PRIMARY KEY(email,role));
