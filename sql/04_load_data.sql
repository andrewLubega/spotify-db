-- =====================================================================
-- ISYS 464 Managing Enterprise Data  |  Spotify Database
-- DATA LOAD (report section 6b)
-- Owner: Jack ten Bosch
--
-- Run 01, 02 and 03 first. Insert parents before children, in this order:
--   SUBSCRIPTION_PLAN, GENRE (top-level genres first, then subgenres),
--   RECORD_LABEL (parent labels first), PROFILE, LISTENER, ARTIST,
--   ALBUM, TRACK, CREDIT_ROLE, TRACK_CREDIT, CATALOG_LICENSE,
--   PLAYLIST, PLAYLIST_TRACK, LISTENING_HISTORY, ARTIST_ACCESS
--
-- Rules the database will enforce while you load (it rejects bad rows):
--   * country / region codes are two UPPERCASE letters (US, GB, SE)
--   * PROFILE.profile_type must match the subtype table you insert into
--   * one 'Editorial' PROFILE row for Spotify (no LISTENER/ARTIST row)
--   * listeners must be at least 13; streams cannot be in the future
--   * artists are signed only to Major/Independent labels (or NULL);
--     unsigned artists release albums through a Distributor label
--   * isrc_code: 2 letters + 3 letters/digits + 7 digits (GBAYE0000351)
--   * seconds_played cannot exceed the track's duration_seconds
--   * ARTIST_ACCESS: first row per artist is an Admin with granted_by NULL;
--     later rows must be granted by an Admin of that same artist
--   * each track gets exactly one 'Primary' credit
--
-- Suggested volume: 5 plans, ~8 genres, ~6 labels (include 1 distributor),
-- ~25 profiles (15 listeners, 9 artists, 1 Editorial), ~12 albums,
-- ~40 tracks, ~60 credits, ~15 licenses, ~6 playlists, ~40 playlist
-- tracks, 100+ streams, ~8 access rows. Enough for GROUP BY and joins
-- to return interesting results.
-- =====================================================================

USE spotify_db;

INSERT INTO SUBSCRIPTION_PLAN VALUES
  (1, 'Free', 0.00, 1, TRUE, FALSE, 'Normal'),
  (2, 'Premium', 11.99, 1, FALSE, TRUE, 'Lossless'),
  (3, 'Family', 19.99, 6, FALSE, TRUE, 'Very High');

INSERT INTO GENRE (genre_name, parent_genre_id) VALUES
  ('Pop', NULL), ('Hip-Hop', NULL), ('Trap', 2);

INSERT INTO RECORD_LABEL (label_name, label_type, country, parent_label_id) VALUES
  ('Universal Music Group', 'Major', 'US', NULL),
  ('Republic Records', 'Major', 'US', 1),
  ('DistroKid', 'Distributor', 'US', NULL);

INSERT INTO PROFILE (display_name, profile_type, follower_count, country) VALUES
  ('Spotify', 'Editorial', 95000000, 'SE'),
  ('Maya Chen', 'Listener', 142, 'US'),
  ('Noah Brooks', 'Listener', 310, 'US'),
  ('Owen Wright', 'Listener', 12, 'US'),
  ('The Weeknd', 'Artist', 92500000, 'CA'),
  ('Kendrick Lamar', 'Artist', 38400000, 'US'),
  ('Luna Solis', 'Artist', 48200, 'US');

INSERT INTO LISTENER VALUES
  (2, 'maya@example.com', 'Maya', 'Chen', '1999-04-12', 'Active', 2),
  (3, 'noah@example.com', 'Noah', 'Brooks', '1995-11-03', 'Active', 2),
  (4, 'owen@example.com', 'Owen', 'Wright', '1994-05-16', 'Suspended', 1);

INSERT INTO ARTIST (profile_id, verified, label_id, genre_id) VALUES
  (5, TRUE, 2, 1), (6, TRUE, 1, 2), (7, FALSE, NULL, 1);

INSERT INTO ALBUM VALUES
  (1, 'Starboy', 'Album', '2016-11-25', 'https://i.scdn.co/1.jpg', 5, 2, 1),
  (2, 'Not Like Us', 'Single', '2024-05-04', 'https://i.scdn.co/2.jpg', 6, 1, 2),
  (3, 'Sunset Strip', 'EP', '2025-04-18', 'https://i.scdn.co/3.jpg', 7, 3, 1);

INSERT INTO TRACK VALUES
  (1, 'Starboy', 1, 1, 230, TRUE, 'USUG11600976', 1),
  (2, 'Sidewalks', 1, 2, 231, TRUE, 'USUG11601105', 1),
  (3, 'Not Like Us', 1, 1, 274, TRUE, 'USUG12400910', 2),
  (4, 'Paper Lanterns', 1, 1, 244, FALSE, 'QZDA62500102', 3);

INSERT INTO CREDIT_ROLE (role_name) VALUES ('Primary'), ('Featured'), ('Producer');

INSERT INTO TRACK_CREDIT VALUES (1, 5, 1), (1, 5, 3), (2, 5, 1), (2, 6, 2), (3, 6, 1), (4, 7, 1);

INSERT INTO CATALOG_LICENSE VALUES
  (1, 'US', '2016-11-25', '2029-12-31', 'Active', 1),
  (2, 'US', '2024-05-04', '2030-05-04', 'Active', 2),
  (3, 'US', '2025-04-18', '2025-12-31', 'Active', 3),
  (4, 'GB', '2025-04-18', '2028-04-18', 'Revoked', 3);

INSERT INTO PLAYLIST (playlist_name, is_public, follower_count, owner_id) VALUES
  ('Today''s Top Hits', TRUE, 34500000, 1),
  ('Late Night Mix', FALSE, 0, 2),
  ('Tour Warm-Up', TRUE, 12000, 5);

INSERT INTO PLAYLIST_TRACK (playlist_id, track_id, position) VALUES
  (1, 1, 1), (1, 2, 2), (1, 3, 3), (2, 1, 1), (2, 3, 2), (2, 4, 3), (3, 1, 1);

INSERT INTO LISTENING_HISTORY VALUES
  (1, SUBDATE(NOW(), 1), 230, 'Mobile', FALSE, 2, 1),
  (2, SUBDATE(NOW(), 3), 210, 'Desktop', FALSE, 3, 1),
  (3, SUBDATE(NOW(), 40), 40, 'Mobile', TRUE, 4, 1),
  (4, SUBDATE(NOW(), 6), 231, 'Web', FALSE, 3, 2),
  (5, SUBDATE(NOW(), 2), 274, 'Speaker', FALSE, 2, 3),
  (6, SUBDATE(NOW(), 4), 260, 'Mobile', FALSE, 2, 3);

INSERT INTO ARTIST_ACCESS (listener_id, artist_id, access_role, granted_by) VALUES
  (3, 5, 'Admin', NULL), (2, 5, 'Editor', 3), (2, 7, 'Admin', NULL);
