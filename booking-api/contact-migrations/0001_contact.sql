CREATE TABLE IF NOT EXISTS contact_requests (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  email TEXT NOT NULL,
  role TEXT NOT NULL,
  created INTEGER NOT NULL,
  day INTEGER NOT NULL,
  rate_key TEXT NOT NULL,
  UNIQUE(email, role, day)
);
CREATE INDEX IF NOT EXISTS contact_requests_rate_idx ON contact_requests(rate_key, created);
CREATE INDEX IF NOT EXISTS contact_requests_day_idx ON contact_requests(day);
CREATE INDEX IF NOT EXISTS contact_requests_date_idx ON contact_requests(created);
