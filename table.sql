-- Create a dedicated schema
CREATE SCHEMA IF NOT EXISTS streaming AUTHORIZATION CURRENT_USER;
SET search_path = streaming, public;

-- Lookup tables
CREATE TABLE languages (
  lang_code TEXT PRIMARY KEY,
  name      TEXT NOT NULL
);

CREATE TABLE genres (
  genre_id   BIGSERIAL PRIMARY KEY,
  name       TEXT NOT NULL UNIQUE
);

CREATE TABLE roles (
  role_id BIGSERIAL PRIMARY KEY,
  name    TEXT NOT NULL UNIQUE  -- e.g., 'Actor','Director','Writer'
);

-- Core account domain
CREATE TABLE users (
  user_id       BIGSERIAL PRIMARY KEY,
  email         TEXT NOT NULL UNIQUE,
  phone         TEXT,
  country       TEXT,
  password_hash TEXT NOT NULL,
  name          TEXT NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  status        TEXT NOT NULL DEFAULT 'active'
);

CREATE TABLE profiles (
  profile_id       BIGSERIAL PRIMARY KEY,
  user_id          BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  name             TEXT NOT NULL,
  avatar           TEXT,
  maturity_rating  TEXT,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, name)
);

CREATE TABLE devices (
  device_id     BIGSERIAL PRIMARY KEY,
  user_id       BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  device_type   TEXT NOT NULL,           -- phone, tablet, tv, etc.
  device_name   TEXT,
  operating_system TEXT,
  app_version   TEXT,
  registered_on TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_active   TIMESTAMPTZ
);

-- Content domain
CREATE TABLE content (
  content_id        BIGSERIAL PRIMARY KEY,
  title             TEXT NOT NULL,
  type              TEXT NOT NULL CHECK (type IN ('movie','series')),
  description       TEXT,
  release_date      DATE,
  duration_minutes  INTEGER,             -- for movies; series duration lives on episodes
  age_rating        TEXT
);

CREATE UNIQUE INDEX content_title_type_uq
  ON content (lower(title), type);

CREATE TABLE content_genres (
  content_id BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  genre_id   BIGINT NOT NULL REFERENCES genres(genre_id) ON DELETE CASCADE,
  PRIMARY KEY (content_id, genre_id)
);

CREATE TABLE people (
  person_id BIGSERIAL PRIMARY KEY,
  name      TEXT NOT NULL
);

CREATE UNIQUE INDEX people_name_uq ON people (lower(name));

CREATE TABLE content_people (
  content_id BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  person_id  BIGINT NOT NULL REFERENCES people(person_id) ON DELETE CASCADE,
  role_id    BIGINT NOT NULL REFERENCES roles(role_id) ON DELETE RESTRICT,
  PRIMARY KEY (content_id, person_id, role_id)
);

CREATE TABLE seasons (
  season_id    BIGSERIAL PRIMARY KEY,
  content_id   BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  title        TEXT,
  season_no    INTEGER NOT NULL CHECK (season_no > 0),
  release_date DATE,
  UNIQUE (content_id, season_no)
);

CREATE TABLE episodes (
  episode_id       BIGSERIAL PRIMARY KEY,
  season_id        BIGINT NOT NULL REFERENCES seasons(season_id) ON DELETE CASCADE,
  title            TEXT NOT NULL,
  synopsis         TEXT,
  episode_no       INTEGER NOT NULL CHECK (episode_no > 0),
  release_date     DATE,
  duration_minutes INTEGER NOT NULL CHECK (duration_minutes > 0),
  UNIQUE (season_id, episode_no)
);

-- Tracks and languages
CREATE TABLE audio_tracks (
  audio_id    BIGSERIAL PRIMARY KEY,
  content_id  BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  lang_code   TEXT NOT NULL REFERENCES languages(lang_code) ON DELETE RESTRICT,
  channels    INTEGER,
  codec       TEXT,
  UNIQUE (content_id, lang_code, COALESCE(codec,'unknown'), COALESCE(channels,0))
);

CREATE TABLE subtitle_tracks (
  subtitle_id   BIGSERIAL PRIMARY KEY,
  content_id    BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  language_code TEXT NOT NULL REFERENCES languages(lang_code) ON DELETE RESTRICT,
  format        TEXT,                   -- e.g., 'SRT','VTT'
  sdh           BOOLEAN NOT NULL DEFAULT FALSE,
  UNIQUE (content_id, language_code, COALESCE(format,'unknown'), sdh)
);

