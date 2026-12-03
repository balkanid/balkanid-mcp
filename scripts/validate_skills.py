#!/usr/bin/env python3
"""
Check every skills/<name>/SKILL.md against the Agent Skills specification
(https://agentskills.io/specification). Needs PyYAML.

Usage: python3 scripts/validate_skills.py [skills-dir]
"""

import re
import sys
from pathlib import Path

import yaml

ALLOWED_FIELDS = {"name", "description", "license", "compatibility", "metadata", "allowed-tools"}
NAME_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
LINK_RE = re.compile(r"\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
MAX_NAME, MAX_DESCRIPTION, MAX_COMPATIBILITY, MAX_LINES = 64, 1024, 500, 500


def check_skill(skill_dir: Path) -> list[str]:
    errors = []
    label = skill_dir.name
    skill_md = skill_dir / "SKILL.md"
    if not skill_md.is_file():
        return [f"{label}: SKILL.md is missing"]

    text = skill_md.read_text(encoding="utf-8")
    match = re.match(r"^---\r?\n(.*?)\r?\n---\r?\n?(.*)$", text, re.DOTALL)
    if not match:
        return [f"{label}: SKILL.md must start with YAML frontmatter between --- lines"]
    try:
        fm = yaml.safe_load(match.group(1))
    except yaml.YAMLError as e:
        return [f"{label}: frontmatter is not valid YAML: {e}"]
    if not isinstance(fm, dict):
        return [f"{label}: frontmatter must be a YAML mapping"]

    unknown = set(fm) - ALLOWED_FIELDS
    if unknown:
        errors.append(f"{label}: fields not in the spec: {sorted(unknown)}")

    name = fm.get("name")
    if not isinstance(name, str) or not name:
        errors.append(f"{label}: name is required")
    else:
        if len(name) > MAX_NAME:
            errors.append(f"{label}: name is over {MAX_NAME} characters")
        if not NAME_RE.match(name):
            errors.append(f"{label}: name may only use a-z, 0-9 and single hyphens, not at the start or end")
        if name != skill_dir.name:
            errors.append(f"{label}: name {name!r} must equal the folder name")

    description = fm.get("description")
    if not isinstance(description, str) or not description.strip():
        errors.append(f"{label}: description is required")
    elif len(description) > MAX_DESCRIPTION:
        errors.append(f"{label}: description is over {MAX_DESCRIPTION} characters")

    if "compatibility" in fm:
        value = fm["compatibility"]
        if not isinstance(value, str) or not 1 <= len(value) <= MAX_COMPATIBILITY:
            errors.append(f"{label}: compatibility must be 1-{MAX_COMPATIBILITY} characters")
    if "license" in fm and not (isinstance(fm["license"], str) and fm["license"]):
        errors.append(f"{label}: license must be a string")
    if "metadata" in fm:
        metadata = fm["metadata"]
        if not isinstance(metadata, dict) or not all(
            isinstance(k, str) and isinstance(v, str) for k, v in metadata.items()
        ):
            errors.append(f"{label}: metadata must map strings to strings")
    if "allowed-tools" in fm and not isinstance(fm["allowed-tools"], str):
        errors.append(f"{label}: allowed-tools must be a space-separated string")

    if not match.group(2).strip():
        errors.append(f"{label}: SKILL.md has no instructions after the frontmatter")
    if len(text.splitlines()) > MAX_LINES:
        errors.append(f"{label}: SKILL.md is over {MAX_LINES} lines")

    root = skill_dir.resolve()
    for md in skill_dir.rglob("*.md"):
        rel = md.relative_to(skill_dir)
        for target in LINK_RE.findall(md.read_text(encoding="utf-8")):
            if re.match(r"^[a-z][a-z0-9+.-]*:", target) or target.startswith("#"):
                continue
            path = (md.parent / target.split("#", 1)[0]).resolve()
            if not path.is_relative_to(root):
                errors.append(f"{label}/{rel}: link {target!r} points outside the skill folder")
            elif not path.exists():
                errors.append(f"{label}/{rel}: link {target!r} does not exist")
    return errors


def main() -> int:
    skills_dir = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "skills")
    if not skills_dir.is_dir():
        print(f"validate_skills: {skills_dir} does not exist", file=sys.stderr)
        return 1

    errors = []
    dirs = sorted(p for p in skills_dir.iterdir() if p.is_dir())
    for d in dirs:
        if d.name.startswith(("_", ".")):
            errors.append(f"{d.name}: folders starting with '_' or '.' are not skills and must not be shipped")
            continue
        errors.extend(check_skill(d))
    if not dirs:
        errors.append("no skills found")

    for e in errors:
        print(f"ERROR {e}", file=sys.stderr)
    if errors:
        return 1
    print(f"validate_skills: {len(dirs)} skill(s) valid: {', '.join(d.name for d in dirs)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
