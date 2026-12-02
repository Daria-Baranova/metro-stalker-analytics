# Metro 2039 × S.T.A.L.K.E.R. 2: Where to Spend More on Ads

**English** · [Українська](README.uk.md)

Metro 2039 is coming, and the ad budget is limited. This project checks one hypothesis on public Steam data: **are S.T.A.L.K.E.R. 2 players a "warm" audience for Metro?** If they are, the language segments where they stand out should get more ad money.

## Answer

**Base budget in all 7 language segments.** English reviews come from players all over the world, so English is the global test: English-speaking S.T.A.L.K.E.R. 2 players reviewed Metro only **1.19×** more often than Far Cry 5 players (5.8% vs 4.9%). Even the upper end of the 95% CI, 1.30, is below the **1.5×** threshold. The hypothesis was not confirmed.

📄 Full report: [report/report.md](report/report.md) · 📊 Decision table: [results/decision_table.csv](results/decision_table.csv)

| Segment | Decision | Action | Reviewed Metro, × vs Far Cry 5 players (95% CI) |
| --- | --- | --- | --- |
| english | No | Base budget | 1.19 (1.08–1.30) |
| ukrainian | No | Base budget | 0.34 (0.28–0.41) |
| spanish | Low data | As EU-5: Base budget | 1.69 (1.29–2.23) |
| french | Low data | As EU-5: Base budget | 1.47 (0.89–2.45) |
| polish | Low data | As EU-5: Base budget | 1.20 (0.87–1.66) |
| italian | Low data | As EU-5: Base budget | 1.02 (0.41–2.54) |
| german | Low data | As EU-5: Base budget | 0.96 (0.66–1.38) |
| *EU-5 combined* | *No* | *Base budget* | *1.21 (1.03–1.44)* |

## Dashboard

Apache Superset, 6 tabs, one question per tab: where to invest more · did they review Metro more often · did they like Metro · can we trust the numbers · trailer reactions · what to say in ads.

![Dashboard, tab 1](report/img/tab1_decision.png)

## How the decision is made

**Segments** are 7 Steam review languages: English, Ukrainian, German, French, Spanish, Italian, Polish. Plus a fallback row, **EU-5** (German, French, Spanish, Italian and Polish together).

For each segment, we ask **two questions**:

1. **Did they review Metro more often?** (the main question)
   We compare S.T.A.L.K.E.R. 2 players with "ordinary" shooter players: Far Cry 5 players. In each group, we count the share of people who also reviewed a Metro game (Exodus, 2033 Redux or Last Light Redux).
   ✅ The answer is yes if this share is **at least 1.5 times higher** among S.T.A.L.K.E.R. 2 players and the difference is **not random** (a statistical test checks this).
   A review stands in for playing: not every player writes one, and we assume that both groups review equally often.
2. **Did they like Metro?** (a safety check)
   We compare the share of positive Metro Exodus reviews: S.T.A.L.K.E.R. 2 players vs Metro-only players (who reviewed Exodus but not S.T.A.L.K.E.R. 2).
   ✅ The answer is yes if the share among S.T.A.L.K.E.R. 2 players is **no more than 5 percentage points lower**.

**What this means for the budget:**

| Label | When | Budget |
| --- | --- | --- |
| **Yes** | both answers are yes | increase |
| **Test** | reviewed Metro more often, but liked it noticeably less (by more than 5 pp) | test the increase with an A/B test first |
| **No** | did not review Metro more often | base |
| **Low data** | too few people to decide (under 100 in a group) | takes the EU-5 decision |

**Fair play:** the rule was committed to Git **before** I saw any results: [docs/decision_rule.md](docs/decision_rule.md), Oct 20, 2026, commit `f246ce6`. So the thresholds were not tuned to the data. The file is in Ukrainian; its labels map as Так = Yes, Тестово = Test, Ні = No, Мало даних = Low data.

*For analysts:* two-proportion z-test with `|z| ≥ 2.69` (Bonferroni correction for 7 segments), 95% confidence intervals (Wilson; Newcombe for the difference of two shares; Katz log interval for the lift). The intervals are for display only: criterion A uses the stricter Bonferroni threshold. Low data also applies when a group has fewer than 10 cases of an outcome. Criterion B uses the difference itself, without a significance test. All numbers are on dashboard tab 4.

## Architecture

```mermaid
flowchart LR
    A[Steam reviews API] --> D[dlt]
    B[Steam prices + NBU rate] --> D
    C[YouTube comments] --> D
    D --> E[(PostgreSQL: bronze)]
    E --> V[VADER sentiment] --> E
    E --> F[dbt: staging → intermediate → core star schema → marts]
    F --> G[results/decision_table.csv]
    F --> H[Superset dashboard]
    F --> S[MetricFlow semantic layer]
```

