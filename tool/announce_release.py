#!/usr/bin/env python3
"""إشعار لكل المستخدمين المسجّلين إن فيه نسخة جديدة.

بيقرا version.json المنشور ويكتب مستند في مجموعة notifications بـtoUid='*'
(التطبيق بيعرض لكل مستخدم إشعاراته + إشعارات '*')، فالإشعار بيوصل جوه التطبيق
على طول، وحتى للي مش فاتح التطبيق لما يفتحه.

الاستخدام: FIREBASE_ACCESS_TOKEN=... python3 tool/announce_release.py [--dry-run]
"""
import datetime
import json
import os
import sys
import urllib.request

PROJECT = 'ehtewa'
FS = f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'
TOKEN = os.environ.get('FIREBASE_ACCESS_TOKEN', '')


def main():
    dry = '--dry-run' in sys.argv
    with urllib.request.urlopen('https://ehtewa.github.io/ehtewa-app/version.json', timeout=30) as r:
        v = json.load(r)
    ver = f"{v.get('versionName')} ({v.get('versionCode')})"
    text = f'نسخة جديدة من احتواء {ver} — اضغط هنا للتحديث'
    doc = {
        'fields': {
            'toUid': {'stringValue': '*'},
            'type': {'stringValue': 'video'},
            'fromUid': {'stringValue': 'system'},
            'fromName': {'stringValue': 'احتواء'},
            'text': {'stringValue': text},
            'targetType': {'stringValue': 'none'},
            'targetId': {'stringValue': ''},
            'targetTitle': {'stringValue': f'تحديث {ver}'},
            'read': {'booleanValue': False},
            'createdAt': {'timestampValue': datetime.datetime.now(datetime.timezone.utc).isoformat()},
        }
    }
    if dry:
        print('DRY:', text)
        return 0
    if not TOKEN:
        print('محتاج FIREBASE_ACCESS_TOKEN')
        return 1
    body = json.dumps(doc).encode()
    req = urllib.request.Request(f'{FS}/notifications', data=body, method='POST')
    req.add_header('Authorization', 'Bearer ' + TOKEN)
    req.add_header('Content-Type', 'application/json')
    with urllib.request.urlopen(req, timeout=30) as r:
        print('أُرسل الإشعار:', text, '->', json.load(r).get('name', ''))
    return 0


if __name__ == '__main__':
    sys.exit(main())
