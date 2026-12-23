import json, sys, urllib.request, urllib.error, os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
pat = open(os.path.join(root,'.secrets','sb_pat')).read().strip()
ref = open(os.path.join(root,'.secrets','sb_ref')).read().strip()
sql = sys.argv[1] if len(sys.argv)>1 else sys.stdin.read()
req = urllib.request.Request(
    f'https://api.supabase.com/v1/projects/{ref}/database/query',
    data=json.dumps({'query': sql}).encode(), method='POST',
    headers={'Authorization':'Bearer '+pat,'Content-Type':'application/json'})
try:
    with urllib.request.urlopen(req, timeout=60) as r:
        print(r.status, r.read().decode()[:2000])
except urllib.error.HTTPError as e:
    print('ERR', e.code, e.read().decode()[:1000])
