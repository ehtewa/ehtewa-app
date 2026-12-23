import json, os, random, urllib.request, urllib.error, time, jwt as pyjwt, urllib.parse

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'
PROJECT = 'ehtewa'
REF = open(os.path.join(root,'.secrets','sb_ref')).read().strip()
SR = open(os.path.join(root,'.secrets','sb_sr')).read().strip()
ANON = open(os.path.join(root,'.secrets','sb_anon')).read().strip()
BASE = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'
HOST = f'https://{REF}.supabase.co'
sa = json.load(open(os.path.join(root,'.secrets','firebase-sa.json')))

def http(url, method='GET', payload=None, headers=None, raw=False):
    data = payload if isinstance(payload, bytes) else (json.dumps(payload).encode() if payload is not None else None)
    req = urllib.request.Request(url, data=data, method=method, headers=headers or {'Content-Type':'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            body = r.read()
            return r.status, (body if raw else json.loads(body or b'{}'))
    except urllib.error.HTTPError as e:
        body = e.read()
        try: return e.code, json.loads(body or b'{}')
        except Exception: return e.code, {'raw': body[:200].decode('utf-8','ignore')}

now=int(time.time())
assertion = pyjwt.encode({'iss':sa['client_email'],'scope':'https://www.googleapis.com/auth/datastore','aud':'https://oauth2.googleapis.com/token','iat':now,'exp':now+3600}, sa['private_key'], algorithm='RS256')
body = urllib.parse.urlencode({'grant_type':'urn:ietf:params:oauth:grant-type:jwt-bearer','assertion':assertion}).encode()
tok = json.loads(urllib.request.urlopen(urllib.request.Request('https://oauth2.googleapis.com/token', data=body, headers={'Content-Type':'application/x-www-form-urlencoded'}), timeout=30).read())['access_token']
AH = {'Authorization':'Bearer '+tok,'Content-Type':'application/json'}

email=f'free{random.randint(1000,9999)}@example.com'
st,d = http(f'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={WEB_KEY}','POST',{'email':email,'password':'Test12345','returnSecureToken':True})
uid, idt = d['localId'], d['idToken']
print('signup', st, uid)

data = b'free-video-bytes-' + str(random.randint(1000,9999)).encode()
st,d = http(f'{HOST}/storage/v1/object/videos/freetest.mp4','POST',data,{'Authorization':'Bearer '+ANON,'apikey':ANON,'Content-Type':'video/mp4'})
print('upload', st, d if st>=300 else 'ok')

for free in (True, False):
    vid = 'freetest' if free else 'paidtest'
    st,d = http(f'{BASE}/videos/{vid}','PATCH',{'fields':{'title':{'stringValue':'test'},'isFree':{'booleanValue':free},'storagePath':{'stringValue':vid+'.mp4'}}},AH)
    print('doc', vid, st)

st,d = http(f'{HOST}/functions/v1/signed-url','POST',{'path':'freetest.mp4','idToken':idt,'bucket':'videos'},{'Content-Type':'application/json','Authorization':'Bearer '+ANON})
print('free as non-subscriber (expect 200):', st, 'url' in d)
if st==200:
    got = urllib.request.urlopen(d['url'], timeout=60).read()
    print('bytes match:', got == data)

st,d = http(f'{HOST}/functions/v1/signed-url','POST',{'path':'paidtest.mp4','idToken':idt,'bucket':'videos'},{'Content-Type':'application/json','Authorization':'Bearer '+ANON})
print('paid as non-subscriber (expect 403):', st, d)

# cleanup
for vid in ('freetest','paidtest'):
    http(f'{BASE}/videos/{vid}','DELETE',None,AH)
http(f'{HOST}/storage/v1/object/videos/freetest.mp4','DELETE',None,{'Authorization':'Bearer '+SR,'apikey':SR})
http(f'{BASE}/users/{uid}','DELETE',None,AH)
st,_ = http(f'https://identitytoolkit.googleapis.com/v1/accounts:delete?key={WEB_KEY}','POST',{'idToken':idt})
print('cleanup', st)
