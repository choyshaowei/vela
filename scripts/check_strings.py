#!/usr/bin/env python3
"""Check that every string Vela shows is in Shared/Localizable.xcstrings.

    scripts/check_strings.py                              build in a temporary folder, then check
    scripts/check_strings.py --fix                        also add the missing keys, in English only
    scripts/check_strings.py --derived-data DIR           build in DIR and keep it, so the next run is faster
    scripts/check_strings.py --derived-data DIR --no-build    use the build that is already in DIR

The keys come from the .stringsdata files that the Swift compiler writes when SWIFT_EMIT_LOC_STRINGS is on.
They cover the app, the widgets and VelaKit, and contain the exact key of an interpolated string, such as
"%@ of %@". Text passed around as a plain String is not localized, so neither the compiler nor this script
reports it.

The exit code is 1 when keys are missing. Unused keys are only reported, because deleting one also deletes its
translations. A key with "extractionState" : "manual" is never reported as unused.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "Shared" / "Localizable.xcstrings"


def build(derived_data: Path) -> None:
    """Skips signing, because the product is never run."""
    command = [
        "xcodebuild", "-project", str(ROOT / "Vela.xcodeproj"), "-scheme", "Vela", "-configuration", "Debug",
        "-derivedDataPath", str(derived_data), "CODE_SIGNING_ALLOWED=NO", "build",
    ]
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if result.returncode != 0:
        sys.exit("\n".join(result.stdout.splitlines()[-40:]) + "\nThe build failed, so the strings were not checked.")


def find_used_keys(derived_data: Path) -> tuple[dict[str, str], list[Path]]:
    """Returns where each key is first used, and the files that name them. Skips sources that no longer exist."""
    used: dict[str, str] = {}
    files = []
    for path in sorted(derived_data.glob("Build/Intermediates.noindex/**/*.stringsdata")):
        data = json.loads(path.read_text(encoding="utf-8"))
        entries = data.get("tables", {}).get(CATALOG.stem, [])
        source = Path(data.get("source", "")).resolve()
        if not entries or not source.is_file() or ROOT not in source.parents:
            continue
        files.append(path)
        for entry in entries:
            used.setdefault(entry["key"], f"{source.relative_to(ROOT)}:{entry['location']['startingLine']}")
    return used, files


def add_missing_keys(files: list[Path]) -> None:
    """Uses Apple's tool, so the catalog keeps the order and layout that Xcode writes."""
    command = ["xcrun", "xcstringstool", "sync", str(CATALOG), "--skip-marking-strings-stale", "--stringsdata"]
    subprocess.run(command + [str(path) for path in files], check=True)


def check(derived_data: Path, fix: bool) -> int:
    used, files = find_used_keys(derived_data)
    if not used:
        sys.exit(f"No extracted strings in {derived_data}. Build the Vela scheme there first.")

    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
    missing = sorted(used.keys() - catalog.keys())
    unused = sorted(
        key for key in catalog.keys() - used.keys() if catalog[key].get("extractionState") != "manual"
    )

    for key in unused:
        print(f"unused: {json.dumps(key, ensure_ascii=False)}")
    for key in missing:
        print(f"{'added' if fix else 'missing'}: {json.dumps(key, ensure_ascii=False)} ({used[key]})")
    print(f"{len(used)} strings in use, {len(missing)} {'added' if fix else 'missing'}, {len(unused)} unused.")

    if missing and fix:
        add_missing_keys(files)
        return 0
    return 1 if missing else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--fix", action="store_true", help="add the missing keys to the catalog")
    parser.add_argument("--derived-data", type=Path, metavar="DIR", help="build in this folder and keep it")
    parser.add_argument("--no-build", action="store_true", help="use the existing build in --derived-data")
    arguments = parser.parse_args()
    if arguments.no_build and arguments.derived_data is None:
        parser.error("--no-build needs --derived-data")

    if arguments.derived_data is not None:
        if not arguments.no_build:
            build(arguments.derived_data)
        return check(arguments.derived_data, arguments.fix)

    with tempfile.TemporaryDirectory(prefix="vela-strings-") as folder:
        build(Path(folder))
        return check(Path(folder), arguments.fix)


if __name__ == "__main__":
    sys.exit(main())
