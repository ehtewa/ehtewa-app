// Supabase Edge Function: redeem-invite
// المستخدم بيدخل كود الدعوة، والدالة بتزوّد اشتراكه على السيرفر (مش من التطبيق).

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  });
}

function b64url(bytes: Uint8Array) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function b64urlStr(str: string) {
  return b64url(new TextEncoder().encode(str));
}

async function googleAccessToken(sa: any) {
  const now = Math.floor(Date.now() / 1000);
  const unsigned =
    b64urlStr(JSON.stringify({ alg: 'RS256', typ: 'JWT' })) +
    '.' +
    b64urlStr(JSON.stringify({
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/datastore',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    'pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned)),
  );
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: unsigned + '.' + b64url(sig),
    }).toString(),
  });
  const data = await res.json();
  if (!res.ok) throw new Error('google token failed: ' + JSON.stringify(data));
  return data.access_token as string;
}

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

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const payload = await req.json();
    const idToken = payload.idToken;
    const code = (payload.code || '').toString().trim().toUpperCase();
    if (!idToken || !code) return json({ error: 'missing_fields' }, 400);

    const webKey = Deno.env.get('FIREBASE_WEB_API_KEY');
    const vr = await fetch(
      'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + webKey,
      { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ idToken }) },
    );
    if (!vr.ok) return json({ error: 'bad_token' }, 401);
    const vd = await vr.json();
    const user = vd.users && vd.users[0];
    if (!user) return json({ error: 'bad_token' }, 401);

    const sa = JSON.parse(Deno.env.get('FIREBASE_SA'));
    const access = await googleAccessToken(sa);
    const base =
      'https://firestore.googleapis.com/v1/projects/' + sa.project_id +
      '/databases/(default)/documents';

    // الأول: أكواد الأدمن، وبعدها: كود دعوة شخصي لمستخدم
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
    }
    const invite = await ir.json();
    const fields = invite.fields || {};
    if (fields.used && fields.used.booleanValue === true) return json({ error: 'used_code' }, 400);
    const days = fields.days && fields.days.integerValue ? parseInt(fields.days.integerValue, 10) : 7;

    // نعلّم الكود مستخدم بشرط إنه ما اتغيرش من وقت ما قريناه (منع الاستخدام مرتين).
    const updateTime = invite.updateTime;
    const mark = await fetch(
      base + '/invites/' + encodeURIComponent(code) + '?currentDocument.updateTime=' + encodeURIComponent(updateTime),
      {
        method: 'PATCH',
        headers: { Authorization: 'Bearer ' + access, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          fields: {
            used: { booleanValue: true },
            usedBy: { stringValue: user.localId },
            usedAt: { timestampValue: new Date().toISOString() },
          },
        }),
      },
    );
    if (!mark.ok) return json({ error: 'used_code' }, 400);

    const ur = await fetch(base + '/users/' + user.localId, {
      headers: { Authorization: 'Bearer ' + access },
    });
    const ud = ur.ok ? await ur.json() : {};
    const until =
      ud && ud.fields && ud.fields.subscriptionEnd && ud.fields.subscriptionEnd.timestampValue;
    const now = Date.now();
    const current = until ? new Date(until).getTime() : 0;
    const start = current > now ? current : now;
    const end = new Date(start + days * 24 * 3600 * 1000);

    const wr = await fetch(
      base + '/users/' + user.localId + '?updateMask.fieldPaths=subscriptionEnd',
      {
        method: 'PATCH',
        headers: { Authorization: 'Bearer ' + access, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          fields: { subscriptionEnd: { timestampValue: end.toISOString() } },
        }),
      },
    );
    if (!wr.ok) return json({ error: 'update_failed', detail: await wr.text() }, 500);

    return json({ ok: true, days, subscriptionEnd: end.toISOString() });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