- **dlt:** incremental Steam ingestion with retries, parallel chunks and schema contracts.
- **dbt:** 20 models, 7 seeds, 1 snapshot (SCD2 prices), 79 data tests + 5 unit tests, a model contract on `mart_decision`, source freshness, an exposure for the dashboard, a MetricFlow semantic layer (see [below](#semantic-layer-experiment)).
- **Superset:** the dashboard is stored as code in `superset/export/` and imported automatically by `run_all.py`. Superset connects as a read-only database user that sees only the `marts` schema.

**Stack:** Python 3.12 · dlt 1.30 · PostgreSQL 16.15 · dbt-core 1.12.5 (dbt-postgres 1.11, dbt-metricflow 0.16) · Apache Superset 6.1.0 · Docker Compose · vaderSentiment 3.3.2

## Run it yourself

### What you need

- **Git**, to download the repository.
- **Docker Desktop**, installed and running. It runs PostgreSQL and Superset.
- **Python 3.12.** If you have several Python versions, the commands below choose 3.12 explicitly.
- **About 10 GB of free disk space** for Docker Desktop and the images (the Superset image alone is about 2 GB).
- **Internet access.** The data is not stored in Git: `run_all.py` downloads it from public APIs during the run (Steam reviews and prices, NBU exchange rate, YouTube comments).
- **Free ports 5433** (PostgreSQL) **and 8089** (Superset).
- **Optional: a YouTube Data API key.** It is needed only for dashboard tab 5 (trailer reactions). Without it, everything else works, including the decision.

**Time:** the first run without a YouTube key takes about 6 minutes: about 1 minute to build the Superset image and about 5 minutes for the pipeline.

Tested on Windows 11. The macOS and Linux commands are given but not tested.

### Steps

1. Download the repository:
   ```bash
   git clone https://github.com/Daria-Baranova/metro-stalker-analytics.git
   cd metro-stalker-analytics
   ```
2. Copy `.env.example` to `.env` and fill in the values. **Use only letters and digits:** `$` breaks Docker Compose, and `'` breaks the SQL that uses `HASH_SALT`. This command prints a safe random string:
   ```bash
   python -c "import secrets; print(secrets.token_hex(32))"
   ```
   - `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`: any values;
   - `SUPERSET_SECRET_KEY`: a long random string;
   - `SUPERSET_ADMIN_PASSWORD`: make up a password; you will use it to log in to the dashboard;
   - `SUPERSET_DB_PASSWORD`: a random string. It is the password of `superset_reader`, a separate database user that Superset uses. This user can only read the `marts` schema;
   - `HASH_SALT`: a random string. dbt uses it to hash Steam IDs: from the staging layer on, the models and the dashboard see only hashes. The raw `bronze` tables in your local database keep the original IDs;
   - `YOUTUBE_API_KEY`: optional, see [How to get a YouTube key](#how-to-get-a-youtube-key). Leave it empty to skip YouTube.
3. Start the database and Superset. The first time, Docker downloads and builds the images:
   ```bash
   docker compose up -d
   ```
4. Create a virtual environment with Python 3.12 and install the packages. You do not need to activate it: the commands call its Python directly.

   Windows:
   ```bash
   py -3.12 -m venv .venv
   .venv\Scripts\python -m pip install -r requirements.txt
   ```
   macOS or Linux:
   ```bash
   python3.12 -m venv .venv
   .venv/bin/python -m pip install -r requirements.txt
   ```
5. Run the whole pipeline.

   Windows:
   ```bash
   .venv\Scripts\python run_all.py
   ```
   macOS or Linux:
   ```bash
   .venv/bin/python run_all.py
   ```
6. Open the dashboard. It runs **on your own computer**: open http://localhost:8089 in a browser and log in.
   - Username: `admin`
   - Password: the one you wrote in `.env` on the `SUPERSET_ADMIN_PASSWORD` line.

### What to expect

- **dbt warnings (WARN) are normal; errors are not.** Steam may return a few reviews in a language outside the 7 segments (for example `latam`): a test flags them, and the analysis does not use them. With a YouTube key, a warning also appears if YouTube has deleted some of the hand-labeled comments.
- **Without a YouTube key,** `run_all.py` prints `WARNING: skipping ...` and skips the YouTube and VADER steps, and dbt skips the 4 comment models and their tests. The decision and dashboard tabs 1–4 and 6 work as usual. The two charts on tab 5 show "relation does not exist"; a note on the tab says this is expected.
- **Reference result:** compare your run with [results/decision_table.csv](results/decision_table.csv). Small differences in the numbers are possible: Steam deletes and edits reviews. In the clean-run test, all labels and actions stayed the same.

### Start over

To rerun from an empty database:

1. Delete this project's database and Superset settings:
   ```bash
   docker compose down -v
   ```
2. Delete the `.dlt/pipelines` folder in the project folder. It holds the dlt state: without this step, dlt remembers which reviews it has already loaded and skips them.
3. Repeat steps 3 and 5.

### How to get a YouTube key

The key is free, and each person uses their own. Never commit `.env` to Git (it is already in `.gitignore`).

1. Sign in to [Google Cloud Console](https://console.cloud.google.com/) with a Google account.
2. Create a new project.
3. Open **APIs & Services → Library**, find **YouTube Data API v3** and click **Enable**.
4. Open **APIs & Services → Credentials → Create credentials → API key**.
5. Recommended: edit the key and under **API restrictions** allow only **YouTube Data API v3**.
6. Paste the key into `.env`: `YOUTUBE_API_KEY=your_key`.

One run uses about 100 of the 10,000 free daily quota units (about 9,300 comments, 100 per request).

## Semantic layer (experiment)

The core star schema (reviews, players, games, languages) is also described as a **MetricFlow semantic layer**: [dbt/models/semantic/_semantic.yml](dbt/models/semantic/_semantic.yml). Metrics are defined once in YAML, and `mf query` builds the SQL itself. So an AI assistant can first list the metrics and dimensions and then answer a question without writing SQL, and the numbers always match.

- **Metrics:** `review_count`, `positive_review_count`, `reviewer_count`, `positive_share`.
- **Dimensions:** language, game and its role (base / control / metro), player activity group, time (day to year).
- **The decision itself** (the lift) stays in the `marts`: it needs player-level logic.

After `run_all.py`, run in the repository folder (Windows):
```powershell
$env:DBT_PROJECT_DIR = "dbt"; $env:DBT_PROFILES_DIR = "dbt"
.venv\Scripts\mf list metrics
.venv\Scripts\mf query --metrics positive_share,review_count --group-by language__language_name
```
macOS or Linux: `export DBT_PROJECT_DIR=dbt DBT_PROFILES_DIR=dbt`, then `.venv/bin/mf`.

**Example question:** how did the share of positive S.T.A.L.K.E.R. 2 reviews change after launch?
```powershell
.venv\Scripts\mf query --metrics positive_share,review_count --group-by metric_time__quarter --where "{{ Dimension('game__role') }} = 'base'" --order metric_time__quarter
```
**Answer:** 86% in the launch quarter (Q4 2024, 52,780 reviews), 71% in Q2 2025, and about 80% since Q4 2025. The mix of review languages also changes over time, so this describes the trend but does not explain it.

## Repository

```
├── docker-compose.yml   # PostgreSQL + Superset
├── run_all.py           # runs every step in order and logs the duration
├── ingest/              # dlt pipelines: Steam reviews, prices, YouTube
├── analysis/            # VADER, manual check, CSV export
├── dbt/                 # staging, intermediate, core, marts, semantic layer, tests, snapshot, exposure
├── superset/            # Dockerfile, dashboard export / import
├── docs/                # decision rule (committed before the analysis)
├── results/             # decision_table.csv
└── report/              # report (EN + UA) and screenshots
```

## Limitations

- **Steam only:** the conclusion applies to Steam players.
- **A review stands in for playing:** we count reviews, not players, and assume that S.T.A.L.K.E.R. 2 and Far Cry 5 players review equally often.
- **One control game:** Far Cry 5 came out in 2018, so its 2024–2026 reviewers are mostly late or sale buyers. A second control game would test this.
- **Language ≠ country:** a segment is the review language. Using English as the global test is an assumption.
- **Metro reviews only in the 7 languages:** reviews in russian are not used, on principle. Before 2022, Ukrainian players may have reviewed Metro in russian, so the ukrainian lift (0.34) is likely underestimated (see [report, section 3](report/report.md#3-why)).
- **Snapshot as of Oct 19, 2026:** a rerun may differ slightly.
- **Trailer sentiment is unreliable:** VADER was right on only 48% of 140 hand-labeled comments.

Next steps (robustness checks) are in the [report, section 8](report/report.md#8-next-steps-robustness-checks).

## Steam prices

Tracked as an SCD2 snapshot in dbt as a technical exercise; not used in the decision. Prices as of Oct 26, 2026; hryvnias converted to dollars at the NBU rate.

| Game | US | Ukraine |
| --- | --- | --- |
| S.T.A.L.K.E.R. 2: Heart of Chornobyl | $41.99 (−30%) | ₴979 (−30%) ≈ $21.50 |
| Far Cry 5 | $59.99 | ₴915 ≈ $20.09 |
| Metro Exodus | $29.99 | ₴799 ≈ $17.55 |
| Metro 2033 Redux | $1.99 (−90%) | ₴53 (−90%) ≈ $1.16 |
| Metro: Last Light Redux | $1.99 (−90%) | ₴53 (−90%) ≈ $1.16 |
| Metro 2039 (coming soon) | $69.99 | ₴2,199 ≈ $48.29 |

---

*I developed this project for learning purposes, using public data, to practice and improve my skills. It is not affiliated with the game developers or publishers.*
