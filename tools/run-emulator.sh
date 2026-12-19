#!/usr/bin/env bash
set -euo pipefail

KO_VER="${KO_VER:-v2026.07.1}"
KO_DIR="$HOME/koreader-emu"
export KO_HOME="$HOME/koreader-emu-home"
PLUGIN_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../whereami.koplugin" && pwd)"

if [ ! -x "$KO_DIR/lib/koreader/luajit" ]; then
    echo ">> Scarico KOReader $KO_VER (una tantum)..."
    mkdir -p "$KO_DIR"
    curl -fL -o /tmp/koreader-linux.tar.xz \
        "https://github.com/koreader/koreader/releases/download/$KO_VER/koreader-linux-x86_64-$KO_VER.tar.xz"
    tar -xf /tmp/koreader-linux.tar.xz -C "$KO_DIR"
fi

mkdir -p "$KO_HOME/plugins"
ln -sfn "$PLUGIN_SRC" "$KO_HOME/plugins/whereami.koplugin"

export EMULATE_READER_W="${EMULATE_READER_W:-758}"
export EMULATE_READER_H="${EMULATE_READER_H:-1024}"
export EMULATE_READER_DPI="${EMULATE_READER_DPI:-212}"

LAST_BOOK_FILE="$HOME/.whereami-last-book"
BOOK="${1:-}"
if [ -n "$BOOK" ]; then
    BOOK="$(realpath "$BOOK")"
    echo "$BOOK" > "$LAST_BOOK_FILE"
elif [ -f "$LAST_BOOK_FILE" ] && [ -f "$(cat "$LAST_BOOK_FILE")" ]; then
    BOOK="$(cat "$LAST_BOOK_FILE")"
    echo ">> Riapro l'ultimo libro: $BOOK"
fi

cd "$KO_DIR/lib/koreader"
if [ -n "$BOOK" ]; then
    exec ./luajit reader.lua "$BOOK"
fi
exec ./luajit reader.lua
