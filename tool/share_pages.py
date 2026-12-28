#!/usr/bin/env python3
"""Generates static share pages with Open Graph tags for every video and photo.

Why static: ehtewa.github.io is GitHub Pages, so /v/?id=... always serves one
generic HTML file and link previews (WhatsApp/Facebook/Telegram) show only the
domain. One file per item at /v/<id>.html gives every link its own og:title,
og:description and og:image.
"""
import html
import json
import os
import sys
import urllib.request

PROJECT = 'ehtewa'
BASE = 'https://ehtewa.github.io/ehtewa-app'
THUMBS = 'https://cilnxrycztmjzqypynmu.supabase.co/storage/v1/object/public/thumbs'
FS = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'
# مفتاح الويب العام (مش سر) — قواعد Firestore بتسمح بقراءة shareCards من غير تسجيل دخول
API_KEY = os.environ.get('FIREBASE_API_KEY', 'AIzaSyASmDDdU3DdDwV_4oVyXY4T_Kd256d7bss')

CSS = """  @font-face{font-family:Cairo;src:url(../fonts/Cairo-700.ttf) format("truetype");font-weight:700;font-display:swap}
  @font-face{font-family:Cairo;src:url(../fonts/Cairo-400.ttf) format("truetype");font-weight:400;font-display:swap}
  :root{--bg:#0a0a0c;--card:#141418;--orange:#ff4b2b;--text:#f7f7f8;--muted:#8b8b93;--line:#26262c}
  *{box-sizing:border-box}
  body{margin:0;min-height:100vh;background:var(--bg);color:var(--text);font-family:Cairo,system-ui,Tahoma,sans-serif;
       display:flex;align-items:center;justify-content:center;padding:24px}
  .card{width:100%;max-width:420px;background:var(--card);border:1px solid var(--line);border-radius:22px;overflow:hidden;text-align:center}
  .thumb{width:100%;aspect-ratio:1;object-fit:cover;background:linear-gradient(135deg,#1c1c22,#2a1a16);display:block}
  .body{padding:18px 18px 22px}
  h1{font-size:19px;margin:6px 0 6px;font-weight:700}
  p{color:var(--muted);font-size:13px;margin:0 0 16px;line-height:1.7}
  .btn{display:block;width:100%;padding:15px;border-radius:14px;background:var(--orange);color:#fff;font-weight:700;
       font-size:16px;text-decoration:none;margin-bottom:10px}
  .btn2{background:transparent;border:1px solid var(--line);color:var(--text);font-size:14px;padding:13px}
  .brand{display:flex;align-items:center;justify-content:center;gap:8px;margin-bottom:6px}
  .dot{width:8px;height:8px;border-radius:50%;background:var(--orange)}
  .name{font-weight:700;font-size:14px;color:var(--muted)}"""

PAGE = """<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{url}">
<meta property="og:site_name" content="احتواء">
<meta property="og:locale" content="ar_EG">
<meta property="og:type" content="{ogtype}">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{image}">
<meta property="og:image:secure_url" content="{image}">
<meta property="og:image:alt" content="{title}">
<meta property="og:image:type" content="image/jpeg">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{title}">
<meta name="twitter:description" content="{desc}">
<meta name="twitter:image" content="{image}">
<meta name="twitter:image:alt" content="{title}">
<meta name="theme-color" content="#0a0a0c">
<link rel="icon" href="../icon.png">
<style>
{css}
</style>
</head>
<body>
<div class="card">
  <img class="thumb" src="{image}" alt="{title}">
  <div class="body">
    <div class="brand"><span class="dot"></span><span class="name">احتواء</span></div>
    <h1>{title}</h1>
    <p>{desc}</p>
    <a class="btn" href="{deep}">افتح في التطبيق</a>
    <a class="btn btn2" href="../">حمّل التطبيق</a>
  </div>
</div>
<script>
  if (/android|iphone|ipad/i.test(navigator.userAgent)) {{
    setTimeout(function(){{ location.href = {deep_js}; }}, 400);
  }}
</script>
</body>
</html>
"""


def get(path, token=None):
    """Reads Firestore. Without a token it uses the public web API key, which
    works for shareCards (public read rule)."""
    url = FS + path
    if token:
        req = urllib.request.Request(url)
        req.add_header('Authorization', 'Bearer ' + token)
    else:
        sep = '&' if '?' in url else '?'
        req = urllib.request.Request(f'{url}{sep}key={API_KEY}')
    with urllib.request.urlopen(req, timeout=40) as r:
        return json.load(r)


def val(f, key):
    d = (f or {}).get(key)
    if not d:
        return ''
    return str(list(d.values())[0])


