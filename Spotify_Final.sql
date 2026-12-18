-- =====================================================================
-- ISYS 464 Managing Enterprise Data  |  Spotify Database  |  FINAL SQL FILE
-- Group: Mukisa Lubega, Evan Twiford, Jack ten Bosch
--
-- Contents, in run order:
--   Part 1: database setup + SUBSCRIPTION_PLAN, GENRE, RECORD_LABEL, PROFILE, LISTENER
--   Part 2: ARTIST, ALBUM, TRACK, CREDIT_ROLE, TRACK_CREDIT
--   Part 3: CATALOG_LICENSE, PLAYLIST, PLAYLIST_TRACK, LISTENING_HISTORY, ARTIST_ACCESS
--   Data load for all 15 tables
--   Retrieval queries Q1-Q6
-- Run the whole file from the top (MySQL 8.0.16 or later).
-- =====================================================================

-- =====================================================================
-- ISYS 464 Managing Enterprise Data  |  Spotify Database
-- PART 1 of 3: database setup + foundation tables
-- Owner: Mukisa Lubega
--
-- Tables: SUBSCRIPTION_PLAN, GENRE, RECORD_LABEL, PROFILE, LISTENER
-- None of these depend on tables from Part 2 or Part 3, so this file
-- runs first. Running it again rebuilds the database from scratch.
-- Requires MySQL 8.0.16 or later (CHECK constraints are enforced).
-- =====================================================================

DROP DATABASE IF EXISTS spotify_db;
CREATE DATABASE spotify_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;
USE spotify_db;

-- SUBSCRIPTION_PLAN: the plans Spotify offers (Free, Student, Premium,
-- Duo, Family). Every listener is on exactly one plan.
CREATE TABLE SUBSCRIPTION_PLAN (
    plan_id             INT             NOT NULL AUTO_INCREMENT,
    plan_name           VARCHAR(20)     NOT NULL,
    monthly_price       DECIMAL(5,2)    NOT NULL,
    max_accounts        TINYINT         NOT NULL DEFAULT 1,
    ad_supported        BOOLEAN         NOT NULL DEFAULT FALSE,
    offline_downloads   BOOLEAN         NOT NULL DEFAULT FALSE,
    audio_quality       ENUM('Low', 'Normal', 'High', 'Very High', 'Lossless') NOT NULL,
    CONSTRAINT pk_subscription_plan PRIMARY KEY (plan_id),
    CONSTRAINT uq_plan_name         UNIQUE (plan_name),
    CONSTRAINT chk_plan_name        CHECK (plan_name IN ('Free', 'Student', 'Premium', 'Duo', 'Family')),
    CONSTRAINT chk_plan_price       CHECK (monthly_price >= 0), 
    CONSTRAINT chk_plan_accounts    CHECK (max_accounts BETWEEN 1 AND 6)
);

-- GENRE: lookup list of genres. Unary relationship: a genre can be a
-- subgenre of one parent genre (e.g., Trap under Hip-Hop).
CREATE TABLE GENRE (
    genre_id        INT             NOT NULL AUTO_INCREMENT,
    genre_name      VARCHAR(50)     NOT NULL,
    description     VARCHAR(255)    NULL,
    parent_genre_id INT             NULL,
    CONSTRAINT pk_genre         PRIMARY KEY (genre_id),
    CONSTRAINT uq_genre         UNIQUE (genre_name),
    CONSTRAINT chk_genre_name   CHECK (CHAR_LENGTH(TRIM(genre_name)) > 0),
    CONSTRAINT fk_genre_parent  FOREIGN KEY (parent_genre_id) REFERENCES GENRE (genre_id)
);

-- RECORD_LABEL: majors, independents, and distributors (e.g., DistroKid).
-- Unary relationship: a label can belong to one parent label.
CREATE TABLE RECORD_LABEL (
    label_id        INT             NOT NULL AUTO_INCREMENT,
    label_name      VARCHAR(100)    NOT NULL,
    label_type      ENUM('Major', 'Independent', 'Distributor') NOT NULL,
    country         CHAR(2)         NOT NULL,
    founded_year    YEAR            NULL,
    contact_email   VARCHAR(100)    NULL,
    parent_label_id INT             NULL,
    CONSTRAINT pk_record_label  PRIMARY KEY (label_id),
    CONSTRAINT chk_label_name   CHECK (CHAR_LENGTH(TRIM(label_name)) > 0),
    CONSTRAINT chk_label_country  CHECK (REGEXP_LIKE(country, '^[A-Z]{2}$', 'c')),
    CONSTRAINT chk_label_email  CHECK (contact_email IS NULL OR contact_email LIKE '%_@_%._%'),
    CONSTRAINT fk_label_parent  FOREIGN KEY (parent_label_id) REFERENCES RECORD_LABEL (label_id)
);

-- PROFILE (supertype): every public page on Spotify. profile_type is the
-- subtype discriminator; 'Editorial' profiles (Spotify) have no subtype row.
CREATE TABLE PROFILE (
    profile_id          INT             NOT NULL AUTO_INCREMENT,
    display_name        VARCHAR(100)    NOT NULL,
    profile_type        ENUM('Listener', 'Artist', 'Editorial') NOT NULL, 
    profile_image_url   VARCHAR(255)    NULL,
    follower_count      INT             NOT NULL DEFAULT 0,
    country             CHAR(2)         NOT NULL,
    created_date        DATE            NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT pk_profile           PRIMARY KEY (profile_id),
    CONSTRAINT chk_profile_name     CHECK (CHAR_LENGTH(TRIM(display_name)) > 0),
    CONSTRAINT chk_profile_image    CHECK (profile_image_url IS NULL OR profile_image_url LIKE 'https://%'),
    CONSTRAINT chk_profile_followers  CHECK (follower_count >= 0),
    CONSTRAINT chk_profile_country    CHECK (REGEXP_LIKE(country, '^[A-Z]{2}$', 'c'))
);

