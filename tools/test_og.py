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


def http(url, method='GET', payload=None, headers=None):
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
            return r.status, r.read(), dict(r.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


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
free_id = 'ogfree' + suffix
paid_id = 'ogpaid' + suffix

data = b'og-test-' + suffix.encode()
http(HOST + '/storage/v1/object/videos/%s.mp4' % free_id, 'POST', data,
     {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'video/mp4'})
http(HOST + '/storage/v1/object/thumbs/%s.jpg' % free_id, 'POST', b'\xff\xd8\xff\xe0thumb-free',
     {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})
http(HOST + '/storage/v1/object/thumbs/%s.jpg' % paid_id, 'POST', b'\xff\xd8\xff\xe0thumb-paid',
     {'Authorization': 'Bearer ' + ANON, 'apikey': ANON, 'Content-Type': 'image/jpeg'})

http(BASE + '/videos/' + free_id, 'PATCH', {'fields': {
    'title': {'stringValue': 'رقصة النور — الجزء الأول'},
    'description': {'stringValue': 'فيديو رقص جديد من احتواء'},
    'isFree': {'booleanValue': True},
    'thumb': {'stringValue': HOST + '/storage/v1/object/public/thumbs/%s.jpg' % free_id},
    'storagePath': {'stringValue': '%s.mp4' % free_id},
    'views': {'integerValue': '37'},
}}, AH)
http(BASE + '/videos/' + paid_id, 'PATCH', {'fields': {
    'title': {'stringValue': 'فيديو مدفوع للمشتركين'},
    'description': {'stringValue': 'محتوى حصري'},
    'isFree': {'booleanValue': False},
    'thumb': {'stringValue': HOST + '/storage/v1/object/public/thumbs/%s.jpg' % paid_id},
    'storagePath': {'stringValue': '%s.mp4' % paid_id},
}}, AH)

for vid, label in ((free_id, 'FREE'), (paid_id, 'PAID')):
    url = HOST + '/functions/v1/share-page?id=' + vid
    st, body_bytes, headers = http(url, headers={'User-Agent': 'WhatsApp/2.23.1 A'})
    loc = headers.get('Location') or headers.get('location') or ''
    print('===', label, 'function status', st, '-> redirect:', loc[:100])
    if loc:
        st2, body_bytes, headers2 = http(loc, headers={'User-Agent': 'WhatsApp/2.23.1 A'})
        print('    public page status', st2, 'content-type', headers2.get('Content-Type'))
        st, headers = st2, headers2
    html = body_bytes.decode('utf-8', 'ignore')
    print('===', label, 'status', st, 'content-type', headers.get('Content-Type'))
    for tag in ('og:title', 'og:description', 'og:image', 'og:url'):
        marker = 'property="%s" content="' % tag
        i = html.find(marker)
        val = html[i + len(marker):html.find('"', i + len(marker))] if i >= 0 else 'MISSING'
        print('   %-15s %s' % (tag, val[:110]))
    print('   has <video>:', '<video src=' in html, '| lock box:', 'للمشتركين' in html)

for vid in (free_id, paid_id):
    http(BASE + '/videos/' + vid, 'DELETE', None, AH)
    for bucket in ('videos', 'thumbs'):
        ext = 'mp4' if bucket == 'videos' else 'jpg'
        http(HOST + '/storage/v1/object/%s/%s.%s' % (bucket, vid, ext), 'DELETE', None,
             {'Authorization': 'Bearer ' + SR, 'apikey': SR})
print('cleanup done')
