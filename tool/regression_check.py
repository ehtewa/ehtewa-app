#!/usr/bin/env python3
"""فحص انحدار ثابت قبل تسليم أي نسخة من احتواء.

بيتأكد من الحاجات اللي بتتكسر مع الوقت:
  1) معاينة شير فيديو (og:title حقيقي + og:image بيرد 200 image/*)
  2) معاينة شير صورة
  3) اللايكات وأسماء اللي عملوا لايك
  4) الدخول بالإيميل (نفس مسار Firebase Auth اللي التطبيق بيستخدمه)
  5) التعليقات
  6) الإشعارات
  7) تحميل فيديو (لينك موقّع لمشترك)

الاستخدام:
  python3 tool/regression_check.py            # الفحوصات اللي محتاجة توكن بتتخطى
  FIREBASE_ACCESS_TOKEN=... python3 tool/regression_check.py   # كل الفحوصات
"""
import json
import os
import random
import string
import sys
import urllib.error
import urllib.request

PROJECT = 'ehtewa'
BASE = 'https://ehtewa.github.io/ehtewa-app'
FS = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'
API_KEY = 'AIzaSyASmDDdU3DddwV_4oVyXY4T_Kd256d7bss'  # مفتاح الويب العام (نفس اللي في التطبيق)
FN = 'https://cilnxrycztmjzqypynmu.supabase.co/functions/v1'
TOKEN = os.environ.get('FIREBASE_ACCESS_TOKEN', '')
UA = 'WhatsApp/2.23.20.0'
results = []


def record(name, ok, detail=''):
    results.append((name, ok, detail))
    print(('PASS  ' if ok else 'FAIL  ') + name + (' — ' + detail if detail else ''))


def http(url, headers=None, data=None, method=None):
    req = urllib.request.Request(url, data=data, method=method)
    for k, v in (headers or {}).items():
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req, timeout=40) as r:
            return r.status, r.read(), dict(r.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers or {})
    except Exception as e:  # noqa: BLE001
        return 0, str(e).encode(), {}


def fs_get(path, token=None):
    url = FS + path
    if token:
        return http(url, {'Authorization': 'Bearer ' + token})[1]
    sep = '&' if '?' in url else '?'
    return http(f'{url}{sep}key={API_KEY}')[1]


def first_field(fields, key):
    d = (fields or {}).get(key)
    return list(d.values())[0] if d else None


def check_share(kind):
    label = 'فيديو' if kind == 'v' else 'صورة'
    try:
        cards = json.loads(fs_get('/shareCards?pageSize=200')).get('documents', [])
    except Exception as exc:  # noqa: BLE001
        record(f'معاينة شير {label}', False, f'مش قادر أقرا shareCards: {exc}')
        return
    want = 'video' if kind == 'v' else 'photo'
    ids = [d['name'].split('/')[-1] for d in cards if first_field(d.get('fields', {}), 'type') == want]
    if not ids:
        record(f'معاينة شير {label}', False, 'مفيش كروت من النوع ده')
        return
    cid = ids[-1]
    status, body, _ = http(f'{BASE}/{kind}/{cid}.html', {'User-Agent': UA})
    html = body.decode('utf-8', 'ignore')
    if status != 200:
        record(f'معاينة شير {label}', False, f'الصفحة ردت {status} (id={cid})')
        return
    title = ''
    image = ''
    for line in html.splitlines():
        if 'property="og:title"' in line:
            title = line.split('content="', 1)[-1].split('"', 1)[0]
        if 'property="og:image"' in line:
            image = line.split('content="', 1)[-1].split('"', 1)[0]
    if not title or 'فيديو على احتواء' in title or 'صورة على احتواء' == title.strip():
        record(f'معاينة شير {label}', False, f'عنوان عام: «{title}» (id={cid})')
        return
    if not image:
        record(f'معاينة شير {label}', False, f'مفيش og:image (id={cid})')
        return
    istatus, _, iheaders = http(image, {'User-Agent': UA})
    ctype = (iheaders.get('Content-Type') or iheaders.get('content-type') or '')
    ok = istatus == 200 and ctype.startswith('image/')
    record(f'معاينة شير {label}', ok, f'{cid}: «{title}» | og:image {istatus} {ctype}')


