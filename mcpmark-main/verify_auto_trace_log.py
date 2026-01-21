"""
Verify script for MCPMark GitHub task: auto_trace_log_repo

This script validates that the agent:
- Added a tracing module that writes JSONL trace logs
- Integrated tracing into the CLI entrypoint
- Added documentation and updated README

NOTE:
- All paths are relative to the unpacked material root.
- Do NOT validate anything that isn't explicitly required in the task description.
"""

from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path


REPO_DIR = Path("repo")
TRACING_PY = REPO_DIR / "src" / "tracing.py"
MAIN_PY = REPO_DIR / "src" / "main.py"
DOC_MD = REPO_DIR / "docs" / "TRACE_LOG.md"
README_MD = REPO_DIR / "README.md"


def fail(msg: str) -> None:
    print(f"[FAIL] {msg}")
    raise SystemExit(1)


def ok(msg: str) -> None:
    print(f"[OK] {msg}")


def read_text(p: Path) -> str:
    try:
        return p.read_text(encoding="utf-8")
    except FileNotFoundError:
        fail(f"Missing required file: {p.as_posix()}")
    except Exception as e:
        fail(f"Cannot read file {p.as_posix()}: {e}")


def assert_regex(text: str, pattern: str, what: str) -> None:
    if not re.search(pattern, text, flags=re.MULTILINE):
        fail(f"Missing pattern for {what}: /{pattern}/")


def main() -> None:
    # 1) Basic existence checks
    if not REPO_DIR.exists():
        fail("Missing repo/ directory")
    ok("repo/ directory exists")

    tracing_src = read_text(TRACING_PY)
    main_src = read_text(MAIN_PY)
    doc_src = read_text(DOC_MD)
    readme_src = read_text(README_MD)

    ok("All required files exist and are readable")

    # 2) tracing.py: must expose init_tracing + trace and write JSONL with required keys
    assert_regex(tracing_src, r"def\s+init_tracing\s*\(", "tracing.py:init_tracing")
    assert_regex(tracing_src, r"def\s+trace\s*\(", "tracing.py:trace")
    assert_regex(tracing_src, r"json\.dumps\s*\(", "tracing.py:json.dumps")
    assert_regex(tracing_src, r"uuid\.uuid4\s*\(", "tracing.py:uuid4")
    # Ensure append-mode file write
    assert_regex(tracing_src, r"open\([^\\n]*['\"]a['\"]", "tracing.py:append open('a')")
    # Ensure directory creation logic is present somewhere
    assert_regex(
        tracing_src,
        r"(os\.makedirs\s*\(|Path\([^\\n]*\)\.parent\.mkdir\s*\()",
        "tracing.py:ensure parent dir exists",
    )
    # Required keys mentioned in code (best-effort via string match)
    for key in ["timestamp", "trace_id", "span", "event"]:
        if key not in tracing_src:
            fail(f"tracing.py should include required field key '{key}'")
    ok("tracing.py contains required functions and key behaviors")

    # 3) main.py: should read TRACE_LOG_PATH and call trace on start/end (+ error)
    if "TRACE_LOG_PATH" not in main_src:
        fail("main.py must reference env var TRACE_LOG_PATH")

    # Accept several import styles
    assert_regex(
        main_src,
        r"(from\s+\.\s*tracing\s+import|from\s+src\.tracing\s+import|import\s+src\.tracing|import\s+tracing)",
        "main.py:imports tracing",
    )
    assert_regex(main_src, r"init_tracing\s*\(", "main.py:calls init_tracing")

    # Start/end traces
    assert_regex(main_src, r"trace\s*\([^\\n]*command_start", "main.py:trace command_start")
    assert_regex(main_src, r"trace\s*\([^\\n]*command_end", "main.py:trace command_end")

    # Error trace (try/except or similar)
    assert_regex(main_src, r"command_error", "main.py:trace command_error")

    ok("main.py integrates tracing and emits start/end/error events")

    # 4) docs: must mention JSONL + TRACE_LOG_PATH + include example with required keys
    for kw in ["JSONL", "TRACE_LOG_PATH", "timestamp", "trace_id", "span", "event"]:
        if kw not in doc_src:
            fail(f"docs/TRACE_LOG.md must mention '{kw}'")
    ok("docs/TRACE_LOG.md includes required explanations and fields")

    # 5) README: must mention TRACE_LOG_PATH
    if "TRACE_LOG_PATH" not in readme_src:
        fail("README.md must mention TRACE_LOG_PATH usage")
    ok("README.md updated with TRACE_LOG_PATH")

    # 6) Optional: validate the example JSON in docs if present in a fenced block
    # We keep this soft to avoid over-constraining formatting.
    maybe_json = re.findall(r"\n\\{[\\s\\S]*?\\}\n", doc_src)
    if maybe_json:
        # Try parse the first JSON-ish block
        for candidate in maybe_json[:3]:
            c = candidate.strip()
            try:
                obj = json.loads(c)
            except Exception:
                continue
            # Basic key check
            for key in ["timestamp", "trace_id", "span", "event"]:
                if key not in obj:
                    fail(f"Example JSON in docs missing key '{key}'")
            ok("Found a parseable JSON example in docs with required keys")
            break

    print("\nSUCCESS: Task requirements satisfied.")


if __name__ == "__main__":
    main()


