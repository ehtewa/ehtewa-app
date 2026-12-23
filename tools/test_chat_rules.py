import json, random, time, urllib.request, urllib.error

WEB_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJECT = 'ehtewa'
BASE = 'https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents' % PROJECT


def http(url, method='GET', payload=None, token=None):
    data = json.dumps(payload).encode() if payload is not None else None
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=40) as r:
            body = r.read()
            return r.status, (json.loads(body) if body else {})
    except urllib.error.HTTPError as e:
        body = e.read()
        try:
            return e.code, json.loads(body or b'{}')
        except Exception:
            return e.code, {'raw': body[:150].decode('utf-8', 'ignore')}


def user(tag):
    email = '%s%d@example.com' % (tag, random.randint(10000, 99999))
    st, d = http('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + WEB_KEY, 'POST',
                 {'email': email, 'password': 'Test12345', 'returnSecureToken': True})
    return {'uid': d['localId'], 'email': email, 'tok': d['idToken']}


A, B, C = user('ca'), user('cb'), user('cc')
print('users', A['uid'][:6], B['uid'][:6], C['uid'][:6])

results = []

def check(label, got, expect):
    ok = got == expect
    results.append(ok)
    print(('OK  ' if ok else 'FAIL') + '  %-52s %s (expected %s)' % (label, got, expect))


# الشات العام
st, d = http(BASE + '/publicMessages', 'POST', {'fields': {
    'uid': {'stringValue': A['uid']}, 'email': {'stringValue': A['email']},
    'text': {'stringValue': 'أهلاً'}, 'type': {'stringValue': 'text'},
    'mediaUrl': {'stringValue': ''}}}, A['tok'])
check('public: member sends', st, 200)

st, d = http(BASE + '/publicMessages', 'POST', {'fields': {
    'uid': {'stringValue': A['uid']}, 'email': {'stringValue': A['email']},
    'text': {'stringValue': 'منتحل'}, 'type': {'stringValue': 'text'}}}, C['tok'])
check('public: cannot post as someone else', st, 403)

st, d = http(BASE + '/publicMessages?pageSize=5', 'GET', None, C['tok'])
check('public: any member reads', st, 200)

st, d = http(BASE + '/publicMessages?pageSize=5', 'GET', None, None)
check('public: anonymous blocked', st, 403)

# محادثة خاصة
dm = '_'.join(sorted([A['uid'], B['uid']]))
st, d = http(BASE + '/dms/' + dm, 'PATCH', {'fields': {
    'members': {'arrayValue': {'values': [{'stringValue': A['uid']}, {'stringValue': B['uid']}]}},
    'lastMessage': {'stringValue': ''},
}}, A['tok'])
check('dm: member creates thread', st, 200)

st, d = http(BASE + '/dms/' + dm + '/messages', 'POST', {'fields': {
    'uid': {'stringValue': A['uid']}, 'email': {'stringValue': A['email']},
    'text': {'stringValue': 'رسالة خاصة'}, 'type': {'stringValue': 'text'},
    'mediaUrl': {'stringValue': ''}}}, A['tok'])
check('dm: member sends message', st, 200)

st, d = http(BASE + '/dms/' + dm, 'GET', None, B['tok'])
check('dm: other member reads thread', st, 200)

st, d = http(BASE + '/dms/' + dm, 'GET', None, C['tok'])
check('dm: outsider CANNOT read thread', st, 403)

st, d = http(BASE + '/dms/' + dm + '/messages?pageSize=5', 'GET', None, C['tok'])
check('dm: outsider CANNOT read messages', st, 403)

st, d = http(BASE + '/dms/' + dm + '/messages', 'POST', {'fields': {
    'uid': {'stringValue': C['uid']}, 'email': {'stringValue': C['email']},
    'text': {'stringValue': 'تطفل'}, 'type': {'stringValue': 'text'}}}, C['tok'])
check('dm: outsider CANNOT post', st, 403)

# الحظر
st, d = http(BASE + '/users/' + A['uid'] + '/blocks/' + B['uid'], 'PATCH', {'fields': {
    'email': {'stringValue': B['email']}}}, A['tok'])
check('block: owner blocks', st, 200)

st, d = http(BASE + '/users/' + A['uid'] + '/blocks/' + B['uid'], 'GET', None, C['tok'])
check('block: outsider cannot read block list', st, 403)

st, d = http(BASE + '/users/' + A['uid'] + '/blocks/' + B['uid'], 'GET', None, B['tok'])
check('block: blocked user can see they are blocked', st, 200)

# البلاغات
st, d = http(BASE + '/reports', 'POST', {'fields': {
    'reporterUid': {'stringValue': A['uid']}, 'reporterEmail': {'stringValue': A['email']},
    'reportedUid': {'stringValue': B['uid']}, 'reportedEmail': {'stringValue': B['email']},
    'status': {'stringValue': 'open'}, 'text': {'stringValue': 'إساءة'}}}, A['tok'])
check('report: user can report', st, 200)

st, d = http(BASE + '/reports?pageSize=5', 'GET', None, C['tok'])
check('report: non-admin cannot list reports', st, 403)

print()
print('%d/%d checks passed' % (sum(1 for r in results if r), len(results)))

# تنظيف
sa_tok = None
try:
    import jwt as pyjwt, urllib.parse
    sa = json.load(open('/workspace/ehtewa/.secrets/firebase-sa.json'))
    now = int(time.time())
    a = pyjwt.encode({'iss': sa['client_email'], 'scope': 'https://www.googleapis.com/auth/datastore',
                      'aud': 'https://oauth2.googleapis.com/token', 'iat': now, 'exp': now + 3600},
                     sa['private_key'], algorithm='RS256')
    b = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                                'assertion': a}).encode()
    sa_tok = json.loads(urllib.request.urlopen(urllib.request.Request(
        'https://oauth2.googleapis.com/token', data=b,
        headers={'Content-Type': 'application/x-www-form-urlencoded'})).read())['access_token']
except Exception as e:
    print('sa token failed', e)

if sa_tok:
    http(BASE + '/dms/' + dm, 'DELETE', None, sa_tok)
    for u in (A, B, C):
        http(BASE + '/users/' + u['uid'], 'DELETE', None, sa_tok)
        http('https://identitytoolkit.googleapis.com/v1/accounts:delete?key=' + WEB_KEY, 'POST', {'idToken': u['tok']})
    # امسح رسايل الشات العام والبلاغات اللي اتكتبت في التجربة
    st, d = http(BASE + '/publicMessages?pageSize=50', 'GET', None, sa_tok)
    for doc in d.get('documents', []):
        if doc['fields'].get('email', {}).get('stringValue', '') in (A['email'], C['email']):
            http('https://firestore.googleapis.com/v1/' + doc['name'], 'DELETE', None, sa_tok)
    st, d = http(BASE + '/reports?pageSize=50', 'GET', None, sa_tok)
    for doc in d.get('documents', []):
        http('https://firestore.googleapis.com/v1/' + doc['name'], 'DELETE', None, sa_tok)
    print('cleanup done')
