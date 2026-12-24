// Supabase Edge Function: signed-url  (بدون أي مكتبات خارجية)
// يرجّع لينك موقّع للفيديو بعد ما يتأكد إن المستخدم مشترك.

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  });
}

function b64url(bytes) {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function b64urlStr(str) {
  return b64url(new TextEncoder().encode(str));
}

async function googleAccessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: 'RS256', typ: 'JWT' };
  const claim = {
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/datastore',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  };
  const unsigned = b64urlStr(JSON.stringify(header)) + '.' + b64urlStr(JSON.stringify(claim));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, '').replace(/\s/g, '');
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    'pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned)),
  );
  const assertion = unsigned + '.' + b64url(sig);
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }).toString(),
  });
  const data = await res.json();
  if (!res.ok) throw new Error('google token failed: ' + JSON.stringify(data));
  return data.access_token;
}

async function hmacSign(secret, message) {
  const key = await crypto.subtle.importKey(
    'raw', new TextEncoder().encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(message));
  return b64url(new Uint8Array(sig));
}

// توقيع لينك التخزين عن طريق API التخزين نفسه (service_role)
async function storageSignedUrl(supabaseUrl, serviceKey, bucket, path, expiresIn) {
  const res = await fetch(supabaseUrl + '/storage/v1/object/sign/' + bucket + '/' + path, {
    method: 'POST',
    headers: {
      'Authorization': 'Bearer ' + serviceKey,
      'apikey': serviceKey,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ expiresIn: expiresIn }),
  });
  const data = await res.json();
  if (!res.ok) throw new Error('sign failed: ' + JSON.stringify(data));
  return supabaseUrl + '/storage/v1' + data.signedURL;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const payload = await req.json();
    const path = payload.path;
    const idToken = payload.idToken;
    const bucket = payload.bucket || 'videos';
    if (!path || !idToken) return json({ error: 'missing path or idToken' }, 400);

    const webKey = Deno.env.get('FIREBASE_WEB_API_KEY');
    const vr = await fetch(
      'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + webKey,
      { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ idToken }) },
    );
    if (!vr.ok) return json({ error: 'bad_token' }, 401);
    const vd = await vr.json();
    const user = vd.users && vd.users[0];
    if (!user || !user.localId) return json({ error: 'bad_token' }, 401);

    const sa = JSON.parse(Deno.env.get('FIREBASE_SA'));
    const access = await googleAccessToken(sa);
    const fr = await fetch(
      'https://firestore.googleapis.com/v1/projects/' + sa.project_id +
        '/databases/(default)/documents/users/' + user.localId,
      { headers: { Authorization: 'Bearer ' + access } },
    );
    const fd = fr.ok ? await fr.json() : {};
    const until = fd && fd.fields && fd.fields.subscriptionEnd && fd.fields.subscriptionEnd.timestampValue;
    const adminEmail = (Deno.env.get('ADMIN_EMAIL') || '').toLowerCase();
    const isAdmin = !!adminEmail && (user.email || '').toLowerCase() === adminEmail;
    const active = isAdmin || (until && new Date(until).getTime() > Date.now());
    if (!active) {
      // الفيديوهات المجانية مفتوحة لأي مستخدم مسجّل، حتى لو مش مشترك.
      const docId = path.split('/').pop().replace(/\.[^.]+$/, '');
      const collection = bucket.startsWith('photos') ? 'photos' : 'videos';
      const vres = await fetch(
        'https://firestore.googleapis.com/v1/projects/' + sa.project_id +
          '/databases/(default)/documents/' + collection + '/' + encodeURIComponent(docId),
        { headers: { Authorization: 'Bearer ' + access } },
      );
      const vd2 = vres.ok ? await vres.json() : {};
      const isFree = vd2 && vd2.fields && vd2.fields.isFree && vd2.fields.isFree.booleanValue === true;
      if (!isFree) return json({ error: 'subscription_required' }, 403);
    }

    const url = await storageSignedUrl(
      Deno.env.get('SUPABASE_URL'),
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY'),
      bucket,
      path,
      payload.expiresIn || 3600,
    );
    return json({ url });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
