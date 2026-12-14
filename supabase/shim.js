// تَذكار على Vercel: ربط الموقع ولوحة الفريق بـ Supabase
(() => {
  const C = window.TAZKAR_CONFIG || {};
  if (window.claude || !C.url || !C.key || !window.supabase) return;
  const sb = window.supabase.createClient(C.url, C.key);
  const TABLES = ['products', 'orders', 'corp', 'settings'];
  const split = p => { const [t, id] = p.split('/'); return {t, id}; };
  const snapDoc = r => ({id: r.id, exists: true, data: () => r.data || {}});
  const fail = e => { const err = new Error((e && e.message) || 'db error'); err.code = 'invalid_argument'; throw err; };

  function listen(table, run) {
    let t = null; const again = () => { clearTimeout(t); t = setTimeout(run, 150); };
    try { sb.channel('tz-' + table + '-' + Math.random().toString(36).slice(2)).on('postgres_changes', {event: '*', schema: 'public', table}, again).subscribe(); } catch (e) {}
    setInterval(run, 60000);
    run();
  }
  const db = {
    collection(t) {
      return {
        onSnapshot(next, err) {
          if (!TABLES.includes(t)) return () => {};
          listen(t, async () => {
            const {data, error} = await sb.from(t).select('id,data');
            if (error) { err && err(error); return; }
            const docs = data.map(snapDoc);
            next({docs, size: docs.length, empty: !docs.length, metadata: {fromCache: false, hasPendingWrites: false}});
          });
          return () => {};
        },
        async add(d) { const {data, error} = await sb.from(t).insert({data: d}).select('id').single(); if (error) fail(error); return {id: data.id}; }
      };
    },
    doc(p) {
      const {t, id} = split(p);
      return {
        onSnapshot(next) {
          listen(t, async () => { const {data} = await sb.from(t).select('id,data').eq('id', id).maybeSingle(); next(data ? snapDoc(data) : {id, exists: false, data: () => undefined}); });
          return () => {};
        },
        async set(d) { const {data: r, error} = await sb.from(t).upsert({id, data: d}).select('id'); if (error || !r || !r.length) fail(error); },
        async update(d) {
          const {data: cur, error: e1} = await sb.from(t).select('data').eq('id', id).single(); if (e1) fail(e1);
          const {data: r, error} = await sb.from(t).update({data: {...cur.data, ...d}}).eq('id', id).select('id'); if (error || !r || !r.length) fail(error);
        },
        async delete() { const {data: r, error} = await sb.from(t).delete().eq('id', id).select('id'); if (error || !r || !r.length) fail(error); }
      };
    }
  };

  let staffP = null;
  const staff = () => staffP || (staffP = (async () => {
    const {data: {session}} = await sb.auth.getSession();
    if (!session) return null;
    const {data} = await sb.from('staff').select('user_id,role,name,email').eq('user_id', session.user.id).maybeSingle();
    return data && data.role !== 'pending' ? {...data, uid: session.user.id} : (data ? {pending: true} : null);
  })());

  const user = {
    async isOwner() { const s = await staff(); return !!s && s.role === 'admin'; },
    async canEdit() { const s = await staff(); return !!s && s.role === 'admin'; },
    async can() { const s = await staff(); return !!s && !s.pending; },
    async id() { const s = await staff(); return s ? s.uid : null; },
    async me() { const s = await staff(); return {id: s ? s.uid : null, name: s ? (s.name || s.email || '') : '', email: s ? s.email : null}; },
    async profiles(ids) {
      const out = {}; ids.forEach(i => out[i] = {id: i, name: ''});
      const {data} = await sb.from('staff').select('user_id,name,email').in('user_id', ids);
      (data || []).forEach(r => out[r.user_id] = {id: r.user_id, name: r.name || (r.email || '').split('@')[0]});
      return out;
    }
  };
  const assets = {
    async upload(file) {
      const ext = (file.name || 'img').split('.').pop().toLowerCase().replace(/[^a-z0-9]/g, '') || 'jpg';
      const path = Date.now() + '-' + Math.random().toString(36).slice(2, 8) + '.' + ext;
      const {error} = await sb.storage.from('products').upload(path, file, {contentType: file.type});
      if (error) fail(error);
      const url = sb.storage.from('products').getPublicUrl(path).data.publicUrl;
      return {id: url, url, sizeBytes: file.size, contentType: file.type};
    }
  };

  window.claude = {
    async use(name) {
      if (name === 'db') return db;
      if (name === 'user') { const s = await staff(); return s && !s.pending ? user : null; }
      if (name === 'assets') return (await user.canEdit()) ? assets : null;
      return null;
    }
  };

  // what the site sends to WhatsApp is also saved for the team
  window.TAZKAR_SITE = {
    async order(d) { try { await sb.from('orders').insert({data: {...d, status: 'new', channel: 'الموقع', created: Date.now()}}); } catch (e) {} },
    async quote(d) { try { await sb.from('corp').insert({data: {...d, stage: 'quote', channel: 'الموقع', created: Date.now()}}); } catch (e) {} },
    async signIn(email, password) { const {error} = await sb.auth.signInWithPassword({email, password}); if (error) throw error; },
    async signOut() { await sb.auth.signOut(); },
    staff,
    async team() { const {data} = await sb.from('staff').select('user_id,email,name,role').order('email'); return data || []; },
    async setRole(uid, role) { const {data: r, error} = await sb.from('staff').update({role}).eq('user_id', uid).select('user_id'); if (error || !r || !r.length) fail(error); },
    async setName(uid, name) { const {error} = await sb.from('staff').update({name}).eq('user_id', uid); if (error) fail(error); }
  };
})();
