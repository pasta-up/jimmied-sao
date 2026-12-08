"""Checks that every file the TOC and the XML includes reference exists, and that every XML file parses."""
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

root = pathlib.Path(__file__).resolve().parent.parent
errors = []

toc_files = []
for line in (root / "SpellActivationOverlay.toc").read_text(encoding="utf-8").splitlines():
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

for e in errors:
    print("FAIL:", e)
sys.exit(1 if errors else 0)
