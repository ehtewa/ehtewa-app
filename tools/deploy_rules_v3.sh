#!/usr/bin/env bash
cd /tmp
curl -sL -H "Cache-Control: no-cache" "https://raw.githubusercontent.com/ehtewa/ehtewa-app/main/firestore.rules?x=$(date +%s%N)" -o rules.txt
grep -q dmOther rules.txt || { echo "STALE_RULES_ABORT"; exit 1; }
T=$(gcloud auth print-access-token)
PAYLOAD=$(python3 -c 'import json;print(json.dumps({"source":{"files":[{"name":"firestore.rules","content":open("rules.txt").read()}]}}))')
RS=$(curl -s -X POST -H "Authorization: Bearer $T" -H "Content-Type: application/json" -d "$PAYLOAD" https://firebaserules.googleapis.com/v1/projects/ehtewa/rulesets | python3 -c 'import json,sys;print(json.load(sys.stdin).get("name","NONE"))')
BODY="{\"release\":{\"name\":\"projects/ehtewa/releases/cloud.firestore\",\"rulesetName\":\"$RS\"}}"
C1=$(curl -s -o p1.txt -w '%{http_code}' -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" -d "$BODY" https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore)
C2="-"
if [ "$C1" != "200" ]; then
  C2=$(curl -s -o p2.txt -w '%{http_code}' -X PATCH -H "Authorization: Bearer $T" -H "Content-Type: application/json" -d "$BODY" "https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore?updateMask=rulesetName")
fi
curl -s -H "Authorization: Bearer $T" https://firebaserules.googleapis.com/v1/projects/ehtewa/releases/cloud.firestore -o rel.json
LRS=$(python3 -c 'import json;print(json.load(open("/tmp/rel.json")).get("rulesetName","").split("/")[-1])')
UPD=$(python3 -c 'import json;print(json.load(open("/tmp/rel.json")).get("updateTime",""))')
curl -s -H "Authorization: Bearer $T" "https://firebaserules.googleapis.com/v1/projects/ehtewa/rulesets/$LRS" -o live.json
HASUID=$(python3 -c 'import json;s=json.load(open("/tmp/live.json")).get("source",{}).get("files",[{}])[0].get("content","");print("uvE8BHzu" in s)')
HASMAIL=$(python3 -c 'import json;s=json.load(open("/tmp/live.json")).get("source",{}).get("files",[{}])[0].get("content","");print("solygalal" in s)')
NEWID=$(echo "$RS" | sed 's|.*/||')
SUMMARY="RESULT new_rs=$NEWID patch1=$C1 patch2=$C2 live_rs=$LRS upd=$UPD has_uid=$HASUID has_mail=$HASMAIL"
echo "$SUMMARY" > /tmp/summary.txt
echo "$SUMMARY"
if [ "$C1" != "200" ]; then head -c 200 p1.txt; echo; fi
if [ "$C2" != "-" ]; then head -c 200 p2.txt; echo; fi
echo SCRIPT_END
