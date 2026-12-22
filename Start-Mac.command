#!/bin/bash
# AxiaLab Offline Gemma Launcher: double-click to start on a Mac.
# It runs preflight.sh from this same folder and keeps the window open afterwards.
cd "$(dirname "$0")" || exit 1

# macOS marks programs that came from the internet and blocks the ones Apple has not checked.
# llama.cpp is one of those. The mark can be cleared for this one folder, but only if you say so.
case "$(uname -m)" in arm64) BIN=bin/macos-arm64 ;; *) BIN=bin/macos-x64 ;; esac
if [ -f "$BIN/llama-server" ] && xattr -p com.apple.quarantine "$BIN/llama-server" >/dev/null 2>&1; then
  echo "macOS has marked llama.cpp as downloaded from the internet and will block it."
  echo "That is normal for free software Apple has not checked. It does not mean something is wrong,"
  echo "and it does not mean it is safe either. Say yes only if you got it from llama.cpp's official release page."
  printf 'Clear the mark for %s only? [y/N] ' "$BIN"
  read -r answer
  case "$answer" in y|Y|yes|Yes|YES) xattr -dr com.apple.quarantine "$BIN" ;; *) echo "Left as it is." ;; esac
  echo
fi

trap : INT   # Ctrl+C stops the model, not this window
bash ./preflight.sh "$@"
echo
echo "The launcher has stopped. If something went wrong, the reason is in the lines above."
printf 'Press Return to close. '
read -r _
