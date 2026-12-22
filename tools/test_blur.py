import json, os, random, time, urllib.request, urllib.error, urllib.parse
import jwt as pyjwt

root = '/workspace/ehtewa'
WEB_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJECT = 'ehtewa'
REF = open(os.path.join(root, '.secrets', 'sb_ref')).read().strip()
ANON = open(os.path.join(root, '.secrets', 'sb_anon')).read().strip()
SR = open(os.path.join(root, '.secrets', 'sb_sr')).read().strip()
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

blurred = b'\xff\xd8\xff\xe0' + b'blurred-' + str(random.randint(100, 999)).encode()
clear = b'\xff\xd8\xff\xe0' + b'clear-' + str(random.randint(100, 999)).encode()

vid = 'blurtest'
st, _ = http(HOST + '/storage/v1/object/thumbs/%s.jpg' % vid, 'POST', blurred,
             {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})
print('upload blurred (public)', st)
st, _ = http(HOST + '/storage/v1/object/thumbs_clear/%s.jpg' % vid, 'POST', clear,
             {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})
print('upload clear (private)', st)

st, _ = http(BASE + '/videos/' + vid, 'PATCH', {'fields': {
    'title': {'stringValue': 'blur test'},
    'isFree': {'booleanValue': False},
    'thumb': {'stringValue': HOST + '/storage/v1/object/public/thumbs/%s.jpg' % vid},
    'thumbPath': {'stringValue': '%s.jpg' % vid},
    'storagePath': {'stringValue': '%s.mp4' % vid},
}}, AH)
print('video doc', st)

# غير مشترك
email = 'nb%d@example.com' % random.randint(1000, 9999)
st, d = http('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + WEB_KEY, 'POST',
             {'email': email, 'password': 'Test12345', 'returnSecureToken': True})
uid_nb, tok_nb = d['localId'], d['idToken']
st, d = http(HOST + '/functions/v1/signed-url', 'POST',
             {'path': '%s.jpg' % vid, 'idToken': tok_nb, 'bucket': 'thumbs_clear'},
             {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + ANON})
print('non-subscriber clear thumb (expect 403):', st, d.get('error'))

# مشترك
email2 = 'sub%d@example.com' % random.randint(1000, 9999)
st, d = http('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + WEB_KEY, 'POST',
             {'email': email2, 'password': 'Test12345', 'returnSecureToken': True})
uid_s, tok_s = d['localId'], d['idToken']
until = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() + 7 * 86400))
http(BASE + '/users/' + uid_s, 'PATCH', {'fields': {
    'email': {'stringValue': email2},
    'subscriptionEnd': {'timestampValue': until},
}}, AH)
st, d = http(HOST + '/functions/v1/signed-url', 'POST',
             {'path': '%s.jpg' % vid, 'idToken': tok_s, 'bucket': 'thumbs_clear'},
             {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + ANON})
print('subscriber clear thumb (expect 200):', st)
if st == 200:
    got = urllib.request.urlopen(d['url'], timeout=60).read()
    print('  bytes match clear:', got == clear)

# الصورة العامة (المغبشة) متاحة للكل
st, got = http(HOST + '/storage/v1/object/public/thumbs/%s.jpg' % vid, 'GET', None, {}, raw=True)
print('public blurred thumb (expect 200):', st, 'bytes match:', got == blurred if st == 200 else '')

# تنظيف
http(BASE + '/videos/' + vid, 'DELETE', None, AH)
for bucket, name in (('thumbs', '%s.jpg' % vid), ('thumbs_clear', '%s.jpg' % vid)):
    http(HOST + '/storage/v1/object/%s/%s' % (bucket, name), 'DELETE', None,
         {'Authorization': 'Bearer ' + SR, 'apikey': SR})
for uid, tk in ((uid_nb, tok_nb), (uid_s, tok_s)):
    http(BASE + '/users/' + uid, 'DELETE', None, AH)
    http('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=' + WEB_KEY, 'POST', {'idToken': tk})
print('cleanup done')
