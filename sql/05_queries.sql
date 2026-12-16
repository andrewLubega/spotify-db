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
