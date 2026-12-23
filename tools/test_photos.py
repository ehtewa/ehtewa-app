import json, os, random, time, urllib.request, urllib.error, urllib.parse
import jwt as pyjwt

root = '/workspace/ehtewa'
WEB_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJECT = 'ehtewa'
REF = open(os.path.join(root, '.secrets', 'sb_ref')).read().strip()
SR = open(os.path.join(root, '.secrets', 'sb_sr')).read().strip()
ANON = open(os.path.join(root, '.secrets', 'sb_anon')).read().strip()
BASE = 'https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents' % PROJECT
HOST = 'https://%s.supabase.co' % REF
sa = json.load(open(os.path.join(root, '.secrets', 'firebase-sa.json')))


def http(url, method='GET', payload=None, headers=None, raw=False):
    if isinstance(payload, bytes):
        data = payload
    elif payload is None:
        data = None
    else:
        data = json.dumps(payload).encode()
    req = urllib.request.Request(url, data=data, method=method,
                                 headers=headers or {'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            body = r.read()
            return r.status, (body if raw else json.loads(body or b'{}'))
    except urllib.error.HTTPError as e:
        body = e.read()
        try:
            return e.code, json.loads(body or b'{}')
        except Exception:
            return e.code, {'raw': body[:200].decode('utf-8', 'ignore')}


now = int(time.time())
assertion = pyjwt.encode({
    'iss': sa['client_email'],
    'scope': 'https://www.googleapis.com/auth/datastore',
    'aud': 'https://oauth2.googleapis.com/token',
    'iat': now, 'exp': now + 3600,
}, sa['private_key'], algorithm='RS256')
body = urllib.parse.urlencode({
    'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
    'assertion': assertion,
}).encode()
tok = json.loads(urllib.request.urlopen(urllib.request.Request(
    'https://oauth2.googleapis.com/token', data=body,
    headers={'Content-Type': 'application/x-www-form-urlencoded'}), timeout=30).read())['access_token']
AH = {'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'}

email = 'photo%d@example.com' % random.randint(1000, 9999)
st, d = http('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + WEB_KEY, 'POST',
             {'email': email, 'password': 'Test12345', 'returnSecureToken': True})
uid, idt = d['localId'], d['idToken']
print('signup', st, uid)

data = b'\xff\xd8\xff\xe0' + b'photo-bytes-' + str(random.randint(1000, 9999)).encode()
st, d = http(HOST + '/storage/v1/object/photos/photofree.jpg', 'POST', data,
             {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})
print('upload photo', st, d if st >= 300 else 'ok')
st, d = http(HOST + '/storage/v1/object/photos/photopaid.jpg', 'POST', data,
             {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})
print('upload photo2', st, d if st >= 300 else 'ok')

for vid, free in (('photofree', True), ('photopaid', False)):
    st, d = http(BASE + '/photos/' + vid, 'PATCH',
                 {'fields': {'isFree': {'booleanValue': free},
                             'storagePath': {'stringValue': vid + '.jpg'},
                             'thumb': {'stringValue': ''}}}, AH)
    print('doc', vid, st)

for vid in ('photofree', 'photopaid'):
    st, d = http(HOST + '/functions/v1/signed-url', 'POST',
                 {'path': vid + '.jpg', 'idToken': idt, 'bucket': 'photos'},
                 {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + ANON})
    print('signed', vid, '(free expect 200 / paid expect 403):', st, ('url' in d))

for vid in ('photofree', 'photopaid'):
    http(BASE + '/photos/' + vid, 'DELETE', None, AH)
    http(HOST + '/storage/v1/object/photos/' + vid + '.jpg', 'DELETE', None,
         {'Authorization': 'Bearer ' + SR, 'apikey': SR})
http(BASE + '/users/' + uid, 'DELETE', None, AH)
st, _ = http('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=' + WEB_KEY, 'POST',
             {'idToken': idt})
print('cleanup', st)