-- Licensing
CREATE TABLE licenses (
  license_id  BIGSERIAL PRIMARY KEY,
  content_id  BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  rights_type TEXT NOT NULL,            -- e.g., 'SVOD','TVOD'
  region_code TEXT NOT NULL,            -- e.g., ISO region or market code
  starts_on   DATE NOT NULL,
  ends_on     DATE NOT NULL,
  CHECK (ends_on >= starts_on)
);

-- Engagement: watchlist, reviews/ratings, history
CREATE TABLE watchlists (
  watchlist_id BIGSERIAL PRIMARY KEY,
  profile_id   BIGINT NOT NULL REFERENCES profiles(profile_id) ON DELETE CASCADE,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (profile_id)
);

CREATE TABLE watchlist_items (
  watchlist_id BIGINT NOT NULL REFERENCES watchlists(watchlist_id) ON DELETE CASCADE,
  content_id   BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  added_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (watchlist_id, content_id)
);

CREATE TABLE reviews (
  review_id   BIGSERIAL PRIMARY KEY,
  profile_id  BIGINT NOT NULL REFERENCES profiles(profile_id) ON DELETE CASCADE,
  content_id  BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  title       TEXT,
  body        TEXT,
  stars       INTEGER NOT NULL CHECK (stars BETWEEN 1 AND 5),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (profile_id, content_id)
);

CREATE TABLE viewing_history (
  history_id    BIGSERIAL PRIMARY KEY,
  profile_id    BIGINT NOT NULL REFERENCES profiles(profile_id) ON DELETE CASCADE,
  content_id    BIGINT NOT NULL REFERENCES content(content_id) ON DELETE CASCADE,
  episode_id    BIGINT REFERENCES episodes(episode_id) ON DELETE SET NULL,
  started_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  completed_at  TIMESTAMPTZ,
  progress_sec  INTEGER NOT NULL DEFAULT 0 CHECK (progress_sec >= 0)
);

-- Subscriptions, plans, payments
CREATE TABLE plans (
  plan_id       BIGSERIAL PRIMARY KEY,
  name          TEXT NOT NULL UNIQUE,
  price         NUMERIC(10,2) NOT NULL CHECK (price >= 0),
  currency      TEXT NOT NULL,
  video_quality TEXT,                    -- e.g., 'SD','HD','UHD'
  max_devices   INTEGER NOT NULL CHECK (max_devices > 0),
  max_profiles  INTEGER NOT NULL CHECK (max_profiles > 0),
  ads_supported BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE subscriptions (
  subscription_id BIGSERIAL PRIMARY KEY,
  user_id         BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  plan_id         BIGINT NOT NULL REFERENCES plans(plan_id) ON DELETE RESTRICT,
  status          TEXT NOT NULL,        -- e.g., 'active','paused','canceled'
  auto_renew      BOOLEAN NOT NULL DEFAULT TRUE,
  start_date      DATE NOT NULL,
  end_date        DATE,
  CHECK (end_date IS NULL OR end_date >= start_date)
);

CREATE TABLE payments (
  payment_id      BIGSERIAL PRIMARY KEY,
  subscription_id BIGINT NOT NULL REFERENCES subscriptions(subscription_id) ON DELETE CASCADE,
  amount          NUMERIC(10,2) NOT NULL CHECK (amount >= 0),
  currency        TEXT NOT NULL,
  state           TEXT NOT NULL,        -- e.g., 'paid','failed','refunded'
  method          TEXT,                  -- e.g., 'card','upi','paypal'
  transaction_id  TEXT UNIQUE,
  paid_at         TIMESTAMPTZ
);

-- Helpful indexes
CREATE INDEX idx_profiles_user ON profiles(user_id);
CREATE INDEX idx_devices_user ON devices(user_id);
CREATE INDEX idx_content_type ON content(type);
CREATE INDEX idx_episodes_season ON episodes(season_id);
CREATE INDEX idx_audio_content ON audio_tracks(content_id);
CREATE INDEX idx_subtitle_content ON subtitle_tracks(content_id);
CREATE INDEX idx_watch_items_content ON watchlist_items(content_id);
CREATE INDEX idx_reviews_content ON reviews(content_id);
CREATE INDEX idx_history_profile_time ON viewing_history(profile_id, started_at DESC);
CREATE INDEX idx_subscriptions_user ON subscriptions(user_id);
CREATE INDEX idx_payments_sub ON payments(subscription_id);
