#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KO_DIR="${KO_DIR:-$HOME/koreader-emu}"
export KO_HOME="$(mktemp -d)"
trap 'rm -rf "$KO_HOME"' EXIT

mkdir -p "$KO_HOME/plugins" "$KO_HOME/patches"
ln -s "$HERE/../whereami.koplugin" "$KO_HOME/plugins/whereami.koplugin"
cp "$HERE/smoke/2-probe.lua" "$KO_HOME/patches/2-probe.lua"
python3 "$HERE/smoke/make_epub.py" "$KO_HOME/test.epub"

export SDL_VIDEODRIVER=dummy EMULATE_READER_W=600 EMULATE_READER_H=800
cd "$KO_DIR/lib/koreader"
LOG="$KO_HOME/run.log"
timeout 60 ./luajit reader.lua "$KO_HOME/test.epub" > "$LOG" 2>&1 || true
grep -E "PROBE|PluginLoader|stack traceback" "$LOG" || true

if grep -q "PROBE OK" "$LOG"; then
    echo "SMOKE TEST: OK"
else
    cp "$LOG" /tmp/whereami-smoke.log
    echo "SMOKE TEST: FALLITO - log: /tmp/whereami-smoke.log"
    exit 1
fi
