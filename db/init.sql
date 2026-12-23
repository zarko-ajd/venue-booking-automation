-- Booking store for the venue demo. Runs automatically on a fresh Postgres volume.
-- If the stack is already running, apply it manually:
--   docker compose exec -T postgres psql -U n8n -d n8n < db/init.sql

CREATE SCHEMA IF NOT EXISTS venue;

CREATE TABLE IF NOT EXISTS venue.bookings (
    id                 SERIAL PRIMARY KEY,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    status             TEXT NOT NULL DEFAULT 'new'
                       CHECK (status IN ('new', 'waiting', 'confirmed', 'declined', 'done')),
    applicant_name     TEXT NOT NULL,
    email              TEXT NOT NULL,
    event_title        TEXT NOT NULL,
    event_type         TEXT,
    space              TEXT,
    starts_at          TIMESTAMPTZ,
    ends_at            TIMESTAMPTZ,
    attendance         INTEGER,
    application        JSONB NOT NULL,
    triage             JSONB NOT NULL,
    hubspot_contact_id TEXT,
    hubspot_deal_id    TEXT,
    calendar_event_id  TEXT,
    decided_at         TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS bookings_status_idx ON venue.bookings (status);
CREATE INDEX IF NOT EXISTS bookings_starts_at_idx ON venue.bookings (starts_at);
