#!/usr/bin/env bash
# ينشر firestore.rules على مشروع ehtewa من Cloud Shell (بياخد التوكن من جلسة المستخدم).
set -euo pipefail
cd /tmp
curl -sL https://raw.githubusercontent.com/ehtewa/ehtewa-app/main/firestore.rules -o rules.txt
echo "rules lines: $(wc -l < rules.txt)"
TOKEN=$(gcloud auth print-access-token)
PAYLOAD=$(python3 -c 'import json;print(json.dumps({"source":{"files":[{"name":"firestore.rules","content":open("rules.txt").read()}]}}))')
RS=$(curl -s -X POST -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d "$PAYLOAD" \
  https://firebaserules.googleapis.com/v1/projects/ehtewa/rulesets | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("name") or d)')
echo "ruleset: $RS"
curl -s -X PATCH -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d "{\"release\":{\"rulesetName\":\"$RS\"}}" \
  https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore
echo
echo "--- live release ---"
curl -s -H "Authorization: Bearer $TOKEN" https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore
echo
echo "DONE"
