#!/usr/bin/env bash
# Sets GOOGLE_PLAY_SERVICE_ACCOUNT_JSON from a Play API service-account JSON file.
# Usage: scripts/set_play_service_account_secret.sh /path/to/play-api-sa.json
set -euo pipefail

JSON_PATH="${1:-}"
if [[ -z "$JSON_PATH" || ! -f "$JSON_PATH" ]]; then
  echo "Usage: $0 /path/to/play-api-service-account.json" >&2
  exit 1
fi

python3 - "$JSON_PATH" <<'PY'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
pk = data.get("private_key") or ""
email = data.get("client_email") or ""
if data.get("type") != "service_account":
    raise SystemExit("JSON type must be service_account")
if "BEGIN PRIVATE KEY" not in pk:
    raise SystemExit("JSON missing private_key")
if "@" not in email:
    raise SystemExit("JSON missing client_email")
if data.get("project_id") == "placeholder":
    raise SystemExit("Refusing placeholder project_id")
print(f"OK: {email} (project {data.get('project_id')})")
PY

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Pipe file into firebase secrets:set (interactive prompt avoided).
npx -y firebase-tools@latest functions:secrets:set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON --data-file="$JSON_PATH"

echo
echo "Next:"
echo "  1) Play Console → Users and permissions → Invite $JSON_PATH client_email"
echo "     with 'View financial data' + 'Manage orders and subscriptions' (or Admin)."
echo "  2) Enable Android Publisher API on the GCP project that owns the SA."
echo "  3) Deploy: npx firebase-tools@latest deploy --only functions:verifyPlayPurchase --force"
echo "  4) Play Console product ID must be: cbilling_yearly (package com.cbilling.app)"
