import json, sys, urllib.request, urllib.error, os

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
pat = open(os.path.join(root, '.secrets', 'sb_pat')).read().strip()
ref = open(os.path.join(root, '.secrets', 'sb_ref')).read().strip()
slug = sys.argv[1]
body = open(os.path.join(root, 'supabase', 'functions', slug, 'index.ts')).read()

def call(method, url, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        'Authorization': 'Bearer ' + pat,
        'Content-Type': 'application/json',
    })
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()

base = 'https://api.supabase.com/v1/projects/' + ref + '/functions'
status, text = call('PATCH', base + '/' + slug, {'body': body, 'verify_jwt': False})
if status >= 300:
    status, text = call('POST', base, {'slug': slug, 'name': slug, 'body': body, 'verify_jwt': False})
print(slug, status, text[:400])
