import json, time, urllib.request, urllib.error, urllib.parse

import jwt

KEY = json.load(open('/tmp/kparts/k.json'))

SCOPES = 'https://www.googleapis.com/auth/cloud-platform https://www.googleapis.com/auth/firebase.messaging https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/identitytoolkit'


def token():
    now = int(time.time())
    payload = {
        'iss': KEY['client_email'],
        'scope': SCOPES,
        'aud': 'https://oauth2.googleapis.com/token',
        'iat': now,
        'exp': now + 3600,
    }
    assertion = jwt.encode(payload, KEY['private_key'], algorithm='RS256')
    body = urllib.parse.urlencode({
        'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        'assertion': assertion,
    }).encode()
    req = urllib.request.Request('https://oauth2.googleapis.com/token', data=body,
                                 headers={'Content-Type': 'application/x-www-form-urlencoded'})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read())['access_token']


def call(method, url, tok, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={'Authorization': 'Bearer ' + tok,
                                          'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status, r.read()[:400].decode('utf-8', 'ignore')
    except urllib.error.HTTPError as e:
        return e.code, e.read()[:400].decode('utf-8', 'ignore')


if __name__ == '__main__':
    t = token()
    print('token_ok', len(t))
    open('/tmp/gcp_token', 'w').write(t)
    base = 'https://firestore.googleapis.com/v1/projects/ehtewa/databases/(default)/documents'
    print('list videos', call('GET', base + '/videos', t)[0])
    print('list photos', call('GET', base + '/photos', t)[0])
