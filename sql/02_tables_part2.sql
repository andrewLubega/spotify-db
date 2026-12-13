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
