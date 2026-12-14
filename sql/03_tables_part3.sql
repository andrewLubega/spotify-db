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
