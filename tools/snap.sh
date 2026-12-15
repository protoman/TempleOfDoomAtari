#!/bin/bash
# Picture from real Stella, no input needed: tools/snap.sh out.png [frames] ["ram $addr $val" ...]
# STELLA_OPTS="-rightport joystick" runs without a SaveKey. Stella plugs one in by itself otherwise.
# Always passes the ROM, a bare `stella` opens the launcher window.
set -e
cd "$(dirname "$0")/.."
out=$1; frames=${2:-8}; shift 2 || true
base=$PWD/.stella_base; rm -rf "$base"; mkdir -p "$base/snaps"
{ echo "frame 3"; for p in "$@"; do echo "$p"; done; echo "frame $frames"; echo saveSnap; } > "$base/autoexec.script"
setsid nohup env DISPLAY=:0 stella -video software -basedir "$base" -snapsavedir "$base/snaps" -debug $STELLA_OPTS -bs F4 "$PWD/bin/temple.bin" >/dev/null 2>&1 < /dev/null &
pid=$!
sleep 6
kill $pid
cp "$base"/snaps/*.png "$out"
