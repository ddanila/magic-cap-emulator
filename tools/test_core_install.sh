#!/usr/bin/env bash
# Exercise a real package transfer through the app core, using disposable state.
# Use WebBrowser40.mc2 to cover packages larger than the 64 KiB serial queue.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MAME_DIR="${MAME_DIR:-$ROOT/../mame}"
: "${CORE_LIBRARY:?Set CORE_LIBRARY to the built libDataRoverCoreMac.a}"
: "${ROM_PATH:?Set ROM_PATH to your Magic Cap ROM image}"
: "${PACKAGE_PATH:?Set PACKAGE_PATH to the package to transfer}"
SCRATCH="$(mktemp -d /tmp/datarover-install.XXXXXX)"
DEPS="$ROOT/build/apple-network-deps/macosx/lib"
clang++ -std=c++20 -I "$MAME_DIR/src/libdatarover" \
  "$MAME_DIR/src/libdatarover/tests/install.cpp" "$CORE_LIBRARY" \
  "$DEPS/libslirp.a" "$DEPS/libglib-2.0.a" "$DEPS/libintl.a" "$DEPS/libpcre2-8.a" \
  -framework Foundation -framework CoreMIDI -framework AudioToolbox \
  -framework CoreAudio -framework Carbon -framework Security \
  -framework SystemConfiguration -liconv -lresolv -o "$SCRATCH/install"
printf 'Regression artifacts: %s\n' "$SCRATCH"
python3 - "$SCRATCH/install" "$ROM_PATH" "$SCRATCH/state" "$PACKAGE_PATH" <<'PY'
import subprocess
import sys
try:
    result = subprocess.run(sys.argv[1:], timeout=600)
except subprocess.TimeoutExpired:
    sys.exit("FAIL package install exceeded 600 seconds")
sys.exit(result.returncode)
PY
