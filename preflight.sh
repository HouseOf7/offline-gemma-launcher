#!/usr/bin/env bash
# AxiaLab Offline Gemma Launcher, v0.5 (macOS and Linux)
# Checks this computer, picks a model on the drive that fits safely (the graphics card
# comes first) and passes its checksum, and starts a llama.cpp server only this computer can reach.
# When the model is ready to chat, it opens the chat page in your browser.
# Licensed under the Apache License 2.0. See LICENSE.
set -euo pipefail

# Oldest llama.cpp release whose "--cors-origins localhost" setting refuses requests
# from other websites, instead of only hiding the answers. See README, "Privacy and safety".
MIN_BUILD=12339

HERE="$(cd "$(dirname "$0")" && pwd)"
MODELS="$HERE/models"
PORT=8080
CTX=4096
DRY=0
SKIP_VERIFY=0
FORCE_VERIFY=0
THINK=0
OPEN_BROWSER=1

usage() {
  cat <<EOT
Usage: ./preflight.sh [--dry-run] [--ctx N] [--port N] [--verify] [--think] [--no-browser] [--skip-verify]
  --dry-run      check this computer and pick a model, but do not start it
  --ctx N        context size in tokens (default 4096, max 16384)
  --port N       local port (default 8080); the server only listens on 127.0.0.1
  --verify       check the model's checksum in full even if it passed before
  --think        let the model "think" before it answers (off by default)
  --no-browser   do not open a browser when the model is ready, only show the address
  --skip-verify  skip the SHA-256 check (not recommended)
EOT
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --ctx) CTX="${2:-}"; [ $# -gt 1 ] && shift ;;
    --port) PORT="${2:-}"; [ $# -gt 1 ] && shift ;;
    --skip-verify) SKIP_VERIFY=1 ;;
    --verify) FORCE_VERIFY=1 ;;
    --think) THINK=1 ;;
    --no-browser) OPEN_BROWSER=0 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 2 ;;
  esac
  shift
done
case "$CTX" in ''|*[!0-9]*) echo "--ctx must be a number"; exit 2 ;; esac
case "$PORT" in ''|*[!0-9]*) echo "--port must be a number"; exit 2 ;; esac
[ "$CTX" -gt 16384 ] && CTX=16384
[ "$CTX" -lt 512 ] && CTX=512
URL="http://127.0.0.1:$PORT"

# ---------- 1. Look at the computer ----------
OS="$(uname -s)"
ARCH="$(uname -m)"
case "$ARCH" in x86_64|amd64) ARCH=x64 ;; arm64|aarch64) ARCH=arm64 ;; esac
UNIFIED=0
VRAM_FREE_MB=0

if [ "$OS" = "Darwin" ]; then
  PLATFORM="macos-$ARCH"
  TOTAL_MB=$(( $(sysctl -n hw.memsize) / 1048576 ))
  PAGE=$(sysctl -n hw.pagesize)
  # free + inactive + speculative pages are available to a new process
  AVAIL_PAGES=$(vm_stat | awk '/Pages free|Pages inactive|Pages speculative/ {gsub("\\.","",$NF); s+=$NF} END {print s+0}')
  FREE_MB=$(( AVAIL_PAGES * PAGE / 1048576 ))
  [ "$ARCH" = "arm64" ] && UNIFIED=1
elif [ "$OS" = "Linux" ]; then
  PLATFORM="linux-$ARCH"
  TOTAL_MB=$(( $(awk '/^MemTotal:/ {print $2}' /proc/meminfo) / 1024 ))
  FREE_MB=$(( $(awk '/^MemAvailable:/ {print $2}' /proc/meminfo) / 1024 ))
  if command -v nvidia-smi >/dev/null 2>&1; then
    VRAM_FREE_MB=$(nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -dc '0-9') || true
    VRAM_FREE_MB=${VRAM_FREE_MB:-0}
  fi
else
  echo "This script is for macOS and Linux. On Windows, run preflight.ps1."; exit 1
fi

# Test hooks: let the numbers be set by hand (used for checking the logic, never needed normally)
TOTAL_MB=${PF_TOTAL_MB:-$TOTAL_MB}
FREE_MB=${PF_FREE_MB:-$FREE_MB}
VRAM_FREE_MB=${PF_VRAM_FREE_MB:-$VRAM_FREE_MB}

# Keep room for the operating system: at least 4 GB, or a quarter of memory if that is more
RESERVE_MB=$(( TOTAL_MB / 4 )); [ "$RESERVE_MB" -lt 4096 ] && RESERVE_MB=4096
RAM_BUDGET_MB=$(( TOTAL_MB - RESERVE_MB ))
[ "$FREE_MB" -lt "$RAM_BUDGET_MB" ] && RAM_BUDGET_MB=$FREE_MB
[ "$RAM_BUDGET_MB" -lt 0 ] && RAM_BUDGET_MB=0

