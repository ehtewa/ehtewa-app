import os
os.chdir('/workspace/ehtewa')

# rules: referrals
p = 'firestore.rules'
s = open(p).read()
if '/referrals/' not in s:
    s = s.replace("""    match /config/{id} {""",
"""    // أكواد الدعوة الشخصية: كل مستخدم بيسجّل كوده مرة واحدة وبيشاركه
    match /referrals/{code} {
      allow read: if request.auth != null;
      allow create: if request.auth != null && request.resource.data.ownerUid == request.auth.uid;
      allow update: if request.auth != null && resource.data.ownerUid == request.auth.uid;
    }

    match /config/{id} {""")
    open(p, 'w').write(s)
    print('rules ok')

# redeem-invite: support referral codes
p = 'supabase/functions/redeem-invite/index.ts'
s = open(p).read()
if 'referrals' not in s:
    old = """    const ir = await fetch(base + '/invites/' + encodeURIComponent(code), {
      headers: { Authorization: 'Bearer ' + access },
    });
    if (!ir.ok) return json({ error: 'invalid_code' }, 400);"""
    new = """    // الأول: أكواد الأدمن، وبعدها: كود دعوة شخصي لمستخدم
    let refOwner = '';
    let ir = await fetch(base + '/invites/' + encodeURIComponent(code), {
      headers: { Authorization: 'Bearer ' + access },
    });
    if (!ir.ok) {
      const rr = await fetch(base + '/referrals/' + encodeURIComponent(code), {
        headers: { Authorization: 'Bearer ' + access },
      });
      if (!rr.ok) return json({ error: 'invalid_code' }, 400);
      const rd = await rr.json();
      refOwner = (rd.fields && rd.fields.ownerUid && rd.fields.ownerUid.stringValue) || '';
      if (!refOwner || refOwner === user.localId) return json({ error: 'invalid_code' }, 400);
      const refDays = rd.fields && rd.fields.days && rd.fields.days.integerValue
        ? parseInt(rd.fields.days.integerValue, 10) : 3;
      const uses = rd.fields && rd.fields.uses && rd.fields.uses.integerValue
        ? parseInt(rd.fields.uses.integerValue, 10) : 0;
      // بنحدّث عدد مرات الاستخدام
      await fetch(base + '/referrals/' + encodeURIComponent(code) +
        '?updateMask.fieldPaths=uses', {
        method: 'PATCH',
        headers: { Authorization: 'Bearer ' + access, 'Content-Type': 'application/json' },
        body: JSON.stringify({ fields: { uses: { integerValue: String(uses + 1) } } }),
      });
      const granted = await grantDays(base, access, user.localId, refDays);
      if (!granted.ok) return json({ error: 'update_failed' }, 500);
      // صاحب الكود بياخد نفس عدد الأيام
      await grantDays(base, access, refOwner, refDays);
      return json({ ok: true, days: refDays, referral: true, subscriptionEnd: granted.end });
    }"""
    assert old in s
    s = s.replace(old, new)

    helper = """
async function grantDays(base: string, access: string, uid: string, days: number) {
  const ur = await fetch(base + '/users/' + uid, { headers: { Authorization: 'Bearer ' + access } });
  const ud = ur.ok ? await ur.json() : {};
  const until = ud && ud.fields && ud.fields.subscriptionEnd && ud.fields.subscriptionEnd.timestampValue;
  const now = Date.now();
  const current = until ? new Date(until).getTime() : 0;
  const start = current > now ? current : now;
  const end = new Date(start + days * 24 * 3600 * 1000);
  const wr = await fetch(base + '/users/' + uid + '?updateMask.fieldPaths=subscriptionEnd', {
    method: 'PATCH',
    headers: { Authorization: 'Bearer ' + access, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: { subscriptionEnd: { timestampValue: end.toISOString() } } }),
  });
  return { ok: wr.ok, end: end.toISOString() };
}

Deno.serve("""
    s = s.replace('\nDeno.serve(', helper, 1)
    open(p, 'w').write(s)
    print('redeem function ok')
