// Supabase Edge Function: notify-chat
// بتعمل إشعار فوري لمستخدم معيّن لما توصله رسالة (خاصة أو من الإدارة).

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
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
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

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const p = await req.json();
    const idToken = p.idToken;
    const toUid = (p.toUid || '').toString();
    const body = (p.body || 'رسالة جديدة').toString().slice(0, 120);
    const kind = (p.kind || 'dm').toString();
    if (!idToken || !toUid) return json({ error: 'missing_fields' }, 400);

    // نتأكد إن اللي بيبعت مستخدم حقيقي
    const webKey = Deno.env.get('FIREBASE_WEB_API_KEY');
    const vr = await fetch(
      'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + webKey,
      { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ idToken }) },
    );
    if (!vr.ok) return json({ error: 'bad_token' }, 401);
    const vd = await vr.json();
    const user = vd.users && vd.users[0];
    if (!user) return json({ error: 'bad_token' }, 401);
    if (user.localId === toUid) return json({ ok: true, skipped: 'self' });

    const sa = JSON.parse(Deno.env.get('FIREBASE_SA'));
    const access = await googleAccessToken(sa);
    const send = await fetch(
      'https://fcm.googleapis.com/v1/projects/' + sa.project_id + '/messages:send',
      {
        method: 'POST',
        headers: { Authorization: 'Bearer ' + access, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          message: {
            topic: 'user_' + toUid,
            notification: { title: kind === 'admin' ? 'احتواء' : 'رسالة جديدة', body },
            data: { type: 'chat', kind },
            android: { priority: 'high', notification: { channel_id: 'ehtewa_chat' } },
          },
        }),
      },
    );
    const sd = await send.json();
    if (!send.ok) return json({ error: 'fcm_failed', detail: sd }, 502);
    return json({ ok: true });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