echo "Computer:        $PLATFORM"
echo "Memory:          ${TOTAL_MB} MB total, ${FREE_MB} MB free now"
echo "Kept for system: ${RESERVE_MB} MB"
echo "Model budget:    ${RAM_BUDGET_MB} MB$( [ $UNIFIED = 1 ] && echo ' (unified memory, GPU shares it)')"
[ "$VRAM_FREE_MB" -gt 0 ] && echo "GPU memory free: ${VRAM_FREE_MB} MB"
[ "$CTX" -gt 4096 ] && echo "Note: a context above 4096 needs extra memory, and with 12B or larger models more than this script counts."

# ---------- 2. Look at llama.cpp ----------
BIN="$HERE/bin/$PLATFORM"
SERVER="$BIN/llama-server"

# The graphics card only helps if this llama.cpp build can use it
if [ "$VRAM_FREE_MB" -gt 0 ] && ! compgen -G "$BIN/libggml-cuda*" >/dev/null && ! compgen -G "$BIN/libggml-vulkan*" >/dev/null; then
  echo "Note: this PC has an NVIDIA card, but the llama.cpp in bin/$PLATFORM/ is not the CUDA build,"
  echo "      so the model will use system memory instead. See README, step 1."
  VRAM_FREE_MB=0
fi

if [ ! -f "$SERVER" ]; then
  echo "llama-server not found in bin/$PLATFORM/. See README, step 1."
  [ $DRY = 1 ] || exit 1
else
  VERSION_TEXT="$("$SERVER" --version 2>&1)" || VERSION_TEXT=""
  if [ -z "$VERSION_TEXT" ]; then
    echo; echo "llama-server is there but would not run. See README, step 1 (on a Mac, the note about quarantine)."; exit 1
  fi
  BUILD=$(printf '%s\n' "$VERSION_TEXT" | sed -n -e 's/.*(build \([0-9][0-9]*\).*/\1/p' -e 's/^version: \([0-9][0-9]*\) .*/\1/p' | head -1)
  if [ -z "$BUILD" ] || [ "$BUILD" -lt "$MIN_BUILD" ]; then
    echo; echo "This llama.cpp (build ${BUILD:-unknown}) is too old to keep other websites in your browser away from the model."
    echo "Download release b$MIN_BUILD or newer. See README, step 1. Not starting."; exit 1
  fi
  echo "llama.cpp:       build $BUILD"
fi

# If something already answers at this address, the model could not use it, and the browser
# would open the wrong thing.
if [ $DRY = 0 ] && (exec 3<>"/dev/tcp/127.0.0.1/$PORT") 2>/dev/null; then
  echo; echo "Something on this computer is already using $URL. Not starting."
  echo "If the launcher is already running in another window, open that address in your browser."
  echo "Otherwise start it again with another port, for example --port $(( PORT + 1 ))."
  exit 1
fi

# ---------- 3. Pick a model that fits and passes its check ----------
# Rough need: file size x 1.1, plus 0.5 GB, plus about 0.25 GB per 4096 tokens of context.
need_mb() { local sz_mb=$1; echo $(( sz_mb * 11 / 10 + 512 + CTX / 16 )); }
# A model on the graphics card still uses ordinary memory: allow half the file size plus 1 GB.
host_mb() { local sz_mb=$1; echo $(( sz_mb / 2 + 1024 )); }

# The checksum recorded for a file in models/SHA256SUMS, or nothing.
# Notepad saves that list as SHA256SUMS.txt, so that name works too.
# Copes with files edited on Windows (line endings, byte-order mark).
expected_sum() {
  local list sum
  for list in "$MODELS/SHA256SUMS" "$MODELS/SHA256SUMS.txt"; do
    [ -f "$list" ] || continue
    sum="$(sum_in_list "$1" "$list")"
    [ -n "$sum" ] && { echo "$sum"; return 0; }
  done
  return 0
}
sum_in_list() {
  LC_ALL=C awk -v n="$1" '
    NR==1 { sub(/^\357\273\277/, "") }
    { sub(/\r$/, ""); h=$1; f=$0; sub(/^[ \t]*[^ \t]+[ \t]+/, "", f); sub(/^\*/, "", f); sub(/[ \t]+$/, "", f) }
    f==n && length(h)==64 && h !~ /[^0-9A-Fa-f]/ { print tolower(h); exit }' "$2"
}

file_sum() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{sub(/^\\/, "", $1); print tolower($1)}'
  else sha256sum "$1" | awk '{sub(/^\\/, "", $1); print tolower($1)}'; fi
}

