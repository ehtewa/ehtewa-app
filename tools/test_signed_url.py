import json, time, urllib.request, urllib.error

REF = open('/workspace/ehtewa/.secrets/sb_ref').read().strip()
SR = open('/workspace/ehtewa/.secrets/sb_sr').read().strip()
KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
HOST = f'https://{REF}.supabase.co'
FN = f'{HOST}/functions/v1/signed-url'
GCP = open('/tmp/gcp_token').read().strip()
BASE = 'https://firestore.googleapis.com/v1/projects/ehtewa/databases/(default)/documents'


def http(method, url, body=None, headers=None, raw=None):
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    h = headers or {}
    req = urllib.request.Request(url, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()


def signup(email):
    st, body = http('POST', f'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={KEY}',
                    {'email': email, 'password': 'Test123456', 'returnSecureToken': True},
                    {'Content-Type': 'application/json'})
    return json.loads(body)


def set_sub(uid, days):
    until = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() + days * 86400))
    st, body = http('PATCH', f'{BASE}/users/{uid}', {
        'fields': {'subscriptionEnd': {'timestampValue': until}}
    }, {'Authorization': 'Bearer ' + GCP, 'Content-Type': 'application/json'})
    return st


# 1) upload a test object
video = open('/tmp/test.mp4', 'rb').read()
st, body = http('POST', f'{HOST}/storage/v1/object/videos/test/paid-test.mp4', raw=video,
                headers={'Authorization': 'Bearer ' + open('/workspace/ehtewa/.secrets/sb_anon').read().strip(),
                         'apikey': open('/workspace/ehtewa/.secrets/sb_anon').read().strip(),
                         'Content-Type': 'video/mp4'})
print('upload', st, body[:120])

path = 'test/paid-test.mp4'
sub = signup(f'sub-{int(time.time())}@example.com')
non = signup(f'non-{int(time.time())}@example.com')
print('signup', 'ok' if 'idToken' in sub else sub)

print('set sub', set_sub(sub['localId'], 7))

st, body = http('POST', FN, {'path': path, 'idToken': sub['idToken']}, {'Content-Type': 'application/json'})
print('subscriber call', st, body[:200].decode('utf-8', 'ignore'))

st2, body2 = http('POST', FN, {'path': path, 'idToken': non['idToken']}, {'Content-Type': 'application/json'})
print('non-subscriber call', st2, body2[:200].decode('utf-8', 'ignore'))

# 4) use the signed url
try:
    url = json.loads(body)['url']
    st3, data = http('GET', url)
    print('signed fetch', st3, len(data), 'bytes', 'match' if data == video else 'MISMATCH')
except Exception as e:
    print('signed fetch error', e)