def clean(text, fallback):
    t = (text or '').strip()
    letters = [c for c in t if c.isalpha()]
    if len(letters) < 2:
        return fallback
    return t


def write(path, out):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as fh:
        fh.write(out)


def render(kind, doc_id, title, desc, image, deep):
    url = f'{BASE}/{kind}/{doc_id}.html'
    ogtype = 'video.other' if kind == 'v' else 'article'
    return PAGE.format(
        title=html.escape(title), desc=html.escape(desc), url=url,
        image=html.escape(image), ogtype=ogtype, css=CSS,
        deep=html.escape(deep), deep_js=json.dumps(deep, ensure_ascii=False),
    )


def main():
    token = os.environ.get('FIREBASE_ACCESS_TOKEN', '')
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs')
    made = {'v': 0, 'p': 0}
    cards = []
    try:
        cards = get('/shareCards?pageSize=500').get('documents', [])
    except Exception as exc:  # noqa: BLE001 - fall back to the raw collections
        print('shareCards read failed:', exc, file=sys.stderr)
    merged = {}
    for doc in cards:
        merged[doc['name'].split('/')[-1]] = ('card', doc)
    # دايماً بنقرا المحتوى الأصلي كمان (لو فيه توكن أدمن) عشان المحتوى القديم
    # اللي اتupload قبل ما shareCards يتعمل مايفضلش من غير صفحة.
    if token:
        for coll in ('videos', 'photos'):
            try:
                data = get(f'/{coll}?pageSize=300', token)
            except Exception as exc:  # noqa: BLE001
                print(coll, 'read failed:', exc, file=sys.stderr)
                continue
            for doc in data.get('documents', []):
                merged.setdefault(doc['name'].split('/')[-1], ('raw', doc))
    if merged:
        for doc_id, (src, doc) in merged.items():
            doc_id = doc['name'].split('/')[-1]
            f = doc.get('fields', {})
            if src == 'card':
                kind = 'v' if val(f, 'type') == 'video' else 'p'
            else:
                kind = 'v' if doc['name'].split('/')[-2] == 'videos' else 'p'
            raw_title = val(f, 'title').strip()
            if not raw_title:
                # صورة من غير عنوان: بنسميها بتاريخ الرفع بدل الاسم العام،
                # عشان معاينة واتساب تبان زي المحتوى مش زي الأيقونة.
                stamp = val(f, 'createdAt') or val(f, 'updatedAt')
                if stamp:
                    raw_title = ('فيديو ' if kind == 'v' else 'صورة ') + stamp[8:10] + '/' + stamp[5:7]
            fallback = 'فيديو على احتواء' if kind == 'v' else 'صورة على احتواء'
            title = raw_title if ('احتواء' in raw_title or not raw_title) else f'{raw_title} — احتواء'
            title = title or fallback
            raw_desc = val(f, 'description').strip()
            if kind == 'v':
                desc = clean(raw_desc, f'شاهد «{raw_title or "الفيديو"}» جوه تطبيق احتواء — فيديوهات وتمارين واشتراك.')
            else:
                desc = clean(raw_desc, f'شاهد «{raw_title or "الصورة"}» جوه تطبيق احتواء.')
            image = val(f, 'thumb') or f'{THUMBS}/{("p_" if kind == "p" else "")}{doc_id}.jpg'
            deep = f'ehtewa://{"video" if kind == "v" else "photo"}/{doc_id}'
            write(os.path.join(root, kind, f'{doc_id}.html'), render(kind, doc_id, title, desc, image, deep))
            made[kind] += 1
        print('generated from shareCards+collections', made)
        return
    # fallback: read the content collections directly (needs an admin token)
    for kind, coll, fallback in (('v', 'videos', 'فيديو على احتواء'), ('p', 'photos', 'صورة على احتواء')):
        data = get(f'/{coll}?pageSize=300', token)
        for doc in data.get('documents', []):
            doc_id = doc['name'].split('/')[-1]
            f = doc.get('fields', {})
            raw_title = val(f, 'title').strip()
            title = raw_title if ('احتواء' in raw_title or not raw_title) else f'{raw_title} — احتواء'
            title = title or fallback
            desc = clean(val(f, 'description'), 'شاهد المزيد جوه تطبيق احتواء.')
            image = val(f, 'thumb') or f'{THUMBS}/{("p_" if kind == "p" else "")}{doc_id}.jpg'
            deep = f'ehtewa://{"video" if kind == "v" else "photo"}/{doc_id}'
            write(os.path.join(root, kind, f'{doc_id}.html'), render(kind, doc_id, title, desc, image, deep))
            made[kind] += 1
    print('generated from collections', made)


if __name__ == '__main__':
    main()
