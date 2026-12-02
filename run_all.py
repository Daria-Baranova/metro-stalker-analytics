"""Запуск усього пайплайна по черзі з логом тривалості."""
import os
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parent
LOG_FILE = ROOT / "logs" / "run_all.log"

DBT = str(Path(sys.executable).with_name("dbt"))
DBT_DIR = ROOT / "dbt"

load_dotenv(ROOT / ".env")
HAS_YOUTUBE_KEY = bool(os.getenv("YOUTUBE_API_KEY", "").strip())
YOUTUBE_STEPS = {"YouTube comments", "VADER: comment sentiment"}
YOUTUBE_EXCLUDE = [] if HAS_YOUTUBE_KEY else [
    "--exclude", "source:bronze.youtube_comments+", "source:bronze.comment_sentiment+",
]

STEPS = [
    ("Steam reviews", [sys.executable, "-m", "ingest.steam_reviews"], ROOT),
    ("Steam prices and NBU rate", [sys.executable, "-m", "ingest.steam_appdetails"], ROOT),
    ("YouTube comments", [sys.executable, "-m", "ingest.youtube_comments"], ROOT),
    ("VADER: comment sentiment", [sys.executable, "-m", "analysis.vader"], ROOT),
    ("Database: read-only user for Superset", [sys.executable, "superset/dashboard.py", "reader"], ROOT),
    ("dbt: source freshness", [DBT, "source", "freshness", "--target", "prod", *YOUTUBE_EXCLUDE], DBT_DIR),
    ("dbt: build prod", [DBT, "build", "--target", "prod", *YOUTUBE_EXCLUDE], DBT_DIR),
    ("Export decision_table.csv", [sys.executable, "-m", "analysis.export_decision_table"], ROOT),
    ("Superset: import dashboard", [sys.executable, "superset/dashboard.py", "import"], ROOT),
]


def log(message):
    line = f"{datetime.now(timezone.utc):%Y-%m-%d %H:%M:%S} UTC | {message}"
    print(line)
    LOG_FILE.parent.mkdir(exist_ok=True)
    with open(LOG_FILE, "a", encoding="utf-8") as file:
        file.write(line + "\n")


def main():
    total_start = time.perf_counter()
    for name, command, cwd in STEPS:
        if name in YOUTUBE_STEPS and not HAS_YOUTUBE_KEY:
            log(f"WARNING: skipping '{name}': YOUTUBE_API_KEY is not set. Dashboard tab 5 will show an error, this is expected.")
            continue
        log(f"Start: {name}")
        start = time.perf_counter()
        result = subprocess.run(command, cwd=cwd)
        minutes = (time.perf_counter() - start) / 60
        if result.returncode != 0:
            log(f"ERROR: {name} failed after {minutes:.1f} min, stopping")
            sys.exit(result.returncode)
        log(f"Done: {name} ({minutes:.1f} min)")
    log(f"All done in {(time.perf_counter() - total_start) / 60:.1f} min")


if __name__ == "__main__":
    main()