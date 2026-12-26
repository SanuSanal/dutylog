CREATE TABLE users (
  id TEXT PRIMARY KEY,
  google_sub TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Only SHA-256 hashes of session and share tokens are stored.
CREATE TABLE sessions (
  token_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at INTEGER NOT NULL -- unix milliseconds
);
CREATE INDEX sessions_user ON sessions(user_id);

CREATE TABLE rosters (
  id TEXT PRIMARY KEY,
  owner_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX rosters_owner ON rosters(owner_id);

CREATE TABLE share_links (
  token_hash TEXT PRIMARY KEY,
  roster_id TEXT NOT NULL REFERENCES rosters(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX share_links_roster ON share_links(roster_id);

CREATE TABLE duties (
  roster_id TEXT NOT NULL REFERENCES rosters(id) ON DELETE CASCADE,
  date TEXT NOT NULL, -- yyyy-MM-dd
  type TEXT NOT NULL CHECK (type IN ('M', 'E', 'D', 'N', 'O')),
  comment TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (roster_id, date)
);
