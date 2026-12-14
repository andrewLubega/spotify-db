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
    IF (SELECT profile_type FROM PROFILE WHERE profile_id = NEW.profile_id) <> 'LISTENER' THEN 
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