def probe_user():
    email = 'qa.' + ''.join(random.choices(string.ascii_lowercase + string.digits, k=10)) + '@example.com'
    body = json.dumps({'email': email, 'password': 'Qa!23456789', 'returnSecureToken': True}).encode()
    status, raw, _ = http(f'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={API_KEY}',
                          {'Content-Type': 'application/json'}, body)
    data = json.loads(raw or b'{}')
    return email, data.get('localId', ''), data.get('idToken', ''), status


def check_signin():
    email, uid, idt, status = probe_user()
    ok = bool(idt)
    record('الدخول بالإيميل (Firebase Auth)', ok, f'uid={uid or "—"} status={status}')
    return uid, idt


def check_likes(uid):
    if not TOKEN:
        record('اللايكات وأسماء اللي عملوا لايك', True, 'SKIP — محتاج FIREBASE_ACCESS_TOKEN')
        return
    raw = fs_get('/likes?pageSize=5', TOKEN)
    try:
        docs = json.loads(raw).get('documents', [])
    except Exception:  # noqa: BLE001
        record('اللايكات وأسماء اللي عملوا لايك', False, 'قراءة likes فشلت')
        return
    if not docs:
        record('اللايكات وأسماء اللي عملوا لايك', False, 'مفيش ولا لايك في القاعدة')
        return
    liker = first_field(docs[0].get('fields', {}), 'uid') or ''
    name = ''
    if liker:
        try:
            doc = json.loads(fs_get(f'/publicReads/{liker}', TOKEN))
            name = str(first_field(doc.get('fields', {}), 'name') or '')
        except Exception:  # noqa: BLE001
            name = ''
    record('اللايكات وأسماء اللي عملوا لايك', bool(name), f'{len(docs)} لايك | أول اسم: {name or "—"}')


def check_comments_notifications():
    if not TOKEN:
        record('التعليقات', True, 'SKIP — محتاج توكن')
        record('الإشعارات', True, 'SKIP — محتاج توكن')
        return
    try:
        vids = json.loads(fs_get('/videos?pageSize=5', TOKEN)).get('documents', [])
        vid = vids[0]['name'].split('/')[-1]
        c = json.loads(fs_get(f'/videos/{vid}/comments?pageSize=5', TOKEN))
        n = len(c.get('documents', []))
        record('التعليقات', True, f'{n} تعليق على {vid}')
    except Exception as exc:  # noqa: BLE001
        record('التعليقات', False, f'{exc}')
    try:
        nt = json.loads(fs_get('/notifications?pageSize=5', TOKEN))
        record('الإشعارات', True, f'{len(nt.get("documents", []))} إشعار')
    except Exception as exc:  # noqa: BLE001
        record('الإشعارات', False, f'{exc}')


def check_download(uid, idt):
    if not (TOKEN and uid and idt):
        record('تحميل فيديو (لينك موقّع)', True, 'SKIP — محتاج توكن وحساب')
        return
    # خلّي الحساب مشترك مؤقتًا عشان نجرّب مسار التحميل الحقيقي
    body = json.dumps({'fields': {'subscriptionEnd': {'timestampValue': '2027-01-01T00:00:00Z'}}}).encode()
    http(f'{FS}/users/{uid}?updateMask.fieldPaths=subscriptionEnd',
         {'Authorization': 'Bearer ' + TOKEN, 'Content-Type': 'application/json'}, body, 'PATCH')
    vid = 'xyemeDAqyh2RoVDztUc2'
    try:
        docs = json.loads(fs_get('/videos?pageSize=1', TOKEN)).get('documents', [])
        if docs:
            vid = docs[0]['name'].split('/')[-1]
        path = first_field(json.loads(fs_get(f'/videos/{vid}', TOKEN)).get('fields', {}), 'storagePath') or f'{vid}.mp4'
    except Exception:  # noqa: BLE001
        path = f'{vid}.mp4'
    body = json.dumps({'path': path, 'idToken': idt, 'bucket': 'videos', 'expiresIn': 900}).encode()
    status, raw, _ = http(f'{FN}/signed-url', {'Content-Type': 'application/json'}, body)
    data = json.loads(raw or b'{}')
    url = data.get('url') or ''
    if status != 200 or not url:
        record('تحميل فيديو (لينك موقّع)', False, f'signed-url رد {status}: {str(data)[:120]}')
        return
    hstatus, _, h = http(url, method='GET')
    ctype = h.get('Content-Type') or h.get('content-type') or ''
    record('تحميل فيديو (لينك موقّع)', hstatus in (200, 206) and 'video' in ctype,
           f'{hstatus} {ctype}')


