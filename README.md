# Spotify Database (ISYS 464 Final Project)

Group: Mukisa Lubega, Evan Twiford, Jack ten Bosch

## Who owns what

| File | Contents | Owner |
|---|---|---|
| `sql/01_tables_part1.sql` | Creates `spotify_db`; SUBSCRIPTION_PLAN, GENRE, RECORD_LABEL, PROFILE, LISTENER | Mukisa |
| `sql/02_tables_part2.sql` | ARTIST, ALBUM, TRACK, CREDIT_ROLE, TRACK_CREDIT | Evan |
| `sql/03_tables_part3.sql` | CATALOG_LICENSE, PLAYLIST, PLAYLIST_TRACK, LISTENING_HISTORY, ARTIST_ACCESS | Jack |
| `sql/04_load_data.sql` | INSERT statements for every table | Jack |
| `sql/05_queries.sql` | 5+ SELECT queries with their purpose | Evan |
| `report/` | Final Report draft, diagrams, result screenshots | Mukisa |

Each person edits only their own file, so nobody overwrites anyone else's work.

## Order of hand-off

**Due: Thursday, December 17.**

| Step | Owner | Task | Target |
|---|---|---|---|
| 1 | Mukisa | `01_tables_part1.sql` | Done (Fri, Dec 11) |
| 2 | Evan | `02_tables_part2.sql` | Sat, Dec 12 |
| 3 | Jack | `03_tables_part3.sql`, then the data in `04_load_data.sql` | Mon, Dec 14 |
| 4 | Evan | The queries in `05_queries.sql`, with a screenshot of each result | Tue, Dec 15 |
| 5 | Mukisa | Combine the files into one `Spotify_Final.sql` (see below) and finish the report | Wed, Dec 16 |
| 6 | Mukisa | Final check and submit | Thu, Dec 17 |

Wednesday leaves a day of buffer before the deadline. If you're running behind, say so in the group chat early so the next person can plan.

## How to build the database (MySQL Workbench)

The files must run **in order**: each one depends on the tables created before it.

1. Open MySQL Workbench and connect to your local server.
2. File > Open SQL Script > `sql/01_tables_part1.sql`, then click the lightning bolt (Execute all).
3. Repeat for `02`, `03`, `04`, then `05`.
4. Click the refresh icon in the Schemas panel to see `spotify_db`.

`01` starts with `DROP DATABASE IF EXISTS spotify_db`, so running 01 through 05 again always gives everyone the same clean database.

## Workflow

1. Pull the latest files from GitHub (GitHub Desktop: Fetch origin, then Pull).
   No Git experience? Open the repo on github.com and use **Add file > Upload files** to add or replace your file instead.
2. Run every file in order, from `01` up to yours, to rebuild the database.
3. Write and test your file in Workbench until it runs with no red errors.
4. Re-run everything from `01` to confirm the whole chain still works.
5. Commit with a clear message (for example, "Add Part 2 catalog tables") and push.
6. Tell the group in the chat that your part is pushed.

## Making the single SQL file for submission

The professor wants one SQL file. Once everything works, Mukisa combines the files:

- Mac or Git Bash: `cat sql/0*.sql > Spotify_Final.sql`
- Or open each file in order and paste them into one new file in Workbench, then File > Save Script As.

Test the combined file once in Workbench before submitting it.

## Notes

- Requires MySQL 8.0.16 or later (CHECK constraints are enforced).
- Rules a CHECK constraint can't express (they need another table or today's date) can be enforced with triggers.
- If an UPDATE or DELETE fails with error 1175 in Workbench, it's Safe Updates mode: add the primary key to the WHERE clause, or turn it off under Edit > Preferences > SQL Editor.
