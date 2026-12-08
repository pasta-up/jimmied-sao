#!/usr/bin/env bash
# Offline checks: Lua syntax, TOC/XML file references, Paladin unit tests, packaging. Needs lua5.1 (luac5.1), python3, zip.
set -euo pipefail
cd "$(dirname "$0")/.."
status=0

echo "== Lua syntax (luac5.1 -p)"
while IFS= read -r -d '' f; do
    luac5.1 -p "$f" || status=1
done < <(find . -name '*.lua' -not -name '_*' -not -path './.git/*' -not -path './_release/*' -print0) # _template.lua is a non-Lua placeholder, never loaded

echo "== TOC and XML references"
python3 tests/check_files.py || status=1

echo "== Paladin unit tests"
lua5.1 tests/test_paladin.lua || status=1

echo "== Package build"
_script/package.sh test >/dev/null || status=1
unzip -l _release/SpellActivationOverlay-test-forever.zip | grep -q 'SpellActivationOverlay/classes/paladin.lua' || { echo "FAIL: zip lacks paladin.lua"; status=1; }
unzip -p _release/SpellActivationOverlay-test-forever.zip SpellActivationOverlay/SpellActivationOverlay.toc | grep -q '^## Version: test' || { echo "FAIL: packaged TOC version"; status=1; }
while IFS= read -r -d '' f; do
    luac5.1 -p "$f" || { echo "FAIL: packaged (minified) file does not parse: $f"; status=1; }
done < <(find _release/forever -name '*.lua' -print0)

[ "$status" -eq 0 ] && echo "All checks passed" || echo "Some checks FAILED"
exit "$status"
