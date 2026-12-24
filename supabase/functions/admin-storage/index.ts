// Supabase Edge Function: admin-storage
// حذف ملف من التخزين — للأدمن بس.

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
    const payload = await req.json();
    const idToken = payload.idToken;
    const bucket = (payload.bucket || 'videos').toString();
    const path = (payload.path || '').toString();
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
    const adminEmail = (Deno.env.get('ADMIN_EMAIL') || '').toLowerCase();
    if (!adminEmail || (user.email || '').toLowerCase() !== adminEmail) {
      return json({ error: 'not_admin' }, 403);
    }

    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    const url = Deno.env.get('SUPABASE_URL') + '/storage/v1/object/' + bucket + '/' + path;
    const del = await fetch(url, {
      method: 'DELETE',
      headers: { Authorization: 'Bearer ' + serviceKey, apikey: serviceKey },
    });
    if (!del.ok && del.status !== 404) {
      return json({ error: 'delete_failed', detail: await del.text() }, 502);
    }
    return json({ ok: true });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