# models/.verified remembers files whose checksum already passed: one line per file,
#   <sha256>  <size in bytes>  <last-modified, seconds>  <filename>
# If the file's size and time are unchanged and the recorded checksum is still the one
# in SHA256SUMS, the slow full check is skipped. --verify always does the full check.
VERIFIED_LIST="$MODELS/.verified"
# GNU stat (Linux) first: on Linux "stat -f" means something else and would not fail.
file_mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }
verified_key() { echo "$1  $(wc -c < "$2" | tr -d ' ')  $(file_mtime "$2")  $(basename "$2")"; }
verified_before() {
  [ $FORCE_VERIFY = 0 ] && [ -f "$VERIFIED_LIST" ] || return 1
  grep -qxF -- "$(verified_key "$1" "$2")" "$VERIFIED_LIST" 2>/dev/null
}
save_verified() {
  # a read-only drive just means the full check runs again next time
  { [ -f "$VERIFIED_LIST" ] && grep -vF -- "  $(basename "$2")" "$VERIFIED_LIST" || true
    verified_key "$1" "$2"; } > "$VERIFIED_LIST.tmp" 2>/dev/null && mv -f "$VERIFIED_LIST.tmp" "$VERIFIED_LIST" 2>/dev/null || true
}

shopt -s nullglob
for f in "$MODELS"/*; do
  case "$(basename "$f")" in
    *.gguf.*|*.part|*.partial|*.crdownload|*.download) echo "Ignoring $(basename "$f"): unfinished download" ;;
  esac
done

CANDIDATES=()
for f in "$MODELS"/*.gguf; do
  # mmproj-* (vision) and mtp-* (draft) files are add-ons, not chat models
  case "$(basename "$f")" in mmproj-*|mtp-*) continue ;; esac
  sz=$(( $(wc -c < "$f") / 1048576 ))
  CANDIDATES+=("$sz:$f")
done
if [ ${#CANDIDATES[@]} -eq 0 ]; then
  echo; echo "No .gguf model found in $MODELS. See README, step 2."; exit 1
fi

# Order to try them in: first the models that fit fully on the graphics card, then the ones
# that fit in system memory, largest first in each group. A smaller model on the card is
# many times faster than a bigger one without it. A model is never split between the two.
ON_CARD=""; IN_RAM=""; BIGGER=""
while IFS= read -r line; do
  sz="${line%%:*}"; f="${line#*:}"; name="$(basename "$f")"; need=$(need_mb "$sz"); host=$(host_mb "$sz")
  on_card=0
  [ "$VRAM_FREE_MB" -gt 0 ] && [ "$need" -le $(( VRAM_FREE_MB * 9 / 10 )) ] && on_card=1
  if [ $on_card = 1 ] && [ "$host" -le "$FREE_MB" ]; then ON_CARD="${ON_CARD}gpu:$need:$f"$'\n'
  elif [ "$need" -le "$RAM_BUDGET_MB" ]; then
    IN_RAM="${IN_RAM}$([ $UNIFIED = 1 ] && echo unified || echo cpu):$need:$f"$'\n'
    [ -n "$BIGGER" ] || BIGGER="$name"
  elif [ $on_card = 1 ]; then echo "Skipping $name: it fits on the graphics card, but also needs about ${host} MB of free system memory"
  else echo "Skipping $name: needs about ${need} MB"; fi
done < <(printf '%s\n' "${CANDIDATES[@]}" | sort -t: -k1,1 -nr)

CHOSEN=""; MODE=""; NEED=0; REJECTED=0; DAMAGED=""
while IFS= read -r line; do
  [ -n "$line" ] || continue
  mode="${line%%:*}"; line="${line#*:}"; need="${line%%:*}"; f="${line#*:}"; name="$(basename "$f")"

  if [ $SKIP_VERIFY = 0 ]; then
    expected="$(expected_sum "$name")"
    if [ -z "$expected" ]; then
      echo "Skipping $name: no checksum for it in models/SHA256SUMS (README, step 3)"
      REJECTED=$(( REJECTED + 1 )); continue
    fi
    if verified_before "$expected" "$f"; then
      echo "Checksum OK (checked on an earlier launch, file unchanged; use --verify to check again)."
      CHOSEN="$f"; MODE=$mode; NEED=$need; break
    fi
    echo "Checking $name (this can take a minute on a USB drive)..."
    actual="$(file_sum "$f" 2>/dev/null)" || actual=""
    if [ -z "$actual" ]; then
      echo "Skipping $name: the file could not be read all the way through"
      REJECTED=$(( REJECTED + 1 )); DAMAGED="${DAMAGED}*    $name"$'\n'; continue
    fi
    if [ "$actual" != "$expected" ]; then
      echo "Skipping $name: checksum does NOT match. It may be damaged, half downloaded, or not the file you meant."
      REJECTED=$(( REJECTED + 1 )); DAMAGED="${DAMAGED}*    $name"$'\n'; continue
    fi
    echo "Checksum OK."
    save_verified "$expected" "$f"
  fi
  CHOSEN="$f"; MODE=$mode; NEED=$need; break
done < <(printf '%s%s' "$ON_CARD" "$IN_RAM")

if [ -z "$CHOSEN" ]; then
  echo
  if [ $REJECTED -gt 0 ]; then
    echo "No model passed its check, so nothing was started. Download the skipped files again,"
    echo "or fix their lines in models/SHA256SUMS (README, steps 2 and 3)."
  else
    echo "None of the models on this drive fits safely in this computer's free memory."
    echo "Close other programs and try again, or add a smaller model (see the README table)."
  fi
  exit 1
fi
echo "Chosen model:    $(basename "$CHOSEN") (needs about ${NEED} MB, runs on ${MODE})"
[ "$MODE" = gpu ] && [ -n "$BIGGER" ] && echo "Note: $BIGGER is bigger, but it would run without the graphics card and be much slower."
[ $REJECTED -gt 0 ] && echo "Note: $REJECTED model file(s) were skipped. See above."

# ---------- 4. Launch, for this computer only ----------
# --host 127.0.0.1          other computers cannot connect
# --cors-origins localhost  other websites open in your browser are refused
NGL=0; [ "$MODE" != cpu ] && NGL=999
CMD=("$SERVER" -m "$CHOSEN" --host 127.0.0.1 --port "$PORT" --cors-origins localhost -c "$CTX" -ngl "$NGL")
# Thinking: Gemma 4 can spend most of an answer's length thinking out of sight, which makes
# replies slow and can cut them off. It is off unless --think is given.
HELP_TEXT="$("$SERVER" --help 2>&1)" || HELP_TEXT=""
if printf '%s\n' "$HELP_TEXT" | grep -c -- '--reasoning \[on|off' >/dev/null; then
  CMD+=(--reasoning "$([ $THINK = 1 ] && echo on || echo off)")
elif [ $THINK = 0 ]; then
  echo "Note: this llama.cpp cannot turn the model's thinking off, so some answers may be slow or cut short."
fi
echo; echo "Command: ${CMD[*]}"
# Said last, and with a pause, because the server's own messages scroll everything else away.
if [ -n "$DAMAGED" ]; then
  echo
  echo "**********************************************************************"
  echo "*  WARNING: this drive has a damaged model file:"
  printf '%s' "$DAMAGED"
  echo "*  It was NOT used. Download it again when you can."
  echo "*  Using $(basename "$CHOSEN") instead."
  echo "**********************************************************************"
fi
if [ $DRY = 1 ]; then echo "Dry run: not starting."; exit 0; fi
if [ -n "$DAMAGED" ]; then echo "Starting in 5 seconds..."; sleep "${PF_PAUSE:-5}"; fi

# The server answers "Loading model" until it is ready, which can take minutes from a USB drive.
# So a small helper waits in the background, asks it once a second, and opens the browser only
# when it says it is ready. It stops by itself if the server stops, and it never stops the server.
server_ready() {
  local reply=""
  exec 3<>"/dev/tcp/127.0.0.1/$PORT" || return 1
  printf 'GET /health HTTP/1.0\r\nHost: 127.0.0.1:%s\r\n\r\n' "$PORT" >&3
  IFS= read -r -t 5 reply <&3 || true
  case "$reply" in HTTP/*" 200"*) return 0 ;; *) return 1 ;; esac
}
server_alive() {   # this script becomes the server, so they share a process number
  if command -v ps >/dev/null 2>&1; then case "$(ps -o stat= -p $$ 2>/dev/null)" in ''|Z*) return 1 ;; *) return 0 ;; esac
  else kill -0 $$ 2>/dev/null; fi
}
open_browser() {
  if [ "$OS" = "Darwin" ]; then open "$URL"
  elif [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && command -v xdg-open >/dev/null 2>&1; then nohup xdg-open "$URL"
  else return 1; fi
}
when_ready() {
  until (server_ready) 2>/dev/null; do
    sleep 1
    server_alive || return 0   # the server has stopped, so there is nothing to open
  done
  server_alive || return 0
  echo; echo ">>> The model is ready. Chat at $URL"
  [ $OPEN_BROWSER = 1 ] || return 0
  open_browser </dev/null >/dev/null 2>&1 ||
    echo ">>> No browser could be opened from here. Open that address in your browser yourself."
}
if [ $OPEN_BROWSER = 1 ]; then
  echo "Starting. Your browser will open by itself when the model is ready, which can take a few minutes."
else
  echo "Starting. The address to open will show here when the model is ready, which can take a few minutes."
fi
echo "Leave this window open while you chat. Press Ctrl+C here to stop."
when_ready &
exec "${CMD[@]}"
