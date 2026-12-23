import json, os, time, random, urllib.request, urllib.error, base64, subprocess

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJECT = 'ehtewa'
BASE = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'
anon = open(os.path.join(root, '.secrets', 'sb_anon')).read().strip()

def http(url, method='GET', payload=None, headers=None, raw=False):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers=headers or {'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req) as r:
            body = r.read().decode()
            return r.status, (body if raw else json.loads(body or '{}'))
    except urllib.error.HTTPError as e:
        body = e.read().decode()
        try:
            return e.code, json.loads(body or '{}')
        except Exception:
            return e.code, {'raw': body}

# 1) token للأدمن من الـservice account
import jwt as pyjwt, urllib.parse
sa = json.load(open(os.path.join(root, '.secrets', 'firebase-sa.json')))
def sa_token(scope='https://www.googleapis.com/auth/cloud-platform https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging'):
    now = int(time.time())
    payload = {'iss': sa['client_email'], 'scope': scope, 'aud': 'https://oauth2.googleapis.com/token',
               'iat': now, 'exp': now + 3600}
    assertion = pyjwt.encode(payload, sa['private_key'], algorithm='RS256')
    body = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                                   'assertion': assertion}).encode()
    req = urllib.request.Request('https://oauth2.googleapis.com/token', data=body,
                                 headers={'Content-Type': 'application/x-www-form-urlencoded'})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read())['access_token']
    except urllib.error.HTTPError as e:
        print('token err', e.read()[:300])
        return None

tok = sa_token()
print('sa token:', 'ok' if tok else 'FAIL')
AH = {'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'}

# 2) مستخدم تجريبي
email = f'test{random.randint(10000,99999)}@example.com'
st, d = http(f'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={WEB_KEY}', 'POST',
             {'email': email, 'password': 'Test12345', 'returnSecureToken': True})
uid = d.get('localId'); idt = d.get('idToken')
print('signup:', st, email, uid)

# 3) كود دعوة
code = 'TEST' + str(random.randint(1000,9999))
st, d = http(f'{BASE}/invites/{code}', 'PATCH', {'fields': {
    'days': {'integerValue': '7'}, 'used': {'booleanValue': False}, 'usedBy': {'stringValue': ''}}}, AH)
print('invite create:', st)

# 4) تفعيل الكود من الـEdge Function
st, d = http('https://cilnxrycztmjzqypynmu.supabase.co/functions/v1/redeem-invite', 'POST',
             {'code': code, 'idToken': idt}, {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + anon})
print('redeem:', st, d)

st, d = http(f'{BASE}/users/{uid}', 'GET', None, AH)
print('user doc:', json.dumps(d.get('fields', {}))[:300])

st, d = http('https://cilnxrycztmjzqypynmu.supabase.co/functions/v1/redeem-invite', 'POST',
             {'code': code, 'idToken': idt}, {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + anon})
print('redeem again (expect error):', st, d)

# 5) notify من حساب مش أدمن (متوقع 403)
st, d = http('https://cilnxrycztmjzqypynmu.supabase.co/functions/v1/notify', 'POST',
             {'title': 'تجربة', 'videoId': 'x', 'idToken': idt}, {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + anon})
print('notify as non-admin (expect 403):', st, d)

# 6) تنظيف
http(f'{BASE}/users/{uid}', 'DELETE', None, AH)
http(f'{BASE}/invites/{code}', 'DELETE', None, AH)
st, d = http(f'https://identitytoolkit.googleapis.com/v1/accounts:delete?key={WEB_KEY}', 'POST', {'idToken': idt})
print('cleanup:', st, d)