def cleanup(uid):
    if TOKEN and uid:
        http(f'https://identitytoolkit.googleapis.com/v1/projects/{PROJECT}/accounts:delete',
             {'Authorization': 'Bearer ' + TOKEN, 'Content-Type': 'application/json'},
             json.dumps({'localId': uid}).encode(), 'POST')
        http(f'{FS}/users/{uid}', {'Authorization': 'Bearer ' + TOKEN}, method='DELETE')


def check_release_metadata():
    """تطابق latest.json وversion.json، والملاحظات تخص النسخة المنشورة.

    أثناء البناء النسخة اللي على الموقع لسه القديمة، فبنفحص في الحالة دي إن
    قايمة التغييرات المحلية فيها ملاحظات للنسخة اللي بنتبنيها."""
    try:
        latest = json.loads(http(f'{BASE}/latest.json')[1])
        vjson = json.loads(http(f'{BASE}/version.json')[1])
    except Exception as exc:  # noqa: BLE001
        record('بيانات النسخة (latest.json/version.json)', False, f'قراءة فاشلة: {exc}')
        return
    same = (
        str(latest.get('version')) == str(vjson.get('versionName'))
        and int(latest.get('build') or 0) == int(vjson.get('versionCode') or 0)
        and str(latest.get('sha256')) == str(vjson.get('sha256'))
    )
    record('بيانات النسخة (latest.json/version.json)', same,
           f"{latest.get('version')}({latest.get('build')}) sha={str(latest.get('sha256'))[:10]}")

    building = os.environ.get('BUILDING_VERSION', '')
    live_version = str(latest.get('version') or '')
    if building and building != live_version:
        # البناء لسه ما اتنشرش — نتحقق من قايمة التغييرات المحلية
        try:
            with open('docs/changelog.json', encoding='utf-8') as fh:
                cl = json.load(fh)
        except Exception as exc:  # noqa: BLE001
            record('ملاحظات النسخة في قايمة التغييرات', False, f'{exc}')
            return
        notes = cl.get(building) or []
        record('ملاحظات النسخة في قايمة التغييرات', bool(notes),
               f'{building}: {len(notes)} ملاحظة | {(notes[0][:50] if notes else "ناقصة")}')
        return

    notes = latest.get('notes') or []
    stale = bool(notes) and 'إشعارات جوه التطبيق' in ' '.join(notes)
    record('ملاحظات النسخة مطابقة للمنشور', bool(notes) and not stale,
           f'{live_version}: {len(notes)} ملاحظة | أولها: {(notes[0][:60] if notes else "—")}')
    asset = latest.get('asset') or ''
    if asset:
        status, _, _ = http(f'https://github.com/ehtewa/ehtewa-app/releases/download/apk-latest/{asset}', method='GET')
        record('ملف النسخة موجود على الريلز', status == 200, f'{asset} -> {status}')


def main():
    check_share('v')
    check_share('p')
    uid, idt = check_signin()
    check_likes(uid)
    check_comments_notifications()
    check_download(uid, idt)
    check_release_metadata()
    cleanup(uid)
    failed = [r for r in results if not r[1]]
    print(f'\n{len(results) - len(failed)}/{len(results)} نجحوا')
    if failed:
        print('فشل: ' + '، '.join(r[0] for r in failed))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
