// Supabase Edge Function: chat-media-sign
// بترجّع لينك موقّع لملف في الشات — بس للمشاركين في المحادثة (أو أي مستخدم مسجّل في الشات العام).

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

async function storageSignedUrl(path: string, expiresIn: number) {
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const res = await fetch(supabaseUrl + '/storage/v1/object/sign/chat_media/' + path, {
    method: 'POST',
    headers: {
      Authorization: 'Bearer ' + serviceKey,
      apikey: serviceKey,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ expiresIn }),
  });
  const data = await res.json();
  if (!res.ok) throw new Error('sign failed: ' + JSON.stringify(data));
  return supabaseUrl + '/storage/v1' + data.signedURL;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const p = await req.json();
    const idToken = p.idToken;
    const path = (p.path || '').toString();
    const dmId = (p.dmId || '').toString();
    if (!idToken || !path) return json({ error: 'missing_fields' }, 400);

    const webKey = Deno.env.get('FIREBASE_WEB_API_KEY');
    const vr = await fetch(
      'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + webKey,
      { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ idToken }) },
    );
    if (!vr.ok) return json({ error: 'bad_token' }, 401);
    const vd = await vr.json();
    const user = vd.users && vd.users[0];
    if (!user) return json({ error: 'bad_token' }, 401);

    // لو الملف في محادثة خاصة: لازم المستخدم يكون عضو فيها
    if (dmId) {
      const sa = JSON.parse(Deno.env.get('FIREBASE_SA'));
      const access = await googleAccessToken(sa);
      const dr = await fetch(
        'https://firestore.googleapis.com/v1/projects/' + sa.project_id +
          '/databases/(default)/documents/dms/' + encodeURIComponent(dmId),
        { headers: { Authorization: 'Bearer ' + access } },
      );
      if (!dr.ok) return json({ error: 'not_member' }, 403);
      const dd = await dr.json();
      const members = (dd.fields && dd.fields.members && dd.fields.members.arrayValue &&
        dd.fields.members.arrayValue.values) || [];
      const isMember = members.some((m: any) => m.stringValue === user.localId);
      if (!isMember) return json({ error: 'not_member' }, 403);
    }

    const url = await storageSignedUrl(path, p.expiresIn || 3600);
    return json({ url });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
