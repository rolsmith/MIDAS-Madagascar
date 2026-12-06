# ERROR_LOG.csv: column key

One row per fault. IDs are never reused. A row is updated as the fault moves from found to fixed, and is not deleted once fixed.

| Column | Meaning | Allowed values |
|---|---|---|
| id | Running number | E001, E002, ... |
| date_found | Date we found or confirmed it | YYYY-MM-DD |
| status | Where it stands | suspected, diagnosing, open, fixed, wontfix |
| severity | What it does to the model | blocks_run, changes_results, performance, cosmetic |
| file | File(s), relative to the repository root | |
| line | Line number(s) on `dev` at the time of finding | |
| symptom | What we saw | |
| failure_type | How it shows itself | crash (run stops), silent (runs, wrong results), warning |
| origin | Who introduced it | core (Cornell); Jack (Madagascar extension); Jack (fix to core); external (MATLAB version, data, operating system); undetermined |
| origin_evidence | How the origin was established | usually `git blame` commit and date |
| cause | The root cause, once known | |
| why_missed | Why it was not caught before | new (recently introduced, not yet run); silent (ran without error, wrong results); environment (appears only on another setup); untested path (code that runs only under settings not used before); not yet known |
| proposed_fix | The fix, and anything to avoid | |
| related_ref | Jack's fault ID or another document | e.g. F3b, R1 |
| fixed_commit | Commit on `dev` that fixes it | |
| verified_by | Test or before-and-after comparison | |

Commit `5c3750e` (10 January 2024, author andrew-bu) is Cornell's original code. Commits by fishboyCEO are Jack's.