-- LISTENER (subtype of PROFILE): a person who streams music.
-- profile_id is both the primary key and a foreign key to PROFILE.
CREATE TABLE LISTENER (
    profile_id      INT                 NOT NULL,
    email           VARCHAR(100)        NOT NULL,
    first_name      VARCHAR(50)         NOT NULL,
    last_name       VARCHAR(50)         NOT NULL,
    date_of_birth   DATE                NOT NULL,
    account_status  ENUM('Active', 'Suspended', 'Closed') NOT NULL DEFAULT 'Active',
    plan_id         INT             NOT NULL,
    CONSTRAINT pk_listener          PRIMARY KEY (profile_id),
    CONSTRAINT uq_listener          UNIQUE (email),
    CONSTRAINT chk_listener_email   CHECK (email LIKE '%_@%._%'),
    CONSTRAINT chk_listener_first   CHECK (CHAR_LENGTH(TRIM(first_name)) > 0),
    CONSTRAINT chk_listener_last    CHECK (CHAR_LENGTH(TRIM(last_name)) > 0),
    CONSTRAINT fk_listener_profile  FOREIGN KEY (profile_id) REFERENCES PROFILE (profile_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_listener_plan     FOREIGN KEY (plan_id) REFERENCES SUBSCRIPTION_PLAN (plan_id)
);

-- Cross-table rules enforced with triggers: a CHECK constraint cannot look
-- at another table or at today's date.

DELIMITER $$

-- A LISTENER row must point to a Listener profile, and listeners must be 13+.
CREATE TRIGGER trg_listener_before_insert
BEFORE INSERT ON LISTENER 
FOR EACH ROW
BEGIN
    IF (SELECT profile_type FROM PROFILE WHERE profile_id = NEW.profile_id) <> 'Listener' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'LISTENER rows must reference a PROFILE with profile_type = Listener';
    END IF;
    IF NEW.date_of_birth > (CURRENT_DATE - INTERVAL 13 YEAR) THEN 
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Listeners must be at least 13 years old';
    END IF;
END$$

-- Keep the 13+ age rule when a date of birth is changed.
CREATE TRIGGER trg_listener_before_update
BEFORE UPDATE ON LISTENER
FOR EACH ROW
BEGIN
    IF NEW.date_of_birth > (CURRENT_DATE - INTERVAL 13 YEAR) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Listeners must be at least 13 years old';
    END IF;
END$$

-- A genre cannot be its own parent.
CREATE TRIGGER trg_genre_before_update
BEFORE UPDATE ON GENRE
FOR EACH ROW
BEGIN
    IF NEW.parent_genre_id = NEW.genre_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A genre cannot be its own parent genre';
    END IF;
END$$

-- A record label cannot be its own parent.
CREATE TRIGGER trg_label_before_update
BEFORE UPDATE ON RECORD_LABEL
FOR EACH ROW
BEGIN
    IF NEW.parent_label_id = NEW.label_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =  'A record label cannot be its own parent label';
    END IF;
END$$

DELIMITER ;



-- =====================================================================
-- ISYS 464 Managing Enterprise Data  |  Spotify Database
-- PART 2 of 3: the music catalog
-- Owner: Evan Twiford
--
-- Tables: ARTIST, ALBUM, TRACK, CREDIT_ROLE, TRACK_CREDIT
-- Run 01_tables_part1.sql first: these tables reference PROFILE, GENRE and RECORD_LABEL.
-- =====================================================================

USE spotify_db;


-- ARTIST (subtype of PROFILE): a performer or group in the catalog.
-- label_id is NULL for independent (unsigned) artists.
CREATE TABLE ARTIST (
    profile_id  INT       NOT NULL,
    verified    BOOLEAN   NOT NULL DEFAULT FALSE,
    bio         TEXT      NULL,
    label_id    INT       NULL,
    genre_id    INT       NOT NULL,
    CONSTRAINT pk_artist          PRIMARY KEY (profile_id),
    CONSTRAINT chk_artist_bio     CHECK (bio IS NULL OR CHAR_LENGTH(bio) <= 1500),
    CONSTRAINT fk_artist_profile  FOREIGN KEY (profile_id) REFERENCES PROFILE (profile_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_artist_label    FOREIGN KEY (label_id) REFERENCES RECORD_LABEL (label_id),
    CONSTRAINT fk_artist_genre    FOREIGN KEY (genre_id) REFERENCES GENRE (genre_id)
);
 
-- ALBUM: a release (Album, EP, or Single) by one primary artist,
-- released through one label or distributor.
CREATE TABLE ALBUM (
    album_id       INT            NOT NULL AUTO_INCREMENT,
    title          VARCHAR(150)   NOT NULL,
    release_type   ENUM('Album','EP','Single') NOT NULL DEFAULT 'Album',
    release_date   DATE           NOT NULL,
    cover_art_url  VARCHAR(255)   NOT NULL,
    artist_id      INT            NOT NULL,
    label_id       INT            NOT NULL,
    genre_id       INT            NOT NULL,
    CONSTRAINT pk_album          PRIMARY KEY (album_id),
    CONSTRAINT chk_album_title   CHECK (CHAR_LENGTH(TRIM(title)) > 0),
    CONSTRAINT chk_album_cover   CHECK (cover_art_url LIKE 'https://%'),
    CONSTRAINT fk_album_artist   FOREIGN KEY (artist_id) REFERENCES ARTIST (profile_id),
    CONSTRAINT fk_album_label    FOREIGN KEY (label_id)  REFERENCES RECORD_LABEL (label_id),
    CONSTRAINT fk_album_genre    FOREIGN KEY (genre_id)  REFERENCES GENRE (genre_id)
);
 
-- TRACK: one recording on a release. No two tracks on an album share
-- the same disc and track number.
CREATE TABLE TRACK (
    track_id          INT            NOT NULL AUTO_INCREMENT,
    title             VARCHAR(150)   NOT NULL,
    disc_number       TINYINT        NOT NULL DEFAULT 1,
    track_number      SMALLINT       NOT NULL,
    duration_seconds  SMALLINT       NOT NULL,
    explicit          BOOLEAN        NOT NULL DEFAULT FALSE,
    isrc_code         CHAR(12)       NOT NULL,
    album_id          INT            NOT NULL,
    CONSTRAINT pk_track             PRIMARY KEY (track_id),
    CONSTRAINT uq_track_isrc        UNIQUE (isrc_code),
    CONSTRAINT uq_track_position    UNIQUE (album_id, disc_number, track_number),
    CONSTRAINT chk_track_title      CHECK (CHAR_LENGTH(TRIM(title)) > 0),
    CONSTRAINT chk_track_disc       CHECK (disc_number >= 1),
    CONSTRAINT chk_track_number     CHECK (track_number >= 1),
    CONSTRAINT chk_track_duration   CHECK (duration_seconds > 0),
    CONSTRAINT chk_track_isrc       CHECK (REGEXP_LIKE(isrc_code, '^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$', 'c')),
    CONSTRAINT fk_track_album       FOREIGN KEY (album_id) REFERENCES ALBUM (album_id)
);
 
-- CREDIT_ROLE: lookup list of roles an artist can have on a track.
CREATE TABLE CREDIT_ROLE (
    role_id      INT            NOT NULL AUTO_INCREMENT,
    role_name    VARCHAR(30)    NOT NULL,
    description  VARCHAR(255)   NULL,
    CONSTRAINT pk_credit_role     PRIMARY KEY (role_id),
    CONSTRAINT uq_role_name       UNIQUE (role_name),
    CONSTRAINT chk_role_name      CHECK (role_name IN ('Primary','Featured','Producer','Lyricist','Composer','Instrumentalist'))
);
 
-- TRACK_CREDIT (associative): which artists contributed to each track
-- and in what role. The three-column key lets one artist hold several
-- roles on the same track.
CREATE TABLE TRACK_CREDIT (
    track_id   INT  NOT NULL,
    artist_id  INT  NOT NULL,
    role_id    INT  NOT NULL,
    CONSTRAINT pk_track_credit         PRIMARY KEY (track_id, artist_id, role_id),
    CONSTRAINT fk_track_credit_track   FOREIGN KEY (track_id)  REFERENCES TRACK (track_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_track_credit_artist  FOREIGN KEY (artist_id) REFERENCES ARTIST (profile_id),
    CONSTRAINT fk_track_credit_role    FOREIGN KEY (role_id)   REFERENCES CREDIT_ROLE (role_id)
);
 
-- Cross-table rules enforced with triggers.
DELIMITER $$
 
CREATE TRIGGER trg_artist_before_insert
BEFORE INSERT ON ARTIST
FOR EACH ROW
BEGIN
    IF (SELECT profile_type FROM PROFILE WHERE profile_id = NEW.profile_id) <> 'Artist' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ARTIST rows must reference a PROFILE with profile_type = Artist';
    END IF;
    IF NEW.label_id IS NOT NULL
       AND (SELECT label_type FROM RECORD_LABEL WHERE label_id = NEW.label_id) = 'Distributor' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Artists can only be signed to Major or Independent labels';
    END IF;
END$$
 
CREATE TRIGGER trg_artist_before_update
BEFORE UPDATE ON ARTIST
FOR EACH ROW
BEGIN
    IF NEW.label_id IS NOT NULL
       AND (SELECT label_type FROM RECORD_LABEL WHERE label_id = NEW.label_id) = 'Distributor' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Artists can only be signed to Major or Independent labels';
    END IF;
END$$
 
DELIMITER ;


-- =====================================================================
-- ISYS 464 Managing Enterprise Data  |  Spotify Database
-- PART 3 of 3: licensing, playlists, listening activity, artist access
-- Owner: Jack ten Bosch
--
-- Tables: CATALOG_LICENSE, PLAYLIST, PLAYLIST_TRACK, LISTENING_HISTORY, ARTIST_ACCESS
-- Run 01 and 02 first: these tables reference ALBUM, TRACK, PROFILE, LISTENER and ARTIST.
-- =====================================================================

USE spotify_db;

-- CATALOG_LICENSE: lets an album stream in one region for a period.
-- The issuing label is the album's label (ALBUM.label_id).
CREATE TABLE CATALOG_LICENSE (
    license_id      INT       NOT NULL AUTO_INCREMENT,
    region          CHAR(2)   NOT NULL,
    start_date      DATE      NOT NULL,
    end_date        DATE      NOT NULL,
    license_status  ENUM('Active','Revoked','Under Review') NOT NULL DEFAULT 'Under Review',
    album_id        INT       NOT NULL,
    CONSTRAINT pk_catalog_license   PRIMARY KEY (license_id),
    CONSTRAINT uq_license_period    UNIQUE (album_id, region, start_date),
    CONSTRAINT chk_license_region   CHECK (REGEXP_LIKE(region, '^[A-Z]{2}$', 'c')),
    CONSTRAINT chk_license_dates    CHECK (end_date >= start_date),
    CONSTRAINT fk_license_album     FOREIGN KEY (album_id) REFERENCES ALBUM (album_id)
);

-- PLAYLIST: owned by any profile (listener, artist, or Editorial).
CREATE TABLE PLAYLIST (
    playlist_id     INT            NOT NULL AUTO_INCREMENT,
    playlist_name   VARCHAR(100)   NOT NULL,
    description     VARCHAR(300)   NULL,
    is_public       BOOLEAN        NOT NULL DEFAULT TRUE,
    created_date    DATE           NOT NULL DEFAULT (CURDATE()),
    follower_count  INT            NOT NULL DEFAULT 0,
    owner_id        INT            NOT NULL,
    CONSTRAINT pk_playlist             PRIMARY KEY (playlist_id),
    CONSTRAINT chk_playlist_name       CHECK (TRIM(playlist_name) <> ''),
    CONSTRAINT chk_playlist_followers  CHECK (follower_count >= 0),
    CONSTRAINT fk_playlist_owner       FOREIGN KEY (owner_id) REFERENCES PROFILE (profile_id)
);

-- PLAYLIST_TRACK (associative): which tracks are in each playlist and in
-- what order. A track appears once per playlist; each position is unique.
CREATE TABLE PLAYLIST_TRACK (
    playlist_id  INT        NOT NULL,
    track_id     INT        NOT NULL,
    position     SMALLINT   NOT NULL,
    date_added   DATETIME   NOT NULL DEFAULT NOW(),
    CONSTRAINT pk_playlist_track        PRIMARY KEY (playlist_id, track_id),
    CONSTRAINT uq_playlist_position     UNIQUE (playlist_id, position),
    CONSTRAINT chk_playlist_position    CHECK (position > 0),
    CONSTRAINT fk_playlist_track_list   FOREIGN KEY (playlist_id) REFERENCES PLAYLIST (playlist_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_playlist_track_track  FOREIGN KEY (track_id) REFERENCES TRACK (track_id)
);

-- LISTENING_HISTORY (associative): one row per stream.
CREATE TABLE LISTENING_HISTORY (
    listening_history_id  BIGINT     NOT NULL AUTO_INCREMENT,
    stream_timestamp      DATETIME   NOT NULL,
    seconds_played        SMALLINT   NOT NULL,
    device_type           ENUM('Mobile','Desktop','Web','Speaker') NOT NULL,
    skipped               BOOLEAN    NOT NULL DEFAULT FALSE,
    listener_id           INT        NOT NULL,
    track_id              INT        NOT NULL,
    CONSTRAINT pk_listening_history  PRIMARY KEY (listening_history_id),
    CONSTRAINT chk_history_seconds   CHECK (seconds_played >= 0),
    CONSTRAINT fk_history_listener   FOREIGN KEY (listener_id) REFERENCES LISTENER (profile_id),
    CONSTRAINT fk_history_track      FOREIGN KEY (track_id)    REFERENCES TRACK (track_id)
);

-- ARTIST_ACCESS (associative): listeners who manage an artist profile.
-- granted_by is NULL only for an artist's first Admin.
CREATE TABLE ARTIST_ACCESS (
    listener_id   INT    NOT NULL,
    artist_id     INT    NOT NULL,
    access_role   ENUM('Admin','Editor','Reader') NOT NULL DEFAULT 'Reader',
    granted_date  DATE   NOT NULL DEFAULT (CURDATE()),
    granted_by    INT    NULL,
    CONSTRAINT pk_artist_access      PRIMARY KEY (listener_id, artist_id),
    CONSTRAINT fk_access_listener    FOREIGN KEY (listener_id) REFERENCES LISTENER (profile_id),
    CONSTRAINT fk_access_artist      FOREIGN KEY (artist_id)   REFERENCES ARTIST (profile_id),
    CONSTRAINT fk_access_granted_by  FOREIGN KEY (granted_by)  REFERENCES LISTENER (profile_id)
);

-- Cross-table rules enforced with triggers.
DELIMITER $$
CREATE TRIGGER trg_history_before_insert BEFORE INSERT ON LISTENING_HISTORY FOR EACH ROW
IF NEW.stream_timestamp > NOW()
  OR NEW.seconds_played > (SELECT duration_seconds FROM TRACK WHERE track_id = NEW.track_id) THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Stream is in the future or exceeds track length';
END IF$$

CREATE TRIGGER trg_access_before_insert BEFORE INSERT ON ARTIST_ACCESS FOR EACH ROW
IF (SELECT IF(COUNT(*) = 0, NEW.granted_by IS NULL AND NEW.access_role = 'Admin',
    SUM(listener_id = NEW.granted_by AND access_role = 'Admin') > 0)
  FROM ARTIST_ACCESS WHERE artist_id = NEW.artist_id) IS NOT TRUE THEN
  SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Must be first Admin (NULL) or granted by an Admin';
END IF$$
DELIMITER ;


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

-- Expanded Dec 13 to the volume above so the retrieval queries return
-- meaningful results. Jack's original rows come first in each INSERT
-- (Sidewalks moved to its real track number; profiles and playlists now
-- have created dates). Catalog names (artists, albums, track titles, labels)
-- are public information; listeners, playlists, streams, ISRC codes,
-- durations and follower counts are made up.

USE spotify_db;

-- SUBSCRIPTION_PLAN (5)
INSERT INTO SUBSCRIPTION_PLAN VALUES
  (1, 'Free', 0.00, 1, TRUE, FALSE, 'Normal'),
  (2, 'Premium', 11.99, 1, FALSE, TRUE, 'Lossless'),
  (3, 'Family', 19.99, 6, FALSE, TRUE, 'Very High'),
  (4, 'Student', 5.99, 1, FALSE, TRUE, 'Very High'),
  (5, 'Duo', 16.99, 2, FALSE, TRUE, 'Very High');

-- GENRE (8): top-level genres before their subgenres
INSERT INTO GENRE (genre_name, parent_genre_id) VALUES
  ('Pop', NULL),
  ('Hip-Hop', NULL),
  ('Trap', 2),
  ('R&B', NULL),
  ('Rock', NULL),
  ('Indie Pop', 1),
  ('Alternative R&B', 4),
  ('Latin', NULL);

-- RECORD_LABEL (9): parent labels before their sub-labels; 2 distributors
INSERT INTO RECORD_LABEL (label_name, label_type, country, parent_label_id) VALUES
  ('Universal Music Group', 'Major', 'US', NULL),
  ('Republic Records', 'Major', 'US', 1),
  ('DistroKid', 'Distributor', 'US', NULL),
  ('Interscope Records', 'Major', 'US', 1),
  ('XL Recordings', 'Independent', 'GB', NULL),
  ('Sony Music Entertainment', 'Major', 'US', NULL),
  ('RCA Records', 'Major', 'US', 6),
  ('CD Baby', 'Distributor', 'US', NULL),
  ('Rimas Entertainment', 'Independent', 'PR', NULL);

-- PROFILE (25): 1 Editorial (Spotify), 15 listeners, 9 artists
INSERT INTO PROFILE (display_name, profile_type, follower_count, country, created_date) VALUES
  ('Spotify', 'Editorial', 95000000, 'SE', '2008-10-07'),
  ('Maya Chen', 'Listener', 142, 'US', '2019-03-14'),
  ('Noah Brooks', 'Listener', 310, 'US', '2018-07-22'),
  ('Owen Wright', 'Listener', 12, 'US', '2021-01-09'),
  ('The Weeknd', 'Artist', 92500000, 'CA', '2011-03-21'),
  ('Kendrick Lamar', 'Artist', 38400000, 'US', '2011-07-02'),
  ('Luna Solis', 'Artist', 48200, 'US', '2024-11-30'),
  ('Priya Patel', 'Listener', 88, 'US', '2020-09-01'),
  ('Diego Ramos', 'Listener', 203, 'MX', '2019-12-18'),
  ('Hannah Lee', 'Listener', 57, 'CA', '2022-04-30'),
  ('Marcus Johnson', 'Listener', 415, 'US', '2017-05-11'),
  ('Sofia Rossi', 'Listener', 34, 'GB', '2023-08-19'),
  ('Ethan Kim', 'Listener', 129, 'US', '2020-02-02'),
  ('Aaliyah Brown', 'Listener', 267, 'US', '2021-10-27'),
  ('Carlos Rivera', 'Listener', 95, 'PR', '2022-06-15'),
  ('Emma Wilson', 'Listener', 18, 'GB', '2025-01-05'),
  ('Jayden Nguyen', 'Listener', 73, 'US', '2023-03-03'),
  ('Olivia Martin', 'Listener', 150, 'CA', '2018-11-11'),
  ('Liam Okafor', 'Listener', 41, 'US', '2024-09-09'),
  ('SZA', 'Artist', 29800000, 'US', '2013-04-10'),
  ('Billie Eilish', 'Artist', 62000000, 'US', '2016-03-30'),
  ('Adele', 'Artist', 33700000, 'GB', '2008-01-28'),
  ('Bad Bunny', 'Artist', 81000000, 'PR', '2016-08-05'),
  ('Travis Scott', 'Artist', 37500000, 'US', '2013-05-21'),
  ('Marco Reyes', 'Artist', 9100, 'US', '2025-06-01');

-- LISTENER (15): profile_id must be a Listener profile
INSERT INTO LISTENER VALUES
  (2, 'maya@example.com', 'Maya', 'Chen', '1999-04-12', 'Active', 2),
  (3, 'noah@example.com', 'Noah', 'Brooks', '1995-11-03', 'Active', 2),
  (4, 'owen@example.com', 'Owen', 'Wright', '1994-05-16', 'Suspended', 1),
  (8, 'priya@example.com', 'Priya', 'Patel', '2003-02-20', 'Active', 4),
  (9, 'diego@example.com', 'Diego', 'Ramos', '1990-08-08', 'Active', 3),
  (10, 'hannah@example.com', 'Hannah', 'Lee', '2006-06-30', 'Active', 1),
  (11, 'marcus@example.com', 'Marcus', 'Johnson', '1988-12-01', 'Active', 2),
  (12, 'sofia@example.com', 'Sofia', 'Rossi', '2002-03-15', 'Active', 4),
  (13, 'ethan@example.com', 'Ethan', 'Kim', '1997-07-07', 'Active', 5),
  (14, 'aaliyah@example.com', 'Aaliyah', 'Brown', '2001-10-21', 'Active', 2),
  (15, 'carlos@example.com', 'Carlos', 'Rivera', '1993-01-25', 'Active', 3),
  (16, 'emma@example.com', 'Emma', 'Wilson', '2009-09-14', 'Active', 1),
  (17, 'jayden@example.com', 'Jayden', 'Nguyen', '2004-04-04', 'Active', 4),
  (18, 'olivia@example.com', 'Olivia', 'Martin', '1985-02-28', 'Closed', 1),
  (19, 'liam@example.com', 'Liam', 'Okafor', '2000-11-19', 'Active', 5);

-- ARTIST (9): label_id NULL = unsigned (Luna Solis, Marco Reyes)
INSERT INTO ARTIST (profile_id, verified, label_id, genre_id) VALUES
  (5, TRUE, 2, 1),
  (6, TRUE, 1, 2),
  (7, FALSE, NULL, 1),
  (20, TRUE, 7, 4),
  (21, TRUE, 4, 1),
  (22, TRUE, 5, 1),
  (23, TRUE, 9, 8),
  (24, TRUE, 6, 3),
  (25, FALSE, NULL, 6);

-- ALBUM (13): unsigned artists release through a Distributor (DistroKid, CD Baby)
INSERT INTO ALBUM VALUES
  (1, 'Starboy', 'Album', '2016-11-25', 'https://i.scdn.co/1.jpg', 5, 2, 1),
  (2, 'Not Like Us', 'Single', '2024-05-04', 'https://i.scdn.co/2.jpg', 6, 1, 2),
  (3, 'Sunset Strip', 'EP', '2025-04-18', 'https://i.scdn.co/3.jpg', 7, 3, 1),
  (4, 'After Hours', 'Album', '2020-03-20', 'https://i.scdn.co/4.jpg', 5, 2, 7),
  (5, 'DAMN.', 'Album', '2017-04-14', 'https://i.scdn.co/5.jpg', 6, 4, 2),
  (6, 'SOS', 'Album', '2022-12-09', 'https://i.scdn.co/6.jpg', 20, 7, 4),
  (7, 'Ctrl', 'Album', '2017-06-09', 'https://i.scdn.co/7.jpg', 20, 7, 4),
  (8, 'HIT ME HARD AND SOFT', 'Album', '2024-05-17', 'https://i.scdn.co/8.jpg', 21, 4, 1),
  (9, '21', 'Album', '2011-01-24', 'https://i.scdn.co/9.jpg', 22, 5, 1),
  (10, 'Un Verano Sin Ti', 'Album', '2022-05-06', 'https://i.scdn.co/10.jpg', 23, 9, 8),
  (11, 'ASTROWORLD', 'Album', '2018-08-03', 'https://i.scdn.co/11.jpg', 24, 6, 3),
  (12, 'Night Bus', 'EP', '2025-09-12', 'https://i.scdn.co/12.jpg', 25, 8, 6),
  (13, 'Gold Hour', 'Single', '2025-10-03', 'https://i.scdn.co/13.jpg', 7, 3, 6);

-- TRACK (40): Jack's 4 tracks keep IDs 1-4; Sidewalks moved to its real
-- position (track 9 on Starboy). ISRC codes are made up but follow the format.
INSERT INTO TRACK VALUES
  (1, 'Starboy', 1, 1, 230, TRUE, 'USUG11600976', 1),
  (2, 'Sidewalks', 1, 9, 231, TRUE, 'USUG11601105', 1),
  (3, 'Not Like Us', 1, 1, 274, TRUE, 'USUG12400910', 2),
  (4, 'Paper Lanterns', 1, 1, 244, FALSE, 'QZDA62500102', 3),
  (5, 'Reminder', 1, 4, 219, TRUE, 'USRP11600001', 1),
  (6, 'Die For You', 1, 17, 260, FALSE, 'USRP11600002', 1),
  (7, 'I Feel It Coming', 1, 18, 269, FALSE, 'USRP11600003', 1),
  (8, 'Golden Coast', 1, 2, 198, FALSE, 'QZDK12500001', 3),
  (9, 'Night Swim', 1, 3, 212, FALSE, 'QZDK12500002', 3),
  (10, 'Heartless', 1, 7, 198, TRUE, 'USRP12000001', 4),
  (11, 'Blinding Lights', 1, 9, 200, FALSE, 'USRP12000002', 4),
  (12, 'In Your Eyes', 1, 10, 237, FALSE, 'USRP12000003', 4),
  (13, 'Save Your Tears', 1, 11, 215, TRUE, 'USRP12000004', 4),
  (14, 'DNA.', 1, 2, 185, TRUE, 'USIR11700001', 5),
  (15, 'LOYALTY.', 1, 6, 227, TRUE, 'USIR11700002', 5),
  (16, 'HUMBLE.', 1, 8, 177, TRUE, 'USIR11700003', 5),
  (17, 'Kill Bill', 1, 2, 153, TRUE, 'USRC12200001', 6),
  (18, 'Snooze', 1, 8, 201, TRUE, 'USRC12200002', 6),
  (19, 'Good Days', 1, 22, 279, TRUE, 'USRC12200003', 6),
  (20, 'Love Galore', 1, 2, 275, TRUE, 'USRC11700001', 7),
  (21, 'Doves in the Wind', 1, 3, 266, TRUE, 'USRC11700002', 7),
  (22, 'The Weekend', 1, 6, 272, TRUE, 'USRC11700003', 7),
  (23, 'LUNCH', 1, 2, 179, TRUE, 'USIR12400001', 8),
  (24, 'CHIHIRO', 1, 3, 303, FALSE, 'USIR12400002', 8),
  (25, 'BIRDS OF A FEATHER', 1, 4, 210, FALSE, 'USIR12400003', 8),
  (26, 'WILDFLOWER', 1, 5, 261, FALSE, 'USIR12400004', 8),
  (27, 'Rolling in the Deep', 1, 1, 228, FALSE, 'GBXL11100001', 9),
  (28, 'Set Fire to the Rain', 1, 5, 242, FALSE, 'GBXL11100002', 9),
  (29, 'Someone Like You', 1, 11, 285, FALSE, 'GBXL11100003', 9),
  (30, 'Moscow Mule', 1, 1, 245, TRUE, 'PRRM12200001', 10),
  (31, 'Me Porto Bonito', 1, 3, 178, TRUE, 'PRRM12200002', 10),
  (32, 'Tití Me Preguntó', 1, 4, 243, TRUE, 'PRRM12200003', 10),
  (33, 'STARGAZING', 1, 1, 270, TRUE, 'USSM11800001', 11),
  (34, 'SICKO MODE', 1, 3, 312, TRUE, 'USSM11800002', 11),
  (35, 'WAKE UP', 1, 8, 231, TRUE, 'USSM11800003', 11),
  (36, 'BUTTERFLY EFFECT', 1, 15, 190, TRUE, 'USSM11800004', 11),
  (37, 'Night Bus', 1, 1, 204, FALSE, 'USCB12500001', 12),
  (38, 'Late Checkout', 1, 2, 187, FALSE, 'USCB12500002', 12),
  (39, 'Mile Marker', 1, 3, 221, FALSE, 'USCB12500003', 12),
  (40, 'Gold Hour', 1, 1, 176, FALSE, 'QZDK12500003', 13);

-- CREDIT_ROLE (6)
INSERT INTO CREDIT_ROLE (role_name, description) VALUES
  ('Primary', 'Main credited performer'),
  ('Featured', 'Guest performer'),
  ('Producer', 'Produced the recording'),
  ('Lyricist', 'Wrote the lyrics'),
  ('Composer', 'Wrote the music'),
  ('Instrumentalist', 'Played an instrument on the recording');

-- TRACK_CREDIT (69): exactly one Primary per track; an artist can hold several roles on one track
INSERT INTO TRACK_CREDIT VALUES
  (1, 5, 1),
  (1, 5, 3),
  (2, 5, 1),
  (2, 6, 2),
  (3, 6, 1),
  (4, 7, 1),
  (5, 5, 1),
  (6, 5, 1),
  (7, 5, 1),
  (8, 7, 1),
  (9, 7, 1),
  (10, 5, 1),
  (11, 5, 1),
  (12, 5, 1),
  (13, 5, 1),
  (14, 6, 1),
  (15, 6, 1),
  (16, 6, 1),
  (17, 20, 1),
  (18, 20, 1),
  (19, 20, 1),
  (20, 20, 1),
  (21, 20, 1),
  (22, 20, 1),
  (23, 21, 1),
  (24, 21, 1),
  (25, 21, 1),
  (26, 21, 1),
  (27, 22, 1),
  (28, 22, 1),
  (29, 22, 1),
  (30, 23, 1),
  (31, 23, 1),
  (32, 23, 1),
  (33, 24, 1),
  (34, 24, 1),
  (35, 24, 1),
  (36, 24, 1),
  (37, 25, 1),
  (38, 25, 1),
  (39, 25, 1),
  (40, 7, 1),
  (21, 6, 2),
  (35, 5, 2),
  (39, 7, 2),
  (11, 5, 3),
  (13, 5, 3),
  (6, 5, 4),
  (14, 6, 4),
  (16, 6, 4),
  (15, 6, 4),
  (17, 20, 4),
  (19, 20, 4),
  (20, 20, 4),
  (25, 21, 4),
  (24, 21, 4),
  (23, 21, 5),
  (29, 22, 4),
  (27, 22, 4),
  (29, 22, 5),
  (32, 23, 4),
  (34, 24, 3),
  (33, 24, 3),
  (37, 25, 3),
  (38, 25, 3),
  (39, 25, 6),
  (40, 7, 5),
  (8, 7, 6),
  (9, 7, 3);

-- CATALOG_LICENSE (21): includes expired, renewed, revoked and under-review licenses
INSERT INTO CATALOG_LICENSE VALUES
  (1, 'US', '2016-11-25', '2029-12-31', 'Active', 1),
  (2, 'US', '2024-05-04', '2030-05-04', 'Active', 2),
  (3, 'US', '2025-04-18', '2025-12-31', 'Active', 3),
  (4, 'GB', '2025-04-18', '2028-04-18', 'Revoked', 3),
  (5, 'CA', '2016-11-25', '2029-12-31', 'Active', 1),
  (6, 'US', '2020-03-20', '2030-03-20', 'Active', 4),
  (7, 'GB', '2020-03-20', '2030-03-20', 'Active', 4),
  (8, 'US', '2017-04-14', '2027-04-14', 'Active', 5),
  (9, 'US', '2022-12-09', '2032-12-09', 'Active', 6),
  (10, 'US', '2017-06-09', '2026-06-09', 'Active', 7),
  (11, 'US', '2024-05-17', '2034-05-17', 'Active', 8),
  (12, 'GB', '2024-05-17', '2034-05-17', 'Under Review', 8),
  (13, 'US', '2011-01-24', '2031-01-24', 'Active', 9),
  (14, 'GB', '2011-01-24', '2031-01-24', 'Active', 9),
  (15, 'US', '2022-05-06', '2032-05-06', 'Active', 10),
  (16, 'PR', '2022-05-06', '2032-05-06', 'Active', 10),
  (17, 'MX', '2022-05-06', '2032-05-06', 'Active', 10),
  (18, 'US', '2018-08-03', '2028-08-03', 'Active', 11),
  (19, 'US', '2025-09-12', '2027-09-12', 'Active', 12),
  (20, 'US', '2026-01-01', '2028-01-01', 'Active', 3),
  (21, 'US', '2025-10-03', '2027-10-03', 'Under Review', 13);

-- PLAYLIST (8): owned by the Editorial profile, listeners, and an artist
INSERT INTO PLAYLIST (playlist_name, is_public, follower_count, owner_id, created_date) VALUES
  ('Today''s Top Hits', TRUE, 34500000, 1, '2014-01-01'),
  ('Late Night Mix', FALSE, 0, 2, '2023-02-14'),
  ('Tour Warm-Up', TRUE, 12000, 5, '2025-03-01'),
  ('RapCaviar', TRUE, 15800000, 1, '2015-04-01'),
  ('Viva Latino', TRUE, 16200000, 1, '2015-06-01'),
  ('Gym Bangers', TRUE, 58, 3, '2022-01-10'),
  ('Sad Girl Hours', TRUE, 212, 14, '2023-09-30'),
  ('Indie Finds', FALSE, 0, 8, '2025-07-04');

-- PLAYLIST_TRACK (45): a track appears once per playlist; positions are unique
INSERT INTO PLAYLIST_TRACK (playlist_id, track_id, position) VALUES
  (1, 1, 1),
  (1, 2, 2),
  (1, 3, 3),
  (1, 11, 4),
  (1, 17, 5),
  (1, 25, 6),
  (1, 31, 7),
  (1, 34, 8),
  (2, 1, 1),
  (2, 3, 2),
  (2, 4, 3),
  (2, 18, 4),
  (2, 24, 5),
  (2, 6, 6),
  (2, 37, 7),
  (3, 1, 1),
  (3, 11, 2),
  (3, 13, 3),
  (3, 10, 4),
  (3, 12, 5),
  (4, 3, 1),
  (4, 16, 2),
  (4, 14, 3),
  (4, 34, 4),
  (4, 33, 5),
  (4, 36, 6),
  (5, 30, 1),
  (5, 31, 2),
  (5, 32, 3),
  (6, 16, 1),
  (6, 34, 2),
  (6, 3, 3),
  (6, 11, 4),
  (6, 33, 5),
  (7, 29, 1),
  (7, 19, 2),
  (7, 17, 3),
  (7, 20, 4),
  (7, 26, 5),
  (7, 22, 6),
  (8, 4, 1),
  (8, 8, 2),
  (8, 40, 3),
  (8, 39, 4),
  (8, 38, 5);

-- LISTENING_HISTORY (130): timestamps are relative to NOW(), spread over the last ~75 days,
-- so queries about 'the last 28 days' always have data. 4 tracks are never streamed.
INSERT INTO LISTENING_HISTORY VALUES
  (1, SUBDATE(NOW(), 1), 230, 'Mobile', FALSE, 2, 1),
  (2, SUBDATE(NOW(), 3), 210, 'Desktop', FALSE, 3, 1),
  (3, SUBDATE(NOW(), 40), 40, 'Mobile', TRUE, 4, 1),
  (4, SUBDATE(NOW(), 6), 231, 'Web', FALSE, 3, 2),
  (5, SUBDATE(NOW(), 2), 274, 'Speaker', FALSE, 2, 3),
  (6, SUBDATE(NOW(), 4), 260, 'Mobile', FALSE, 2, 3),
  (7, NOW() - INTERVAL 27 DAY - INTERVAL 471 MINUTE, 73, 'Mobile', FALSE, 13, 11),
  (8, NOW() - INTERVAL 3 DAY - INTERVAL 1016 MINUTE, 270, 'Desktop', FALSE, 13, 33),
  (9, NOW() - INTERVAL 1 DAY - INTERVAL 153 MINUTE, 20, 'Speaker', TRUE, 12, 31),
  (10, NOW() - INTERVAL 24 DAY - INTERVAL 333 MINUTE, 151, 'Speaker', FALSE, 2, 1),
  (11, NOW() - INTERVAL 75 DAY - INTERVAL 1294 MINUTE, 12, 'Mobile', TRUE, 2, 37),
  (12, NOW() - INTERVAL 7 DAY - INTERVAL 1116 MINUTE, 210, 'Mobile', FALSE, 16, 25),
  (13, NOW() - INTERVAL 0 DAY - INTERVAL 979 MINUTE, 303, 'Mobile', FALSE, 15, 24),
  (14, NOW() - INTERVAL 64 DAY - INTERVAL 1304 MINUTE, 9, 'Mobile', TRUE, 14, 11),
  (15, NOW() - INTERVAL 6 DAY - INTERVAL 1309 MINUTE, 200, 'Mobile', FALSE, 15, 11),
  (16, NOW() - INTERVAL 13 DAY - INTERVAL 133 MINUTE, 215, 'Mobile', FALSE, 10, 13),
  (17, NOW() - INTERVAL 15 DAY - INTERVAL 312 MINUTE, 243, 'Mobile', FALSE, 18, 32),
  (18, NOW() - INTERVAL 51 DAY - INTERVAL 402 MINUTE, 210, 'Mobile', FALSE, 10, 25),
  (19, NOW() - INTERVAL 23 DAY - INTERVAL 545 MINUTE, 200, 'Speaker', FALSE, 14, 11),
  (20, NOW() - INTERVAL 55 DAY - INTERVAL 1389 MINUTE, 141, 'Mobile', FALSE, 11, 14),
  (21, NOW() - INTERVAL 16 DAY - INTERVAL 1357 MINUTE, 215, 'Mobile', FALSE, 3, 13),
  (22, NOW() - INTERVAL 65 DAY - INTERVAL 1012 MINUTE, 21, 'Speaker', TRUE, 10, 11),
  (23, NOW() - INTERVAL 75 DAY - INTERVAL 1033 MINUTE, 285, 'Mobile', FALSE, 3, 29),
  (24, NOW() - INTERVAL 28 DAY - INTERVAL 216 MINUTE, 275, 'Mobile', FALSE, 15, 20),
  (25, NOW() - INTERVAL 35 DAY - INTERVAL 179 MINUTE, 285, 'Web', FALSE, 15, 29),
  (26, NOW() - INTERVAL 21 DAY - INTERVAL 96 MINUTE, 230, 'Mobile', FALSE, 12, 1),
  (27, NOW() - INTERVAL 6 DAY - INTERVAL 955 MINUTE, 243, 'Mobile', FALSE, 13, 32),
  (28, NOW() - INTERVAL 17 DAY - INTERVAL 10 MINUTE, 178, 'Desktop', FALSE, 17, 31),
  (29, NOW() - INTERVAL 19 DAY - INTERVAL 1380 MINUTE, 14, 'Web', TRUE, 18, 14),
  (30, NOW() - INTERVAL 22 DAY - INTERVAL 444 MINUTE, 312, 'Speaker', FALSE, 14, 34),
  (31, NOW() - INTERVAL 10 DAY - INTERVAL 1293 MINUTE, 200, 'Mobile', FALSE, 17, 11),
  (32, NOW() - INTERVAL 25 DAY - INTERVAL 436 MINUTE, 153, 'Mobile', FALSE, 12, 17),
  (33, NOW() - INTERVAL 63 DAY - INTERVAL 224 MINUTE, 210, 'Desktop', FALSE, 19, 25),
  (34, NOW() - INTERVAL 11 DAY - INTERVAL 843 MINUTE, 231, 'Mobile', FALSE, 17, 35),
  (35, NOW() - INTERVAL 8 DAY - INTERVAL 976 MINUTE, 272, 'Mobile', FALSE, 17, 22),
  (36, NOW() - INTERVAL 2 DAY - INTERVAL 207 MINUTE, 245, 'Speaker', FALSE, 8, 30),
  (37, NOW() - INTERVAL 15 DAY - INTERVAL 766 MINUTE, 109, 'Mobile', FALSE, 11, 25),
  (38, NOW() - INTERVAL 27 DAY - INTERVAL 241 MINUTE, 177, 'Mobile', FALSE, 2, 16),
  (39, NOW() - INTERVAL 18 DAY - INTERVAL 998 MINUTE, 119, 'Web', FALSE, 17, 39),
  (40, NOW() - INTERVAL 6 DAY - INTERVAL 731 MINUTE, 270, 'Desktop', FALSE, 19, 33),
  (41, NOW() - INTERVAL 58 DAY - INTERVAL 1061 MINUTE, 274, 'Mobile', FALSE, 17, 3),
  (42, NOW() - INTERVAL 3 DAY - INTERVAL 955 MINUTE, 210, 'Mobile', FALSE, 3, 25),
  (43, NOW() - INTERVAL 10 DAY - INTERVAL 250 MINUTE, 272, 'Mobile', FALSE, 18, 22),
  (44, NOW() - INTERVAL 58 DAY - INTERVAL 75 MINUTE, 9, 'Mobile', TRUE, 19, 40),
  (45, NOW() - INTERVAL 59 DAY - INTERVAL 650 MINUTE, 72, 'Mobile', FALSE, 18, 29),
  (46, NOW() - INTERVAL 0 DAY - INTERVAL 970 MINUTE, 176, 'Web', FALSE, 2, 40),
  (47, NOW() - INTERVAL 18 DAY - INTERVAL 1145 MINUTE, 210, 'Mobile', FALSE, 15, 25),
  (48, NOW() - INTERVAL 23 DAY - INTERVAL 264 MINUTE, 204, 'Mobile', FALSE, 18, 37),
  (49, NOW() - INTERVAL 5 DAY - INTERVAL 666 MINUTE, 270, 'Mobile', FALSE, 13, 33),
  (50, NOW() - INTERVAL 14 DAY - INTERVAL 618 MINUTE, 153, 'Speaker', FALSE, 2, 17),
  (51, NOW() - INTERVAL 9 DAY - INTERVAL 1200 MINUTE, 178, 'Desktop', FALSE, 18, 31),
  (52, NOW() - INTERVAL 12 DAY - INTERVAL 1117 MINUTE, 116, 'Mobile', FALSE, 11, 17),
  (53, NOW() - INTERVAL 22 DAY - INTERVAL 572 MINUTE, 187, 'Web', FALSE, 18, 32),
  (54, NOW() - INTERVAL 8 DAY - INTERVAL 486 MINUTE, 8, 'Speaker', TRUE, 4, 17),
  (55, NOW() - INTERVAL 2 DAY - INTERVAL 371 MINUTE, 120, 'Mobile', FALSE, 8, 36),
  (56, NOW() - INTERVAL 11 DAY - INTERVAL 958 MINUTE, 23, 'Mobile', TRUE, 15, 11),
  (57, NOW() - INTERVAL 0 DAY - INTERVAL 873 MINUTE, 136, 'Mobile', FALSE, 15, 7),
  (58, NOW() - INTERVAL 71 DAY - INTERVAL 113 MINUTE, 222, 'Desktop', FALSE, 17, 3),
  (59, NOW() - INTERVAL 35 DAY - INTERVAL 1156 MINUTE, 274, 'Mobile', FALSE, 13, 3),
  (60, NOW() - INTERVAL 26 DAY - INTERVAL 1244 MINUTE, 153, 'Speaker', FALSE, 2, 17),
  (61, NOW() - INTERVAL 27 DAY - INTERVAL 1287 MINUTE, 185, 'Mobile', FALSE, 4, 14),
  (62, NOW() - INTERVAL 35 DAY - INTERVAL 306 MINUTE, 312, 'Desktop', FALSE, 3, 34),
  (63, NOW() - INTERVAL 24 DAY - INTERVAL 1055 MINUTE, 230, 'Web', FALSE, 12, 1),
  (64, NOW() - INTERVAL 15 DAY - INTERVAL 474 MINUTE, 174, 'Desktop', FALSE, 18, 16),
  (65, NOW() - INTERVAL 13 DAY - INTERVAL 620 MINUTE, 65, 'Desktop', FALSE, 13, 29),
  (66, NOW() - INTERVAL 10 DAY - INTERVAL 1384 MINUTE, 210, 'Speaker', FALSE, 4, 25),
  (67, NOW() - INTERVAL 5 DAY - INTERVAL 1063 MINUTE, 177, 'Mobile', FALSE, 4, 16),
  (68, NOW() - INTERVAL 30 DAY - INTERVAL 687 MINUTE, 279, 'Mobile', FALSE, 12, 19),
  (69, NOW() - INTERVAL 26 DAY - INTERVAL 530 MINUTE, 269, 'Mobile', FALSE, 3, 7),
  (70, NOW() - INTERVAL 25 DAY - INTERVAL 1393 MINUTE, 177, 'Mobile', FALSE, 14, 16),
  (71, NOW() - INTERVAL 8 DAY - INTERVAL 383 MINUTE, 243, 'Mobile', FALSE, 2, 32),
  (72, NOW() - INTERVAL 23 DAY - INTERVAL 1108 MINUTE, 21, 'Mobile', TRUE, 14, 29),
  (73, NOW() - INTERVAL 21 DAY - INTERVAL 787 MINUTE, 261, 'Desktop', FALSE, 18, 26),
  (74, NOW() - INTERVAL 7 DAY - INTERVAL 548 MINUTE, 9, 'Speaker', TRUE, 2, 20),
  (75, NOW() - INTERVAL 2 DAY - INTERVAL 117 MINUTE, 21, 'Desktop', TRUE, 11, 11),
  (76, NOW() - INTERVAL 70 DAY - INTERVAL 1317 MINUTE, 8, 'Speaker', TRUE, 2, 36),
  (77, NOW() - INTERVAL 11 DAY - INTERVAL 448 MINUTE, 274, 'Web', FALSE, 12, 3),
  (78, NOW() - INTERVAL 18 DAY - INTERVAL 271 MINUTE, 178, 'Mobile', FALSE, 17, 31),
  (79, NOW() - INTERVAL 20 DAY - INTERVAL 106 MINUTE, 237, 'Speaker', FALSE, 18, 12),
  (80, NOW() - INTERVAL 5 DAY - INTERVAL 757 MINUTE, 153, 'Desktop', FALSE, 9, 17),
  (81, NOW() - INTERVAL 27 DAY - INTERVAL 1261 MINUTE, 79, 'Desktop', FALSE, 16, 39),
  (82, NOW() - INTERVAL 14 DAY - INTERVAL 511 MINUTE, 26, 'Mobile', TRUE, 14, 32),
  (83, NOW() - INTERVAL 10 DAY - INTERVAL 928 MINUTE, 103, 'Desktop', FALSE, 8, 35),
  (84, NOW() - INTERVAL 67 DAY - INTERVAL 96 MINUTE, 261, 'Desktop', FALSE, 3, 26),
  (85, NOW() - INTERVAL 22 DAY - INTERVAL 434 MINUTE, 312, 'Desktop', FALSE, 16, 34),
  (86, NOW() - INTERVAL 8 DAY - INTERVAL 963 MINUTE, 243, 'Desktop', FALSE, 2, 32),
  (87, NOW() - INTERVAL 37 DAY - INTERVAL 1360 MINUTE, 227, 'Speaker', FALSE, 19, 15),
  (88, NOW() - INTERVAL 23 DAY - INTERVAL 785 MINUTE, 12, 'Web', TRUE, 9, 11),
  (89, NOW() - INTERVAL 9 DAY - INTERVAL 843 MINUTE, 113, 'Web', FALSE, 18, 19),
  (90, NOW() - INTERVAL 29 DAY - INTERVAL 1222 MINUTE, 312, 'Mobile', FALSE, 3, 34),
  (91, NOW() - INTERVAL 2 DAY - INTERVAL 1145 MINUTE, 10, 'Desktop', TRUE, 9, 16),
  (92, NOW() - INTERVAL 11 DAY - INTERVAL 291 MINUTE, 8, 'Desktop', TRUE, 16, 16),
  (93, NOW() - INTERVAL 18 DAY - INTERVAL 990 MINUTE, 230, 'Desktop', FALSE, 2, 1),
  (94, NOW() - INTERVAL 1 DAY - INTERVAL 861 MINUTE, 178, 'Speaker', FALSE, 8, 31),
  (95, NOW() - INTERVAL 18 DAY - INTERVAL 924 MINUTE, 200, 'Mobile', FALSE, 16, 11),
  (96, NOW() - INTERVAL 9 DAY - INTERVAL 614 MINUTE, 47, 'Mobile', FALSE, 9, 15),
  (97, NOW() - INTERVAL 19 DAY - INTERVAL 1378 MINUTE, 221, 'Mobile', FALSE, 11, 39),
  (98, NOW() - INTERVAL 10 DAY - INTERVAL 292 MINUTE, 274, 'Mobile', FALSE, 9, 3),
  (99, NOW() - INTERVAL 19 DAY - INTERVAL 1298 MINUTE, 312, 'Mobile', FALSE, 15, 34),
  (100, NOW() - INTERVAL 24 DAY - INTERVAL 284 MINUTE, 18, 'Mobile', TRUE, 4, 32),
  (101, NOW() - INTERVAL 46 DAY - INTERVAL 871 MINUTE, 274, 'Mobile', FALSE, 11, 3),
  (102, NOW() - INTERVAL 21 DAY - INTERVAL 1084 MINUTE, 27, 'Mobile', TRUE, 19, 34),
  (103, NOW() - INTERVAL 26 DAY - INTERVAL 180 MINUTE, 198, 'Mobile', FALSE, 17, 8),
  (104, NOW() - INTERVAL 9 DAY - INTERVAL 597 MINUTE, 221, 'Speaker', FALSE, 16, 39),
  (105, NOW() - INTERVAL 10 DAY - INTERVAL 52 MINUTE, 20, 'Web', TRUE, 8, 3),
  (106, NOW() - INTERVAL 0 DAY - INTERVAL 165 MINUTE, 279, 'Mobile', FALSE, 19, 19),
  (107, NOW() - INTERVAL 13 DAY - INTERVAL 73 MINUTE, 149, 'Speaker', FALSE, 16, 25),
  (108, NOW() - INTERVAL 8 DAY - INTERVAL 19 MINUTE, 204, 'Mobile', FALSE, 10, 25),
  (109, NOW() - INTERVAL 23 DAY - INTERVAL 828 MINUTE, 251, 'Speaker', FALSE, 10, 3),
  (110, NOW() - INTERVAL 39 DAY - INTERVAL 1046 MINUTE, 178, 'Mobile', FALSE, 11, 31),
  (111, NOW() - INTERVAL 2 DAY - INTERVAL 910 MINUTE, 185, 'Desktop', FALSE, 17, 14),
  (112, NOW() - INTERVAL 24 DAY - INTERVAL 399 MINUTE, 274, 'Mobile', FALSE, 16, 3),
  (113, NOW() - INTERVAL 9 DAY - INTERVAL 1192 MINUTE, 285, 'Speaker', FALSE, 18, 29),
  (114, NOW() - INTERVAL 6 DAY - INTERVAL 219 MINUTE, 178, 'Mobile', FALSE, 3, 31),
  (115, NOW() - INTERVAL 0 DAY - INTERVAL 820 MINUTE, 274, 'Mobile', FALSE, 17, 3),
  (116, NOW() - INTERVAL 24 DAY - INTERVAL 719 MINUTE, 65, 'Speaker', FALSE, 3, 23),
  (117, NOW() - INTERVAL 18 DAY - INTERVAL 1232 MINUTE, 227, 'Web', FALSE, 3, 15),
  (118, NOW() - INTERVAL 22 DAY - INTERVAL 975 MINUTE, 164, 'Mobile', FALSE, 2, 13),
  (119, NOW() - INTERVAL 20 DAY - INTERVAL 410 MINUTE, 198, 'Mobile', FALSE, 12, 10),
  (120, NOW() - INTERVAL 50 DAY - INTERVAL 70 MINUTE, 15, 'Mobile', TRUE, 4, 25),
  (121, NOW() - INTERVAL 10 DAY - INTERVAL 1246 MINUTE, 210, 'Desktop', FALSE, 4, 25),
  (122, NOW() - INTERVAL 12 DAY - INTERVAL 343 MINUTE, 153, 'Mobile', FALSE, 15, 17),
  (123, NOW() - INTERVAL 2 DAY - INTERVAL 151 MINUTE, 274, 'Mobile', FALSE, 15, 3),
  (124, NOW() - INTERVAL 9 DAY - INTERVAL 1108 MINUTE, 153, 'Web', FALSE, 19, 17),
  (125, NOW() - INTERVAL 0 DAY - INTERVAL 1195 MINUTE, 18, 'Web', TRUE, 16, 6),
  (126, NOW() - INTERVAL 16 DAY - INTERVAL 1207 MINUTE, 177, 'Web', FALSE, 18, 16),
  (127, NOW() - INTERVAL 67 DAY - INTERVAL 1070 MINUTE, 222, 'Speaker', FALSE, 4, 7),
  (128, NOW() - INTERVAL 26 DAY - INTERVAL 1201 MINUTE, 261, 'Mobile', FALSE, 16, 26),
  (129, NOW() - INTERVAL 21 DAY - INTERVAL 283 MINUTE, 215, 'Mobile', FALSE, 19, 13),
  (130, NOW() - INTERVAL 17 DAY - INTERVAL 626 MINUTE, 13, 'Speaker', TRUE, 16, 13);

-- ARTIST_ACCESS (10): each artist's first row is an Admin with granted_by NULL;
-- later rows are granted by an Admin of the same artist
INSERT INTO ARTIST_ACCESS (listener_id, artist_id, access_role, granted_by) VALUES
  (3, 5, 'Admin', NULL),
  (2, 5, 'Editor', 3),
  (2, 7, 'Admin', NULL),
  (8, 7, 'Editor', 2),
  (9, 25, 'Admin', NULL),
  (10, 25, 'Reader', 9),
  (11, 20, 'Admin', NULL),
  (12, 20, 'Editor', 11),
  (13, 6, 'Admin', NULL),
  (14, 6, 'Reader', 13);


USE spotify_db;

-- Q1: active Premium listeners with email and price sorted by last name
SELECT l.first_name,
       l.last_name,
       l.email,
       sp.plan_name,
       sp.monthly_price
FROM LISTENER l
JOIN SUBSCRIPTION_PLAN sp ON l.plan_id = sp.plan_id
WHERE l.account_status = 'Active'
  AND sp.plan_name = 'Premium'
ORDER BY l.last_name ASC, l.first_name ASC;

-- Q2: top 10 streamed tracks with primary artist and stream count
SELECT t.title AS track_title,
       p.display_name AS primary_artist,
       COUNT(lh.listening_history_id) AS total_streams
FROM TRACK t
JOIN TRACK_CREDIT tc ON t.track_id = tc.track_id
JOIN CREDIT_ROLE cr ON tc.role_id = cr.role_id
JOIN PROFILE p ON tc.artist_id = p.profile_id
JOIN LISTENING_HISTORY lh ON t.track_id = lh.track_id
WHERE cr.role_name = 'Primary'
GROUP BY t.track_id, t.title, p.display_name
ORDER BY total_streams DESC, t.title ASC
LIMIT 10;

-- Q3: monthly listeners per artist in the last 28 days
SELECT p.display_name AS artist_name,
       COUNT(DISTINCT lh.listener_id) AS monthly_listeners
FROM PROFILE p
JOIN ARTIST a ON p.profile_id = a.profile_id
JOIN TRACK_CREDIT tc ON a.profile_id = tc.artist_id
JOIN CREDIT_ROLE cr ON tc.role_id = cr.role_id
JOIN LISTENING_HISTORY lh ON tc.track_id = lh.track_id
WHERE cr.role_name IN ('Primary', 'Featured')
  AND lh.stream_timestamp >= NOW() - INTERVAL 28 DAY
GROUP BY p.profile_id, p.display_name
ORDER BY monthly_listeners DESC, p.display_name ASC;

-- Q4: albums streamable in the US today
SELECT a.title AS album_title,
       p.display_name AS artist_name,
       a.release_type,
       cl.start_date,
       cl.end_date
FROM ALBUM a
JOIN CATALOG_LICENSE cl ON a.album_id = cl.album_id
JOIN PROFILE p ON a.artist_id = p.profile_id
WHERE cl.region = 'US'
  AND cl.license_status = 'Active'
  AND CURDATE() BETWEEN cl.start_date AND cl.end_date
ORDER BY a.release_date DESC, a.title ASC;

-- Q5: playlists with at least 3 tracks, track count, and total runtime
SELECT pl.playlist_name,
       p.display_name AS owner_name,
       COUNT(pt.track_id) AS track_count,
       SUM(t.duration_seconds) AS total_seconds,
       SEC_TO_TIME(SUM(t.duration_seconds)) AS total_runtime
FROM PLAYLIST pl
JOIN PROFILE p ON pl.owner_id = p.profile_id
JOIN PLAYLIST_TRACK pt ON pl.playlist_id = pt.playlist_id
JOIN TRACK t ON pt.track_id = t.track_id
GROUP BY pl.playlist_id, pl.playlist_name, p.display_name
HAVING COUNT(pt.track_id) >= 3
ORDER BY track_count DESC, pl.playlist_name ASC;

-- Q6: tracks that have never been streamed
SELECT t.track_id,
       t.title AS track_title,
       a.title AS album_title,
       p.display_name AS artist_name
FROM TRACK t
JOIN ALBUM a ON t.album_id = a.album_id
JOIN PROFILE p ON a.artist_id = p.profile_id
LEFT JOIN LISTENING_HISTORY lh ON t.track_id = lh.track_id
WHERE lh.listening_history_id IS NULL
ORDER BY t.track_id ASC;


