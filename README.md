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

## Getting the repo and pushing your work

You're a collaborator, so you don't need to fork. Clone this repo directly and push straight to `main`.

**Before you start:** accept the collaborator invite (check your email, or open the repo page and accept the banner). Until you accept, the repo shows a 404.

**Keep the exact filenames.** Save your work as your assigned file (for example `02_tables_part2.sql`), replacing the starter file. A file with a different name, like `02_tables_part2 - Name.sql`, ends up next to the original instead of replacing it, and breaks the run order and the combined submission file.

### Option A: GitHub Desktop (recommended)

Install it from desktop.github.com and sign in with your GitHub account.

**Clone (one time only)**
1. File > Clone Repository.
2. On the GitHub.com tab, pick this repository. It only appears after you accept the invite.
3. Choose a local folder (for example, Documents) and click **Clone**.

**Each work session**
1. Click **Fetch origin**, then **Pull origin** if it appears, to get everyone's latest files.
2. In Workbench, File > Open SQL Script and open the files from the cloned `sql` folder. Run `01` up to yours, in order.
3. Edit only your own file and **save it in that same folder**. A copy saved anywhere else won't show up in GitHub Desktop.
4. In GitHub Desktop your file appears under Changes. Write a summary (for example, "Add Part 2 catalog tables"), click **Commit to main**, then **Push origin**.
5. Tell the group in the chat that your part is pushed.

Query screenshots go in `report/screenshots/` as `Q1.png` through `Q5.png`, committed and pushed the same way.

### Option B: command line (Terminal / Git Bash)

```bash
# one time
git clone https://github.com/<owner-username>/<repo-name>.git
cd <repo-name>

# each session
git pull
# ...edit and save your file...
git add sql/<your-file>.sql
git commit -m "Describe what you changed"
git push
```

Replace `<owner-username>` with the GitHub username of whoever owns the repo, and `<repo-name>` with the repository's name (remove the angle brackets).

When Git asks for a password, a regular GitHub password won't work. Run `gh auth login` (GitHub CLI) before cloning, or use a **personal access token** in place of the password.

### No install option

Open the `sql` folder on github.com, click **Add file > Upload files**, and upload your file with its exact name to replace the old one.

### If a push is rejected

"Updates were rejected... fetch first" means someone else pushed first. Pull (`git pull`), then push again. Each person edits a different file, so the pull merges without conflicts.

### Before every push

1. Run every file in order, from `01` up to yours, to rebuild the database.
2. Make sure your file runs with no red errors in Workbench.
3. Re-run everything from `01` to confirm the whole chain still works.

## Making the single SQL file for submission

The professor wants one SQL file. Once everything works, Mukisa combines the files:

- Mac or Git Bash: `cat sql/0*.sql > Spotify_Final.sql`
- Or open each file in order and paste them into one new file in Workbench, then File > Save Script As.

Test the combined file once in Workbench before submitting it.

## Notes

- Requires MySQL 8.0.16 or later (CHECK constraints are enforced).
- Rules a CHECK constraint can't express (they need another table or today's date) can be enforced with triggers.
- If an UPDATE or DELETE fails with error 1175 in Workbench, it's Safe Updates mode: add the primary key to the WHERE clause, or turn it off under Edit > Preferences > SQL Editor.
