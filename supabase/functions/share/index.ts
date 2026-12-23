// Supabase Edge Function: share
// بيرجّع بيانات فيديو لصفحة المشاركة العامة: العنوان، الصورة المغبشة،
// ولينك الفيديو بس لو الفيديو مجاني. المدفوع بيرجّع رسالة إنه للمشتركين.

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'public, max-age=60' },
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

async function googleAccessToken(sa: any, scope: string) {
  const now = Math.floor(Date.now() / 1000);
  const unsigned =
    b64urlStr(JSON.stringify({ alg: 'RS256', typ: 'JWT' })) +
    '.' +
    b64urlStr(JSON.stringify({
      iss: sa.client_email,
      scope,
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

async function storageSignedUrl(bucket: string, path: string, expiresIn: number) {
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const res = await fetch(supabaseUrl + '/storage/v1/object/sign/' + bucket + '/' + path, {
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
    const url = new URL(req.url);
    let id = url.searchParams.get('id') || '';
    if (!id && req.method === 'POST') {
      const body = await req.json().catch(() => ({}));
      id = (body.id || '').toString();
    }
    if (!id) return json({ error: 'missing_id' }, 400);
    const kind = (url.searchParams.get('kind') || 'video').toLowerCase();
    const collection = kind === 'photo' ? 'photos' : 'videos';
    const bucket = kind === 'photo' ? 'photos' : 'videos';

    const sa = JSON.parse(Deno.env.get('FIREBASE_SA'));
    const access = await googleAccessToken(sa, 'https://www.googleapis.com/auth/datastore');
    const res = await fetch(
      'https://firestore.googleapis.com/v1/projects/' + sa.project_id +
        '/databases/(default)/documents/' + collection + '/' + encodeURIComponent(id),
      { headers: { Authorization: 'Bearer ' + access } },
    );
    if (!res.ok) return json({ error: 'not_found' }, 404);
    const doc = await res.json();
    const f = doc.fields || {};
    const str = (k: string) => (f[k] && f[k].stringValue) || '';
    const bool = (k: string) => !!(f[k] && f[k].booleanValue === true);
    const num = (k: string) => (f[k] && f[k].integerValue ? parseInt(f[k].integerValue, 10) : 0);

    const isFree = bool('isFree');
    const storagePath = str('storagePath');
    let videoUrl = '';
    if (isFree && storagePath) {
      try {
        videoUrl = await storageSignedUrl(bucket, storagePath, 3600);
      } catch (_) {
        videoUrl = '';
      }
    }

    return json({
      id,
      title: str('title') || (kind === 'photo' ? 'صورة من احتواء' : 'فيديو من احتواء'),
      description: str('description'),
      thumb: str('thumb'),
      isFree,
      durationSec: num('durationSec'),
      views: num('views'),
      videoUrl,
    });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
