import json, os, random, time, urllib.request, urllib.error, urllib.parse
import jwt as pyjwt

root = '/workspace/ehtewa'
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

suffix = str(random.randint(10000, 99999))
free_id = 'sharefree' + suffix
paid_id = 'sharepaid' + suffix

data = b'share-test-bytes-' + suffix.encode()
http(HOST + '/storage/v1/object/videos/%s.mp4' % free_id, 'POST', data,
     {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'video/mp4'})

http(BASE + '/videos/' + free_id, 'PATCH', {'fields': {
    'title': {'stringValue': 'فيديو مشاركة مجاني'},
    'description': {'stringValue': 'وصف'},
    'isFree': {'booleanValue': True},
    'storagePath': {'stringValue': '%s.mp4' % free_id},
    'views': {'integerValue': '12'},
}}, AH)
http(BASE + '/videos/' + paid_id, 'PATCH', {'fields': {
    'title': {'stringValue': 'فيديو مشاركة مدفوع'},
    'isFree': {'booleanValue': False},
    'storagePath': {'stringValue': '%s.mp4' % paid_id},
}}, AH)

for vid, label in ((free_id, 'FREE'), (paid_id, 'PAID')):
    st, d = http(HOST + '/functions/v1/share?id=' + vid)
    print(label, st, {k: d.get(k) for k in ('title', 'isFree', 'views')},
          'videoUrl=' + ('YES' if d.get('videoUrl') else 'NO'))
    if d.get('videoUrl'):
        got = urllib.request.urlopen(d['videoUrl'], timeout=60).read()
        print('   video bytes match:', got == data)

# تنظيف
for vid in (free_id, paid_id):
    http(BASE + '/videos/' + vid, 'DELETE', None, AH)
http(HOST + '/storage/v1/object/videos/%s.mp4' % free_id, 'DELETE', None,
     {'Authorization': 'Bearer ' + SR, 'apikey': SR})
print('cleanup done')
