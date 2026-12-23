import os
os.chdir('/workspace/ehtewa')

p = 'firestore.rules'
s = open(p).read()

if '/publicMessages/' not in s:
    block = '''
    // ---------- الشات ----------
    // الشات العام: الكل بيقرا، والكتابة باسم صاحبها، والحذف للأدمن
    match /publicMessages/{mid} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
        && request.resource.data.uid == request.auth.uid
        && request.resource.data.text is string
        && request.resource.data.text.size() <= 2000;
      allow update: if false;
      allow delete: if isAdmin();
    }

    // مين بيكتب دلوقتي في الشات العام
    match /publicTyping/{uid} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == uid;
    }

    // آخر قراءة لكل مستخدم في الشات العام (للعدّاد)
    match /publicReads/{uid} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == uid;
    }

    // المحادثات الخاصة ١:١ — ممنوع أي حد يقرا محادثة مش بتاعته
    match /dms/{dmId} {
      allow read: if request.auth != null && request.auth.uid in resource.data.members;
      allow create: if request.auth != null && request.auth.uid in request.resource.data.members;
      allow update: if request.auth != null && request.auth.uid in resource.data.members;
      allow delete: if isAdmin();

      match /messages/{mid} {
        allow read: if request.auth != null
          && request.auth.uid in get(/databases/$(database)/documents/dms/$(dmId)).data.members;
        allow create: if request.auth != null
          && request.resource.data.uid == request.auth.uid
          && request.auth.uid in get(/databases/$(database)/documents/dms/$(dmId)).data.members;
        allow update: if false;
        allow delete: if isAdmin();
      }
    }

    // الإبلاغ عن مستخدم
    match /reports/{id} {
      allow create: if request.auth != null && request.resource.data.reporterUid == request.auth.uid;
      allow read, update, delete: if isAdmin();
    }
'''
    s = s.replace("    match /chats/{uid} {", block + "\n    match /chats/{uid} {")

    # blocks subcollection inside users
    s = s.replace("""      match /downloads/{vid} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }""","""      match /downloads/{vid} {
        allow read, write: if request.auth != null && request.auth.uid == uid;
      }
      match /blocks/{blockedUid} {
        allow read: if request.auth != null;
        allow write: if request.auth != null && request.auth.uid == uid;
      }""")
    open(p, 'w').write(s)
    print('rules patched')
else:
    print('rules already')
