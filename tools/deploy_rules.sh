#!/usr/bin/env bash
# ينشر firestore.rules على مشروع ehtewa من Cloud Shell ويطبع نتيجة النشر والتحقق.
set -uo pipefail
cd /tmp
curl -sL "https://raw.githubusercontent.com/ehtewa/ehtewa-app/main/firestore.rules?x=$RANDOM" -o rules.txt
echo "lines=$(wc -l < rules.txt) has_uid=$(grep -c uvE8BHzu rules.txt) has_mail=$(grep -c solygalal rules.txt)"
T=$(gcloud auth print-access-token)
PAYLOAD=$(python3 -c 'import json;print(json.dumps({"source":{"files":[{"name":"firestore.rules","content":open("rules.txt").read()}]}}))')
RS=$(curl -s -X POST -H "Authorization: Bearer $T" -H "Content-Type: application/json" -d "$PAYLOAD" \
  https://firebaserules.googleapis.com/v1/projects/ehtewa/rulesets \
  | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("name","ERR:"+json.dumps(d)[:160]))')
echo "NEWRS=$RS"
BODY="{\"release\":{\"name\":\"projects/ehtewa/releases/cloud.firestore\",\"rulesetName\":\"$RS\"}}"
CODE=$(curl -s -o /tmp/p1 -w '%{http_code}' -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" \
  -d "$BODY" https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore)
echo "PATCH1=$CODE $(head -c 200 /tmp/p1)"
if [ "$CODE" != "200" ]; then
  CODE2=$(curl -s -o /tmp/p2 -w '%{http_code}' -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" \
    -d "$BODY" "https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore?updateMask=rulesetName")
  echo "PATCH2=$CODE2 $(head -c 200 /tmp/p2)"
fi
S=$(curl -s -H "Authorization: Bearer $T" https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore)
echo "RELEASE=$(echo "$S" | tr -d '\n' | head -c 300)"
LRS=$(echo "$S" | grep -o 'rulesets/[a-z0-9-]*' | head -1)
curl -s -H "Authorization: Bearer $T" "https://firebaserules.googleapis.com/v1/$LRS" -o live.json
python3 -c "import json;d=json.load(open('live.json'));s=d.get('source',{}).get('files',[{}])[0].get('content','');print('LEN',len(s));print('HAS_UID','uvE8BHzu' in s);print('HAS_MAIL','solygalal' in s)"
echo DONE2
