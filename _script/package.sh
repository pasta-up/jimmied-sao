#!/usr/bin/env bash
# Builds the Forever release zip of jimmied-sao: _release/SpellActivationOverlay-<version>-forever.zip
# Usage: _script/package.sh [version]   (default: "dev"). Details: DETAILS.md
set -euo pipefail
CWD=$(cd -P "$(dirname "$0")" && pwd)
ROOT=$(cd "$CWD/.." && pwd)
VERSION=${1:-dev}
FOREVER_BUILD_VERSION=16001

bye() {
    echo "$1" >&2
    exit 1
}

# Remove stuff dedicated to developers to optimize archive size and speed up the addon
prunedev() {
    echo -n "Removing developer-specific code..."

    # Remove dev variables
    FILES_TO_REMOVE=(variables/_template.lua)
    for filetoremove in "${FILES_TO_REMOVE[@]}"
    do
        rm -f SpellActivationOverlay/"$filetoremove" || bye "Cannot remove file $filetoremove"
    done

    # Remove developer-specific calls in code
    echo -ne " \033[s" # Save cursor position
    PATHS_WITH_DEV_CODE=( $(find SpellActivationOverlay/ -type f -name '*.lua' -exec grep -HEm1 '(SAO:Trace|DEV_ONLY|assertsafe)' \{} \; | cut -d: -f1) )
    NB_PATHS_WITH_DEV_CODE=${#PATHS_WITH_DEV_CODE[@]}
    NB_FILES_PROCESSED=0
    echo -n "[1/2] 0/${NB_PATHS_WITH_DEV_CODE}"
    for filename in "${PATHS_WITH_DEV_CODE[@]}"
    do
        # Remove SAO:Trace calls
        if grep -q 'SAO:Trace' "$filename"
        then
            sed -i '/SAO:Trace/d' "$filename" || bye "Cannot remove trace code from $filename"
        fi

        # Remove DEV_ONLY blocks
        if grep -q 'BEGIN_DEV_ONLY' "$filename"
        then
            sed -i '/BEGIN_DEV_ONLY/,/END_DEV_ONLY/d' "$filename" || bye "Cannot remove developer-specific code block from $filename"
        fi
        if grep -q 'DEV_ONLY' "$filename"
        then
            sed -i '/DEV_ONLY/d' "$filename" || bye "Cannot remove developer-specific code from $filename"
        fi

        # Remove assertsafe calls
        if grep -q 'assertsafe' "$filename"
        then
            sed -i '/assertsafe/d' "$filename" || bye "Cannot remove assertsafe code from $filename"
        fi

        echo -ne "\033[u[1/2] $((++NB_FILES_PROCESSED))/${NB_PATHS_WITH_DEV_CODE}"
    done

    # Pseudo-minify by removing things like comments and blank lines
    # Must be done after removing DEV_ONLY blocks to avoid removing comments that would contain DEV_ONLY markers
    PATHS_TO_MINIFY=( $(find SpellActivationOverlay/ -type f -name '*.lua') )
    NB_PATHS_TO_MINIFY=${#PATHS_TO_MINIFY[@]}
    NB_FILES_PROCESSED=0
    echo -ne "\033[u"; printf "%$((8 + 2 * ${#NB_PATHS_WITH_DEV_CODE}))s" ""; echo -ne "\033[u" # Erase former progress line
    echo -n "0/${NB_PATHS_TO_MINIFY}"
    for filename in "${PATHS_TO_MINIFY[@]}"
    do
        # Preserve top long-comment block for embedded libs (typically license headers)
        preserved_header=""
        if [[ "$filename" == SpellActivationOverlay/libs/* ]]
        then
            preserved_header=$(sed -n '1{/^[[:space:]]*--\[\[/!q};1,/^[[:space:]]*\]\]/p' "$filename")
        fi

        # Remove comment-only blocks --[=[ ... ]=]
        sed -i '/^[[:space:]]*--\[=\[/,/[[:space:]]*\]=\]/d' "$filename" || bye "Cannot remove comment blocks from $filename"

        # Remove comment-only blocks --[[ ... ]]
        sed -i '/^[[:space:]]*--\[\[/,/[[:space:]]*\]\]/d' "$filename" || bye "Cannot remove comment blocks from $filename"

        # Remove comment-only lines and blank lines
        COMMENT_ONLY_LINE='^[[:space:]]*--.*$'
        BLANK_LINE='^[[:space:]]*$'
        sed -i "/$COMMENT_ONLY_LINE/d;/$BLANK_LINE/d" "$filename" || bye "Cannot remove comments and blank lines from $filename"

        # Remove end-of-line comments, except in strings; assumes no multi-line strings and no -- in single-quote strings
        # Also remove leading spaces, trailing spaces, and trailing semicolons
        # At last, replace multiple spaces with single space
        EOL_COMMENT='[[:space:]]*--[^"]*$'
        LEADING_SPACES='^[[:space:]]*'
        TRAILING_SPACES='[[:space:]]*$'
        TRAILING_SEMICOLON=';[[:space:]]*$'
        MULTIPLE_SPACES='[[:space:]]\{2,\}'
        sed -i "s/$EOL_COMMENT//;s/$LEADING_SPACES//;s/$TRAILING_SPACES//;s/$TRAILING_SEMICOLON//;s/$MULTIPLE_SPACES/ /g" "$filename" || bye "Cannot remove syntactic sugar from $filename"

        # Lua-specific optimizations
        # Replace 'local varname = nil'
        LOCAL_NIL_ASSIGNMENT='s/\(local[[:space:]]*\w*\)[[:space:]]*=[[:space:]]*nil\b/\1/g'
        # Replace ' ~= ' with '~=' and ' = ' with '='
        INEQUALITY_SIGN='s/[[:space:]]*~=[[:space:]]*/~=/g'
        EQUALITY_SIGN='s/[[:space:]]*=[[:space:]]*/=/g'
        # Replace ', ' with ',' except when the last whitespace is immediately followed by double quote
        COMMA_SPACE='s/,[[:space:]][[:space:]]*\([^"]\)/,\1/g'
        # Replace ') then' with ')then' and ') do' with ')do'
        BRACES_THEN='s/)[[:space:]][[:space:]]*then/)then/g;s/)[[:space:]][[:space:]]*do/)do/g'
        # Replace '( ' with '(' and ' )' with ')' and '{ ' with '{' and ' }' with '}'
        BRACES_SPACE='s/([[:space:]][[:space:]]*/(/g;s/[[:space:]][[:space:]]*)/)/g;s/{[[:space:]][[:space:]]*/{/g;s/[[:space:]][[:space:]]*}/}/g'
        sed -i "$LOCAL_NIL_ASSIGNMENT;$INEQUALITY_SIGN;$EQUALITY_SIGN;$COMMA_SPACE;$BRACES_THEN;$BRACES_SPACE" "$filename" || bye "Cannot optimize Lua syntax in $filename"

        # Re-inject preserved header after minification
        if [ -n "$preserved_header" ]
        then
            preserved_header_escaped=$(printf '%s' "$preserved_header" | sed ':a;N;$!ba;s/[\\&|]/\\&/g;s/\n/\\n/g')
            sed -i "1s|^|${preserved_header_escaped}\\n|" "$filename" || bye "Cannot preserve header for $filename"
        fi

        echo -ne "\033[u[2/2] $((++NB_FILES_PROCESSED))/${NB_PATHS_TO_MINIFY}"
    done

    echo
}

# Remove copyright of given expansions because the addon does not embed texture for these expansions
# Expansion anmes are case sensitive, and must match one of the copyrights includes in TOC file
# $1+ = expansions
prunecopyright() {
    for expansion in "$@"
    do
        grep -q "World of Warcraft.*${expansion}" SpellActivationOverlay/SpellActivationOverlay.toc || bye "Cannot find copyright of expansion ${expansion} in TOC file"
        sed -i "/World of Warcraft.*${expansion}/,+2d" SpellActivationOverlay/SpellActivationOverlay.toc || bye "Cannot remove copyright of expansion ${expansion} from TOC file"
    done
}

# Find texture names which file data ID is lesser or equal to a specific threshold
# Such textures are supposed to be already embedded in the game files
# $1 = threshold up until textures are supposed to be embedded, and can be pruned
# $2+ = IDs to avoid even if they are below the threshold
texbelow() {
    local threshold=$1
    shift
    awk '/^local mapping/{flag=1;next;next} /^}/{flag=0} flag' SpellActivationOverlay/textures/texname.lua |
        tr " \t" "_" | tr -d "'" |
        awk -F'"' "1${*/#/ \&\& \$2!=}" |
        awk -F'"' "{ if (\$2 <= $threshold) print \$4 }" |
        while read name
        do
            if [ -e "SpellActivationOverlay/textures/${name,,}.blp" ]; then printf '%s\n' "${name,,}"; fi
        done
}

# Remove unused textures to reduce archive size.
# The list passed as parameter is based on the contents of the array
# SpellActivationOverlayDB.dev.unmarked after calling the global
# function SAO_DB_ComputeUnmarkedTextures() on each and every class
# on characters logged in with the game client of the target flavor.
# Because these textures are not 'marked', we don't need them.
# $@ = array of textures
prunetex() {
    echo -n "Cleaning up textures..."
    for texname in "$@"
    do
        rm -f SpellActivationOverlay/textures/"$texname".* || bye "Cannot cleanup textures from installation"
    done
    echo
}

cd "$ROOT"
rm -rf _release/forever
mkdir -p _release/forever/SpellActivationOverlay
cp -R changelog.md LICENSE SpellActivationOverlay.* classes components libs options sounds textures variables _release/forever/SpellActivationOverlay/
cd _release/forever

prunedev

TOC=SpellActivationOverlay/SpellActivationOverlay.toc
sed -i 's/\r$//' "$TOC"
sed -i "s/^## Interface:.*/## Interface: $FOREVER_BUILD_VERSION/" "$TOC"
sed -i "s/^## Version:.*/## Version: $VERSION/" "$TOC"
sed -i "s/^\(## Title:.*|cff66bbff\)dev|r/\1$VERSION|r/" "$TOC"
sed -i "s/^## X-SAO-Build:.*/## X-SAO-Build: forever/" "$TOC"
grep -q "^## Version: $VERSION\$" "$TOC" || bye "Cannot set version in TOC"
grep -q "|cff66bbff$VERSION|r" "$TOC" || bye "Cannot set version in TOC title"

# Same pruning as upstream's Forever build
prunecopyright Pandaria Draenor
sed -i '/variables.holypower/d' "$TOC"
rm -f SpellActivationOverlay/variables/holypower.lua
TEXTURES_NOT_FOR_FOREVER=(
fury_of_stormrage_yellow
maelstrom_weapon_6
maelstrom_weapon_7
maelstrom_weapon_8
maelstrom_weapon_9
maelstrom_weapon_10
$(texbelow 2888300 450914)
)
for texname in "${TEXTURES_NOT_FOR_FOREVER[@]}"; do
    rm -f SpellActivationOverlay/textures/"$texname".*
done

ZIP="SpellActivationOverlay-$VERSION-forever.zip"
rm -f "../$ZIP"
zip -9 -r -q "../$ZIP" SpellActivationOverlay
echo "Built _release/$ZIP"
