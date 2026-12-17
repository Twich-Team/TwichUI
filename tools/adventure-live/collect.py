#!/usr/bin/env python3
"""Compatibility entry point for Adventure Center native capture collection."""
from pathlib import Path
import runpy
import sys

if __name__ == "__main__":
    mode = sys.argv[1:2]
    if mode == ["mark"] and "--expected" not in sys.argv:
        sys.argv += ["--expected", "48"]
    elif mode == ["collect"] and "--suite" not in sys.argv:
        sys.argv += ["--suite", "adventure"]
    runpy.run_path(str(Path(__file__).resolve().parents[1] / "live_review.py"), run_name="__main__")
