// Supabase Edge Function: share-page
// بترجّع صفحة HTML كاملة بكارت معاينة (OG tags) خاص بكل فيديو،
// عشان واتساب وغيره يورّي عنوان وصورة الفيديو نفسه.

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
};

const APK_URL =
  'https://github.com/solygalal30-pixel/ehtewa-app/releases/download/apk-latest/app-release.apk';

function esc(s: string) {
  return String(s || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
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

async function publishPage(id: string, html: string) {
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const path = 'v/' + id + '.html';
  const res = await fetch(supabaseUrl + '/storage/v1/object/pages/' + path, {
    method: 'POST',
    headers: {
      Authorization: 'Bearer ' + serviceKey,
      apikey: serviceKey,
      'Content-Type': 'text/html; charset=utf-8',
      'x-upsert': 'true',
      'cache-control': 'max-age=60',
    },
    body: html,
  });
  if (!res.ok) {
    const detail = await res.text();
    throw new Error('publish failed: ' + detail);
  }
  return supabaseUrl + '/storage/v1/object/public/pages/' + path;
}

function page(opts: {
  title: string;
  description: string;
  image: string;
  pageUrl: string;
  videoId: string;
  isFree: boolean;
  videoUrl: string;
  views: number;
  missing?: boolean;
}) {
  const title = esc(opts.title);
  const desc = esc(opts.description);
  const img = esc(opts.image);
  const pageUrl = esc(opts.pageUrl);
  const videoId = esc(opts.videoId);

  const player = opts.videoUrl
    ? `<video src="${esc(opts.videoUrl)}" ${opts.image ? `poster="${img}"` : ''} controls playsinline preload="metadata"></video>`
    : `<div class="locked">
         ${opts.image ? `<img class="blur" src="${img}" alt="">` : ''}
         <div class="lockbox">
           <div class="icon">🔒</div>
           <p>الفيديو ده للمشتركين</p>
           <small>اشترك في احتواء وشوف كل الفيديوهات</small>
         </div>
       </div>`;

  return `<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title}</title>
<meta property="og:type" content="video.other">
<meta property="og:site_name" content="احتواء">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${desc}">
<meta property="og:url" content="${pageUrl}">
${opts.image ? `<meta property="og:image" content="${img}">
<meta property="og:image:alt" content="${title}">` : ''}
<meta name="twitter:card" content="${opts.image ? 'summary_large_image' : 'summary'}">
<meta name="twitter:title" content="${title}">
<meta name="twitter:description" content="${desc}">
${opts.image ? `<meta name="twitter:image" content="${img}">` : ''}
<style>
  :root { color-scheme: dark; }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body { margin:0; min-height:100vh; background:#0A0A0C; color:#F7F7F8;
    font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Tahoma,Arial,sans-serif; padding:16px; }
  .wrap { max-width:480px; margin:0 auto; }
  .player { position:relative; width:100%; border-radius:16px; overflow:hidden; background:#141418;
    aspect-ratio:9/16; max-height:62vh; margin:0 auto; }
  .player video, .player img { width:100%; height:100%; object-fit:contain; display:block; background:#000; }
  .locked .blur { filter:blur(18px); transform:scale(1.15); }
  .lockbox { position:absolute; inset:0; display:flex; flex-direction:column; align-items:center;
    justify-content:center; gap:10px; text-align:center; background:rgba(10,10,12,.55); padding:20px; }
  .lockbox .icon { width:54px; height:54px; border-radius:50%; background:#1C1C22;
    display:flex; align-items:center; justify-content:center; font-size:24px; }
  .lockbox p { margin:0; font-size:14px; }
  .lockbox small { color:#8B8B93; font-size:12.5px; }
  h1 { font-size:18px; margin:16px 0 6px; line-height:1.5; }
  .meta { color:#8B8B93; font-size:12.5px; margin:0 0 18px; }
  .btn { display:block; text-align:center; text-decoration:none; padding:15px; border-radius:14px;
    font-size:16px; font-weight:700; margin-bottom:10px; }
  .primary { background:#FF4B2B; color:#fff; }
  .ghost { background:#141418; color:#F7F7F8; border:1px solid #26262C; }
  .muted { color:#8B8B93; font-size:11.5px; text-align:center; margin-top:14px; line-height:1.7; }
</style>
</head>
<body>
<div class="wrap">
  <div class="player">${player}</div>
  <h1>${title}</h1>
  <p class="meta">${opts.views ? `${opts.views} مشاهدة` : ''}${opts.isFree ? ' · مجاني' : ' · للمشتركين'}</p>
  <a class="btn primary" id="openApp" href="intent://video/${videoId}#Intent;scheme=ehtewa;package=com.ehtewa.ehtewa;end">افتح في التطبيق</a>
  <a class="btn ghost" href="${esc(APK_URL)}">نزّل التطبيق (APK)</a>
  <p class="muted">${opts.isFree ? 'الفيديو مجاني — شوفه هنا أو نزّل التطبيق.' : 'نزّل التطبيق واشترك عشان تشوف الفيديو كامل.'}</p>
</div>
<script>
(function(){
  var isAndroid = /Android/i.test(navigator.userAgent);
  var inApp = /(WhatsApp|FBAN|FBAV|Instagram|Line)/i.test(navigator.userAgent);
  if (isAndroid && !inApp) {
    setTimeout(function(){
      var t = Date.now();
      location.href = "intent://video/${videoId}#Intent;scheme=ehtewa;package=com.ehtewa.ehtewa;S.browser_fallback_url=" + encodeURIComponent(location.href) + ";end";
      setTimeout(function(){ if (Date.now() - t < 1500) { /* التطبيق مش متثبت — بنسيب الصفحة */ } }, 1200);
    }, 1200);
  }
})();
</script>
</body>
</html>`;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const url = new URL(req.url);
    const id = (url.searchParams.get('id') || '').trim();
    const publicBase = (Deno.env.get('SUPABASE_URL') || url.origin) + '/functions/v1/share-page';
    const pageUrl = publicBase + '?id=' + encodeURIComponent(id);

    if (!id) {
      return new Response(
        page({ title: 'احتواء', description: 'فيديوهات رقص وجيم', image: '', pageUrl, videoId: '', isFree: false, videoUrl: '', views: 0, missing: true }),
        { status: 200, headers: { ...cors, 'Content-Type': 'text/html; charset=utf-8' } },
      );
    }

    const sa = JSON.parse(Deno.env.get('FIREBASE_SA'));
    const access = await googleAccessToken(sa, 'https://www.googleapis.com/auth/datastore');
    const res = await fetch(
      'https://firestore.googleapis.com/v1/projects/' + sa.project_id +
        '/databases/(default)/documents/videos/' + encodeURIComponent(id),
      { headers: { Authorization: 'Bearer ' + access } },
    );

    if (!res.ok) {
      const html = page({
        title: 'الفيديو مش موجود — احتواء',
        description: 'حمّل تطبيق احتواء وشوف فيديوهات الرقص والجيم',
        image: '',
        pageUrl,
        videoId: '',
        isFree: false,
        videoUrl: '',
        views: 0,
        missing: true,
      });
      return new Response(html, {
        status: 404,
        headers: { ...cors, 'Content-Type': 'text/html; charset=utf-8' },
      });
    }

    const doc = await res.json();
    const f = doc.fields || {};
    const str = (k: string) => (f[k] && f[k].stringValue) || '';
    const bool = (k: string) => !!(f[k] && f[k].booleanValue === true);
    const num = (k: string) => (f[k] && f[k].integerValue ? parseInt(f[k].integerValue, 10) : 0);

    const title = str('title') || 'فيديو من احتواء';
    const description = (str('description') || 'شوف الفيديو على تطبيق احتواء').slice(0, 160);
    const isFree = bool('isFree');
    const storagePath = str('storagePath');
    let videoUrl = '';
    if (isFree && storagePath) {
      try {
        videoUrl = await storageSignedUrl('videos', storagePath, 3600);
      } catch (_) {
        videoUrl = '';
      }
    }

    const html = page({
      title: title + ' — احتواء',
      description,
      image: str('thumb'),
      pageUrl,
      videoId: id,
      isFree,
      videoUrl,
      views: num('views'),
    });

    // Supabase بيرجّع content-type نصي دايمًا، فبننشر الصفحة كملف HTML في باكِت عام
    // ونعمل تحويل ليه — كده واتساب والمتصفحات بيقرّوا الكارت صح.
    let publicUrl = '';
    try {
      publicUrl = await publishPage(id, html);
    } catch (_) {
      publicUrl = '';
    }
    if (publicUrl) {
      const h = new Headers();
      Object.entries(cors).forEach(([k, v]) => h.set(k, v as string));
      h.set('Location', publicUrl);
      h.set('X-Page-Url', publicUrl);
      h.set('Cache-Control', 'no-cache');
      return new Response(null, { status: 302, headers: h });
    }
    const h2 = new Headers();
    Object.entries(cors).forEach(([k, v]) => h2.set(k, v as string));
    h2.set('Content-Type', 'text/html; charset=utf-8');
    return new Response(html, { status: 200, headers: h2 });
  } catch (e) {
    return new Response('خطأ: ' + esc(String(e)), {
      status: 500,
      headers: { ...cors, 'Content-Type': 'text/html; charset=utf-8' },
    });
  }
});
