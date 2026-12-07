#!/usr/bin/env python3
"""Find the playground projects to build and write GitHub Actions matrices.

Every top-level directory is a project (see AGENTS.md):

* Flutter projects (a pubspec.yaml that depends on the Flutter SDK) are
  analyzed, tested, and built for each platform they support. A project
  supports the platforms whose folders (android/, ios/, web/, macos/,
  windows/, linux/) are committed; a project with none gets android. The
  workflow runs `flutter create` for the platform before building, which only
  adds missing files, so partial or absent platform folders still build.
* Any other project is built with its build script, if it has one:
  build.sh, scripts/build.sh, a Makefile with a `build` target, or a
  package.json with a "build" script. Projects without one are skipped.

Usage: discover_projects.py [--changed FILE] [--only PROJECT]
  --changed FILE  newline-separated changed paths; only projects with changes
                  are built (a change outside any project builds everything).
  --only PROJECT  build just this project.

Writes `flutter`, `flutter_builds` and `scripts` (JSON) to $GITHUB_OUTPUT, or
prints them when that variable isn't set.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

# platform -> (runner, `flutter build` target, artifact path in the project)
PLATFORMS = {
    "android": ("ubuntu-latest", "apk --release", "build/app/outputs/flutter-apk/*.apk"),
    "web": ("ubuntu-latest", "web --release", "build/web"),
    "linux": ("ubuntu-latest", "linux --release", "build/linux/x64/release/bundle"),
    "ios": ("macos-latest", "ios --release --no-codesign", "build/ios/iphoneos/Runner.app"),
    "macos": ("macos-latest", "macos --release", "build/macos/Build/Products/Release/*.app"),
    "windows": ("windows-latest", "windows --release", "build/windows/x64/runner/Release"),
}
FALLBACK_PLATFORMS = ["android"]


def projects(root: Path) -> list[Path]:
    return sorted(
        p for p in root.iterdir()
        if p.is_dir() and not p.name.startswith(".")
    )


def flutter_package_name(project: Path) -> str | None:
    """The pubspec `name` if this is a Flutter app, else None."""
    pubspec = project / "pubspec.yaml"
    if not pubspec.is_file():
        return None
    text = pubspec.read_text(encoding="utf-8")
    if not re.search(r"^\s+sdk:\s*flutter\s*$", text, re.MULTILINE):
        return None
    name = re.search(r"^name:\s*([A-Za-z0-9_]+)", text, re.MULTILINE)
    return name.group(1) if name else project.name.replace("-", "_")


def build_command(project: Path) -> str | None:
    """Shell command that runs the project's build script, if any."""
    if (project / "build.sh").is_file():
        return "bash ./build.sh"
    if (project / "scripts" / "build.sh").is_file():
        return "bash ./scripts/build.sh"
    makefile = project / "Makefile"
    if makefile.is_file() and re.search(
        r"^build\s*:", makefile.read_text(encoding="utf-8"), re.MULTILINE
    ):
        return "make build"
    package_json = project / "package.json"
    if package_json.is_file():
        try:
            scripts = json.loads(package_json.read_text(encoding="utf-8")).get("scripts", {})
        except json.JSONDecodeError:
            scripts = {}
        if "build" in scripts:
            return "npm ci && npm run build" if (project / "package-lock.json").is_file() \
                else "npm install && npm run build"
    return None


def selected(all_projects: list[Path], changed: list[str] | None, only: str | None) -> list[Path]:
    if only:
        match = [p for p in all_projects if p.name == only]
        if not match:
            sys.exit(f"No project named {only!r}")
        return match
    if changed is None:
        return all_projects
    names = {p.name for p in all_projects}
    touched = set()
    for path in filter(None, (c.strip() for c in changed)):
        top = path.split("/", 1)[0]
        if top in names and "/" in path:
            touched.add(top)
        else:
            # Root files or this workflow changed: build everything.
            return all_projects
    return [p for p in all_projects if p.name in touched]


def discover(root: Path, changed: list[str] | None = None, only: str | None = None) -> dict:
    flutter, flutter_builds, scripts = [], [], []
    for project in selected(projects(root), changed, only):
        package = flutter_package_name(project)
        if package:
            present = [p for p in PLATFORMS if (project / p).is_dir()]
            platforms = present or FALLBACK_PLATFORMS
            flutter.append({"project": project.name})
            for platform in platforms:
                runner, target, artifact = PLATFORMS[platform]
                flutter_builds.append({
                    "project": project.name,
                    "package": package,
                    "platform": platform,
                    "runner": runner,
                    "target": target,
                    "artifact": artifact,
                })
            continue
        command = build_command(project)
        if command:
            scripts.append({"project": project.name, "command": command})
    return {"flutter": flutter, "flutter_builds": flutter_builds, "scripts": scripts}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--changed")
    parser.add_argument("--only")
    args = parser.parse_args()
    changed = Path(args.changed).read_text().splitlines() if args.changed else None
    result = discover(ROOT, changed, args.only or None)

    lines = [f"{key}={json.dumps(value)}" for key, value in result.items()]
    lines += [f"has_{key}={'true' if value else 'false'}" for key, value in result.items()]
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
