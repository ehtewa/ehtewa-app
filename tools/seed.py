import json, urllib.request, urllib.error, datetime

KEY = 'AIzaSyDovLKo3djdRbs963vqKdbj-geRWyzMTrg'
BASE = 'https://firestore.googleapis.com/v1/projects/ehtewa/databases/(default)/documents'


def put(path, fields):
    url = BASE + '/' + path + '?key=' + KEY
    body = json.dumps({'fields': fields}).encode()
    req = urllib.request.Request(url, data=body, method='PATCH',
                                 headers={'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return str(e.code) + ' ' + e.read()[:200].decode('utf-8', 'ignore')


now = datetime.datetime(2026, 12, 22, 15, 0, 0).strftime('%Y-%m-%dT%H:%M:%SZ')

videos = [
    ('v1', 'رقصة النور — الجزء الأول', 'مقطع من أول عرض في احتواء. الرقصة كاملة للمشتركين.', 22, True,
     'https://assets.mixkit.co/videos/33896/33896-thumb-360-0.jpg',
     'https://assets.mixkit.co/videos/33896/33896-360.mp4', 4200, 180),
    ('v2', 'إيقاع الشارع', 'رقصة شارع سريعة على إيقاع الطبول.', 18, True,
     'https://assets.mixkit.co/videos/33899/33899-thumb-720-0.jpg',
     'https://assets.mixkit.co/videos/33899/33899-1080.mp4', 3100, 120),
    ('v3', 'صباح الخير', 'تمرين رقص خفيف للصباح.', 12, True,
     'https://assets.mixkit.co/videos/348/348-thumb-360-0.jpg',
     'https://assets.mixkit.co/videos/348/348-360.mp4', 1800, 64),
    ('v4', 'ليلة القاهرة — عرض كامل', 'العرض الكامل، ٢٢ ثانية من الرقص على نغم القاهرة.', 22, False,
     'https://assets.mixkit.co/videos/33906/33906-thumb-720-0.jpg',
     'https://assets.mixkit.co/videos/33906/33906-1080.mp4', 5100, 240),
    ('v5', 'خطوة واحدة', 'تكنيك الخطوة الواحدة — للمشتركين.', 14, False,
     'https://assets.mixkit.co/videos/344/344-thumb-360-0.jpg',
     'https://assets.mixkit.co/videos/344/344-360.mp4', 2400, 95),
    ('v6', 'إيقاع الحوش', 'مقطع قصير من تمرين الحوش.', 11, False,
     'https://assets.mixkit.co/videos/337/337-thumb-360-3.jpg',
     'https://assets.mixkit.co/videos/337/337-360.mp4', 1500, 40),
]

for vid, title, desc, dur, free, thumb, url, views, likes in videos:
    st = put('videos/' + vid, {
        'title': {'stringValue': title},
        'description': {'stringValue': desc},
        'durationSec': {'integerValue': str(dur)},
        'isFree': {'booleanValue': free},
        'thumb': {'stringValue': thumb},
        'views': {'integerValue': str(views)},
        'likes': {'integerValue': str(likes)},
        'category': {'stringValue': 'dance'},
        'isNew': {'booleanValue': vid in ('v1', 'v4')},
        'createdAt': {'timestampValue': now},
    })
    st2 = put('videoLinks/' + vid, {'url': {'stringValue': url}})
    print('video', vid, st, st2)

photos = [
    ('p1', True, 'https://assets.mixkit.co/videos/337/337-thumb-360-3.jpg'),
    ('p2', True, 'https://assets.mixkit.co/videos/344/344-thumb-360-0.jpg'),
    ('p3', True, 'https://assets.mixkit.co/videos/348/348-thumb-360-0.jpg'),
    ('p4', True, 'https://assets.mixkit.co/videos/33896/33896-thumb-360-0.jpg'),
    ('p5', False, 'https://assets.mixkit.co/videos/33899/33899-thumb-720-0.jpg'),
    ('p6', False, 'https://assets.mixkit.co/videos/33906/33906-thumb-720-0.jpg'),
]
for pid, free, url in photos:
    st = put('photos/' + pid, {'isFree': {'booleanValue': free},
                               'thumb': {'stringValue': url},
                               'createdAt': {'timestampValue': now}})
    st2 = put('photoLinks/' + pid, {'url': {'stringValue': url}})
    print('photo', pid, st, st2)

print('config', put('config/app', {'instapay': {'stringValue': ''},
                                   'whatsapp': {'stringValue': '+201102736412'}}))
