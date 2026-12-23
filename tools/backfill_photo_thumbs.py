import io
import json
import os
import time
import urllib.parse
import urllib.request

import jwt as pyjwt
from PIL import Image

root = '/workspace/ehtewa'
sa = json.load(open(os.path.join(root, '.secrets', 'firebase-sa.json')))
REF = open(os.path.join(root, '.secrets', 'sb_ref')).read().strip()
SR = open(os.path.join(root, '.secrets', 'sb_sr')).read().strip()
HOST = 'https://%s.supabase.co' % REF
BASE = 'https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents' % sa['project_id']

now = int(time.time())
assertion = pyjwt.encode({'iss': sa['client_email'],
                          'scope': 'https://www.googleapis.com/auth/datastore',
                          'aud': 'https://oauth2.googleapis.com/token',
                          'iat': now, 'exp': now + 3600}, sa['private_key'], algorithm='RS256')
body = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                               'assertion': assertion}).encode()
tok = json.loads(urllib.request.urlopen(urllib.request.Request(
    'https://oauth2.googleapis.com/token', data=body,
    headers={'Content-Type': 'application/x-www-form-urlencoded'})).read())['access_token']
AH = {'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'}


def get(url, headers):
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read(), dict(r.headers)


def patch_doc(path, fields):
    data = json.dumps({'fields': fields}).encode()
    req = urllib.request.Request(BASE + '/' + path + '?' + '&'.join(
        'updateMask.fieldPaths=' + k for k in fields), data=data, method='PATCH', headers=AH)
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.status


# كل الصور
docs = []
url = BASE + '/photos?pageSize=300'
while url:
    raw, _ = get(url, AH)
    d = json.loads(raw)
    docs.extend(d.get('documents', []))
    url = (BASE + '/photos?pageSize=300&pageToken=' + d['nextPageToken']) if d.get('nextPageToken') else None

print('photos:', len(docs))
fixed = 0
for doc in docs:
    pid = doc['name'].rsplit('/', 1)[-1]
    f = doc.get('fields', {})
    thumb = (f.get('thumb') or {}).get('stringValue', '')
    if thumb:
        continue
    storage = (f.get('storagePath') or {}).get('stringValue', '')
    if not storage:
        continue
    is_free = (f.get('isFree') or {}).get('booleanValue', False)
    raw, _ = get(HOST + '/storage/v1/object/photos/' + storage,
                 {'Authorization': 'Bearer ' + SR, 'apikey': SR})
    im = Image.open(io.BytesIO(raw)).convert('RGB')
    w = 540
    if im.width > w:
        im = im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)
    if not is_free:
        small = im.resize((28, max(1, int(im.height * 28 / im.width))), Image.LANCZOS)
        im = small.resize((w, int(im.height * w / small.width)), Image.BILINEAR)
    buf = io.BytesIO()
    im.save(buf, 'JPEG', quality=78)
    data = buf.getvalue()
    name = 'p_%s.jpg' % pid
    req = urllib.request.Request(HOST + '/storage/v1/object/thumbs/' + name, data=data, method='POST',
                                 headers={'Authorization': 'Bearer ' + SR, 'apikey': SR,
                                          'Content-Type': 'image/jpeg', 'x-upsert': 'true'})
    with urllib.request.urlopen(req, timeout=60) as r:
        st = r.status
    url_public = HOST + '/storage/v1/object/public/thumbs/' + name
    patch_doc('photos/' + pid, {'thumb': {'stringValue': url_public}})
    fixed += 1
    print('fixed', pid, st, len(data), 'bytes')
print('fixed total:', fixed)
