import json, os, time, urllib.request, urllib.error, urllib.parse
import jwt as pyjwt

root = '/workspace/ehtewa'
sa = json.load(open(os.path.join(root, '.secrets', 'firebase-sa.json')))
proj = sa['project_id']


def token(scope='https://www.googleapis.com/auth/cloud-platform https://www.googleapis.com/auth/firebase'):
    now = int(time.time())
    payload = {'iss': sa['client_email'], 'scope': scope,
               'aud': 'https://oauth2.googleapis.com/token', 'iat': now, 'exp': now + 3600}
    assertion = pyjwt.encode(payload, sa['private_key'], algorithm='RS256')
    body = urllib.parse.urlencode({'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                                   'assertion': assertion}).encode()
    req = urllib.request.Request('https://oauth2.googleapis.com/token', data=body,
                                 headers={'Content-Type': 'application/x-www-form-urlencoded'})
    return json.loads(urllib.request.urlopen(req, timeout=30).read())['access_token']


def call(url, method='GET', payload=None, tok=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={'Authorization': 'Bearer ' + tok,
                                          'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode('utf-8', 'ignore')[:600]


tok = token()
content = open(os.path.join(root, 'firestore.rules')).read()
st, res = call('https://firebaserules.googleapis.com/v1/projects/%s/rulesets' % proj, 'POST', {
    'source': {'files': [{'name': 'firestore.rules', 'content': content}]}
}, tok)
print('ruleset', st, res if st >= 300 else res.get('name'))

if st < 300:
    ruleset = res['name']
    body = {'release': {'name': 'projects/%s/releases/cloud.firestore' % proj,
                        'rulesetName': ruleset}}
    st2, res2 = call('https://firebaserules.googleapis.com/v1/projects/%s/releases/cloud.firestore?updateMask=rulesetName' % proj,
                     'PATCH', body, tok)
    print('release', st2, res2 if st2 >= 300 else res2.get('rulesetName'))
