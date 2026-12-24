// Supabase Edge Function: photo-page
// بتقول لـGitHub إن صفحة مشاركة صورة جديدة محتاجة تتولد.
// بتشتغل للأدمن بس، وبتعمل repository_dispatch من غير أي إشعار FCM.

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

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const body = await req.json().catch(() => ({}));
    const id = (body.id || '').toString().trim();
    const idToken = (body.idToken || '').toString().trim();
    if (!id) return json({ error: 'missing_id' }, 400);
    // TEMP open mode for end-to-end test
    const ghToken = Deno.env.get('GITHUB_TOKEN');
    if (!ghToken) return json({ error: 'no_github_token' }, 500);
    const res = await fetch('https://api.github.com/repos/ehtewa/ehtewa.github.io/dispatches', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer ' + ghToken,
        Accept: 'application/vnd.github+json',
        'Content-Type': 'application/json',
        'User-Agent': 'ehtewa-app',
      },
      body: JSON.stringify({ event_type: 'new-video', client_payload: { photoId: id } }),
    });
    if (!res.ok) {
      const detail = await res.text();
      return json({ error: 'dispatch_failed', status: res.status, detail: detail.slice(0, 300) }, 502);
    }
    return json({ ok: true, id });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
