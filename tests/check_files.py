"""Checks that every file the TOC and the XML includes reference exists, and that every XML file parses."""
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

root = pathlib.Path(__file__).resolve().parent.parent
errors = []

toc_files = []
for line in (root / "jimmysao.toc").read_text(encoding="utf-8").splitlines():
    line = line.strip()
    if line and not line.startswith("#"):
        toc_files.append(line.replace("\\", "/"))
for rel in toc_files:
    if not (root / rel).is_file():
        errors.append(f"TOC references missing file: {rel}")

for xml_path in root.rglob("*.xml"):
    if ".git" in xml_path.parts or "_release" in xml_path.parts:
        continue
    try:
        tree = ET.parse(xml_path)
    except ET.ParseError as exc:
        errors.append(f"{xml_path.relative_to(root)}: {exc}")
        continue
    for el in tree.iter():
        tag = re.sub(r"^\{.*\}", "", el.tag)
        if tag in ("Script", "Include") and el.get("file"):
            target = (xml_path.parent / el.get("file").replace("\\", "/"))
            if not target.is_file():
                errors.append(f"{xml_path.relative_to(root)} references missing file: {el.get('file')}")

lua_dirs = ["classes", "components", "options", "variables"]
listed = set(toc_files)
for d in lua_dirs:
    for lua in (root / d).glob("*.lua"):
        rel = lua.relative_to(root).as_posix()
        if rel not in listed and not lua.name.startswith("_"):
            errors.append(f"{rel} is not loaded by the TOC")

# The addon folder is "jimmysao": every Interface/AddOns/<folder>/ path must use it, and full file paths must exist.
addon_path = re.compile(r"Interface[/\\]+AddOns[/\\]+([A-Za-z0-9_]+)((?:[/\\]+[A-Za-z0-9_.]+)*)", re.IGNORECASE)
for path in [root / "jimmysao.toc", *root.rglob("*.lua"), *root.rglob("*.xml")]:
    rel = path.relative_to(root)
    if rel.parts[0] in (".git", "_release", "libs", "_draft", "tests"):
        continue
    for m in addon_path.finditer(path.read_text(encoding="utf-8", errors="replace")):
        if m.group(1).lower() == "spellactivationoverlay":
            errors.append(f"{rel}: path uses addon folder {m.group(1)!r} instead of 'jimmysao': {m.group(0)}")
            continue
        if m.group(1) != "jimmysao":
            continue  # Blizzard or other addons
        sub = re.sub(r"[/\\]+", "/", m.group(2)).strip("/")
        if not sub or sub.endswith("/"):
            continue
        target = root / sub
        if "." not in target.name and not any(target.with_name(target.name + ext).is_file() for ext in (".blp", ".tga")):
            if not target.is_dir():
                errors.append(f"{rel}: {m.group(0)} has no matching .blp/.tga")
        elif "." in target.name and not target.is_file():
            errors.append(f"{rel}: {m.group(0)} does not exist")

for e in errors:
    print("FAIL:", e)
sys.exit(1 if errors else 0)
