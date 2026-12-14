-- =====================================================================
-- ISYS 464 Managing Enterprise Data  |  Spotify Database
-- PART 3 of 3: licensing, playlists, listening activity, artist access
-- Owner: Jack ten Bosch
--
-- Tables: CATALOG_LICENSE, PLAYLIST, PLAYLIST_TRACK, LISTENING_HISTORY, ARTIST_ACCESS
-- Run 01 and 02 first: these tables reference ALBUM, TRACK, PROFILE, LISTENER and ARTIST.
-- =====================================================================

USE spotify_db;

CREATE TABLE CATALOG_LICENSE (
  license_id INT AUTO_INCREMENT PRIMARY KEY,
  region CHAR(2) NOT NULL CHECK (REGEXP_LIKE(region, '^[A-Z]{2}$', 'c')),
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  license_status ENUM('Active','Revoked','Under Review') NOT NULL DEFAULT 'Under Review',
  album_id INT NOT NULL,
  UNIQUE (album_id, region, start_date),
  CHECK (end_date >= start_date),
  FOREIGN KEY (album_id) REFERENCES ALBUM(album_id)
);

CREATE TABLE PLAYLIST (
  playlist_id INT AUTO_INCREMENT PRIMARY KEY,
  playlist_name VARCHAR(100) NOT NULL CHECK (TRIM(playlist_name) <> ''),
  description VARCHAR(300),
  is_public BOOLEAN NOT NULL DEFAULT TRUE,
  created_date DATE NOT NULL DEFAULT (CURDATE()),
  follower_count INT NOT NULL DEFAULT 0 CHECK (follower_count >= 0),
  owner_id INT NOT NULL,
  FOREIGN KEY (owner_id) REFERENCES PROFILE(profile_id)
);

CREATE TABLE PLAYLIST_TRACK (
  playlist_id INT,
  track_id INT,
  position SMALLINT NOT NULL CHECK (position > 0),
  date_added DATETIME NOT NULL DEFAULT NOW(),
  PRIMARY KEY (playlist_id, track_id),
  UNIQUE (playlist_id, position),
  FOREIGN KEY (playlist_id) REFERENCES PLAYLIST(playlist_id) ON DELETE CASCADE,
  FOREIGN KEY (track_id) REFERENCES TRACK(track_id)
);

CREATE TABLE LISTENING_HISTORY (
  listening_history_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  stream_timestamp DATETIME NOT NULL,
  seconds_played SMALLINT NOT NULL CHECK (seconds_played >= 0),
  device_type ENUM('Mobile','Desktop','Web','Speaker') NOT NULL,
  skipped BOOLEAN NOT NULL DEFAULT FALSE,
  listener_id INT NOT NULL,
  track_id INT NOT NULL,
  FOREIGN KEY (listener_id) REFERENCES LISTENER(profile_id),
  FOREIGN KEY (track_id) REFERENCES TRACK(track_id)
);

CREATE TABLE ARTIST_ACCESS (
  listener_id INT,
  artist_id INT,
  access_role ENUM('Admin','Editor','Reader') NOT NULL DEFAULT 'Reader',
  granted_date DATE NOT NULL DEFAULT (CURDATE()),
  granted_by INT,
  PRIMARY KEY (listener_id, artist_id),
  FOREIGN KEY (listener_id) REFERENCES LISTENER(profile_id),
  FOREIGN KEY (artist_id) REFERENCES ARTIST(profile_id),
  FOREIGN KEY (granted_by) REFERENCES LISTENER(profile_id)
);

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
