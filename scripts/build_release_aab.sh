#!/usr/bin/env bash
# Obfuscated Play Store AAB. Symbols stay under build/symbols (gitignored).
set -euo pipefail
cd "$(dirname "$0")/.."

SYMBOLS_DIR="${SPLIT_DEBUG_INFO:-build/symbols}"
mkdir -p "$SYMBOLS_DIR"

flutter pub get
flutter build appbundle --release \
  --obfuscate \
  --split-debug-info="$SYMBOLS_DIR"

echo ""
echo "AAB: build/app/outputs/bundle/release/app-release.aab"
echo "Symbols (private): $SYMBOLS_DIR"
echo "Do not commit or ship the symbols folder."
