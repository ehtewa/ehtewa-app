import json, urllib.request, urllib.error, time

KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJ = 'ehtewa'


def post(url, body, token=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode(),
                                 method='POST', headers={'Content-Type': 'application/json'})
    if token:
        req.add_header('Authorization', 'Bearer ' + token)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status, json.loads(r.read())
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b'{}')


def patch(url, body, token):
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method='PATCH',
                                 headers={'Content-Type': 'application/json',
                                          'Authorization': 'Bearer ' + token})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return str(e.code) + ' ' + e.read()[:160].decode('utf-8', 'ignore')


def get(url, token=None):
    req = urllib.request.Request(url)
    if token:
        req.add_header('Authorization', 'Bearer ' + token)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code


email = 'test-%d@example.com' % int(time.time())
st, res = post('https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=' + KEY,
               {'email': email, 'password': 'Test123456', 'returnSecureToken': True})
print('signup', st)
if st != 200:
    print(res)
    raise SystemExit
token = res['idToken']
uid = res['localId']

base = 'https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents' % PROJ
print('create user doc', patch(base + '/users/' + uid + '?key=' + KEY,
                               {'fields': {'email': {'stringValue': email},
                                           'subscriptionEnd': {'nullValue': None}}}, token))
print('read videos (auth)', get(base + '/videos?key=' + KEY, token))
print('read videoLinks as non-sub', get(base + '/videoLinks/v1?key=' + KEY, token))
print('write payment', patch(base + '/payments/testpay?key=' + KEY,
                             {'fields': {'uid': {'stringValue': uid},
                                         'email': {'stringValue': email},
                                         'status': {'stringValue': 'pending'},
                                         'amount': {'integerValue': '200'}}}, token))
print('read config', get(base + '/config/app?key=' + KEY, token))
