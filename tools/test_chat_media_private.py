import json, random, time, urllib.request, urllib.error

WEB = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
REF = open('/workspace/ehtewa/.secrets/sb_ref').read().strip()
ANON = open('/workspace/ehtewa/.secrets/sb_anon').read().strip()
HOST = 'https://%s.supabase.co' % REF
BASE = 'https://firestore.googleapis.com/v1/projects/ehtewa/databases/(default)/documents'
SIGN = HOST + '/functions/v1/chat-media-sign'


def http(url, method='GET', payload=None, token=None, raw=False, headers=None):
    data = payload if isinstance(payload, bytes) else (json.dumps(payload).encode() if payload is not None else None)
    h = headers or {'Content-Type': 'application/json'}
    if token:
        h['Authorization'] = 'Bearer ' + token
    req = urllib.request.Request(url, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            body = r.read()
            return r.status, (body if raw else json.loads(body or b'{}'))
    except urllib.error.HTTPError as e:
        body = e.read()
        try:
            return e.code, (body if raw else json.loads(body or b'{}'))
        except Exception:
            return e.code, {'raw': body[:150].decode('utf-8', 'ignore')}


def user(tag):
    email = '%s%d@example.com' % (tag, random.randint(10000, 99999))
    st, d = http('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + WEB, 'POST',
                 {'email': email, 'password': 'Test12345', 'returnSecureToken': True})
    return {'uid': d['localId'], 'email': email, 'tok': d['idToken']}


A, B, C = user('ma'), user('mb'), user('mc')
name = 'test%d.jpg' % random.randint(10000, 99999)
data = b'\xff\xd8\xff\xe0chat-media-' + str(random.randint(100, 999)).encode()

st, _ = http(HOST + '/storage/v1/object/chat_media/' + name, 'POST', data,
             headers={'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})
print('upload to private bucket:', st)

dm = '_'.join(sorted([A['uid'], B['uid']]))
http(BASE + '/dms/' + dm, 'PATCH', {'fields': {
    'members': {'arrayValue': {'values': [{'stringValue': A['uid']}, {'stringValue': B['uid']}]}},
    'lastMessage': {'stringValue': ''}}}, A['tok'])
print('dm created')

st, d = http(SIGN, 'POST', {'idToken': A['tok'], 'path': name, 'dmId': dm})
print('participant A (expect 200):', st)
url = d.get('url', '')
if url:
    got = urllib.request.urlopen(url, timeout=60).read()
    print('  bytes match:', got == data)

st, d = http(SIGN, 'POST', {'idToken': B['tok'], 'path': name, 'dmId': dm})
print('participant B (expect 200):', st)

st, d = http(SIGN, 'POST', {'idToken': C['tok'], 'path': name, 'dmId': dm})
print('outsider C (expect 403):', st, d.get('error'))

st, d = http(SIGN, 'POST', {'idToken': '', 'path': name, 'dmId': dm})
print('no token (expect 401):', st)

st, d = http(HOST + '/storage/v1/object/public/chat_media/' + name, 'GET', None, raw=True)
print('public URL (expect 400/404):', st)

# تنظيف
SR = open('/workspace/ehtewa/.secrets/sb_sr').read().strip()
http(HOST + '/storage/v1/object/chat_media/' + name, 'DELETE', None,
     headers={'Authorization': 'Bearer ' + SR, 'apikey': SR})
import jwt as pyjwt, urllib.parse
sa = json.load(open('/workspace/ehtewa/.secrets/firebase-sa.json'))
now = int(time.time())
a = pyjwt.encode({'iss': sa['client_email'], 'scope': 'https://www.googleapis.com/auth/datastore',
                  'aud': 'https://oauth2.googleapis.com/token', 'iat': now, 'exp': now + 3600},
                 sa['private_key'], algorithm='RS256')
b = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer', 'assertion': a}).encode()
sa_tok = json.loads(urllib.request.urlopen(urllib.request.Request(
    'https://oauth2.googleapis.com/token', data=b,
    headers={'Content-Type': 'application/x-www-form-urlencoded'})).read())['access_token']
http(BASE + '/dms/' + dm, 'DELETE', None, sa_tok)
for u in (A, B, C):
    http(BASE + '/users/' + u['uid'], 'DELETE', None, sa_tok)
    http('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=' + WEB, 'POST', {'idToken': u['tok']})
print('cleanup done')
