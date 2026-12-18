#!/usr/bin/env bash
# Build an isolated single-threaded WebGL playtest. Ubuntu x86-64, Python 3.
# Set GODOT to reuse a local 4.7.2 editor with its Web templates installed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
root=$PWD
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

download() {
    curl --fail --location --silent --show-error --retry 3 --connect-timeout 30 \
        "https://github.com/godotengine/godot/releases/download/4.7.2-stable/$1" -o "$tmp/$1"
    printf '%s  %s\n' "$2" "$tmp/$1" | sha512sum --check
}

if [[ -z ${GODOT:-} ]]; then
    export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
    templates="$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
    mkdir -p "$templates" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
    editor=Godot_v4.7.2-stable_linux.x86_64
    download "$editor.zip" 9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
    unzip -q "$tmp/$editor.zip" "$editor" -d "$tmp"
    GODOT="$tmp/$editor"
    archive=Godot_v4.7.2-stable_export_templates.tpz
    download "$archive" ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079
    unzip -qj "$tmp/$archive" templates/web_nothreads_release.zip templates/version.txt -d "$templates"
fi
[[ $("$GODOT" --version) == 4.7.2.stable.* ]] || { echo "Expected Godot 4.7.2 stable" >&2; exit 1; }

# Stage the assets before import. No .godot cache, local export credentials
# or editor settings are copied to this project.
python3 tools/web/stage.py "$tmp/game"
out="$tmp/web"
mkdir -p "$out"
run() {
    local log="$tmp/$1.log"
    echo "Web build · $1"
    shift
    if ! "$GODOT" --headless --path "$tmp/game" "$@" >"$log" 2>&1 || grep -Eq 'ERROR:|Parse Error|Failed to load' "$log"; then
        grep -E -A3 'ERROR:|Parse Error|Failed to load' "$log" >&2 || tail -30 "$log" >&2
        exit 1
    fi
    grep -F '[web actors]' "$log" || true
}
run import --import
run bake -s res://tools/bake_web_actors.gd
run notices -s res://tools/web/credits.gd -- "$out/licenses.txt"
run export --export-release Web "$out/index.html"
python3 tools/web/canvas.py "$out/index.html"
python3 tools/web/verify.py "$out"

# Replace only the generated output, after the complete export validates.
mkdir -p "$root/build"
# Keep later editor imports from adding PNG metadata to the ten served files.
touch "$root/build/.gdignore"
if [[ -e "$root/build/web" ]]; then mv "$root/build/web" "$tmp/previous"; fi
mv "$out" "$root/build/web"
echo "Ready in build/web"
