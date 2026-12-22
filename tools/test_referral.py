import json, os, random, time, urllib.request, urllib.error, urllib.parse
import jwt as pyjwt

root = '/workspace/ehtewa'
WEB_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJECT = 'ehtewa'
REF = open(os.path.join(root, '.secrets', 'sb_ref')).read().strip()
ANON = open(os.path.join(root, '.secrets', 'sb_anon')).read().strip()
BASE = 'https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents' % PROJECT
HOST = 'https://%s.supabase.co' % REF
sa = json.load(open(os.path.join(root, '.secrets', 'firebase-sa.json')))


def http(url, method='GET', payload=None, headers=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers=headers or {'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        body = e.read()
        try:
            return e.code, json.loads(body or b'{}')
        except Exception:
            return e.code, {'raw': body[:200].decode('utf-8', 'ignore')}


now = int(time.time())
assertion = pyjwt.encode({'iss': sa['client_email'],
                          'scope': 'https://www.googleapis.com/auth/datastore',
                          'aud': 'https://oauth2.googleapis.com/token',
                          'iat': now, 'exp': now + 3600}, sa['private_key'], algorithm='RS256')
body = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                               'assertion': assertion}).encode()
tok = json.loads(urllib.request.urlopen(urllib.request.Request(
    'https://oauth2.googleapis.com/token', data=body,
    headers={'Content-Type': 'application/x-www-form-urlencoded'}), timeout=30).read())['access_token']
AH = {'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'}


def signup(tag):
    email = '%s%d@example.com' % (tag, random.randint(1000, 9999))
    st, d = http('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + WEB_KEY, 'POST',
                 {'email': email, 'password': 'Test12345', 'returnSecureToken': True})
    return d['localId'], d['idToken']


uid_a, tok_a = signup('own')
uid_b, tok_b = signup('ref')
print('users', uid_a, uid_b)

code = uid_a[:6].upper()
st, _ = http(BASE + '/referrals/' + code, 'PATCH',
             {'fields': {'ownerUid': {'stringValue': uid_a},
                         'days': {'integerValue': '3'},
                         'uses': {'integerValue': '0'}}}, AH)
print('referral doc', st, code)

st, d = http(HOST + '/functions/v1/redeem-invite', 'POST',
             {'code': code, 'idToken': tok_b},
             {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + ANON})
print('redeem referral:', st, d)

for label, uid in (('owner', uid_a), ('redeemer', uid_b)):
    st, d = http(BASE + '/users/' + uid, 'GET', None, AH)
    f = d.get('fields', {})
    print(label, 'subscriptionEnd =', f.get('subscriptionEnd', {}).get('timestampValue'))

st, d = http(HOST + '/functions/v1/redeem-invite', 'POST',
             {'code': code, 'idToken': tok_a},
             {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + ANON})
print('owner redeeming own code (expect error):', st, d)

for uid, tk in ((uid_a, tok_a), (uid_b, tok_b)):
    http(BASE + '/users/' + uid, 'DELETE', None, AH)
    http('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=' + WEB_KEY, 'POST', {'idToken': tk})
http(BASE + '/referrals/' + code, 'DELETE', None, AH)
print('cleanup done')
