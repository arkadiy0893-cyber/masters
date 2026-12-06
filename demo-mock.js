/* Демо-режим: вместо настоящей базы — примерные данные в памяти телефона. Всё сбрасывается при перезагрузке. */
(function(){
const now = Date.now(), iso = m => new Date(now + m*60000).toISOString();
let seq = 100;
const DB = {
  profiles: [
    {id:'c',display_name:'Андрей (клиент)',city:'Тверь',is_master:false,created_at:iso(-900)},
    {id:'e',category:'beauty',display_name:'Наталья Чернышёва',city:'Тверь',phone:'+7 900 000-00-00',is_master:true,theme:'warm',specialty:'Массаж',rating:4.2,show_prices:true,design:{services:'board'},bio:'Классический и расслабляющий массаж. 12 лет практики, работаю в уютном кабинете в центре Твери. Подберу технику под ваши задачи.',created_at:iso(-800)},
    {id:'o',category:'beauty',display_name:'Ольга К.',city:'Тверь',is_master:true,theme:'night',specialty:'Массаж тела',design:{shape:'sharp',glass:'tint',pos:'top',services:'board'},slides:[{type:'main'},{type:'text',title:'Почему антицеллюлитный массаж работает',body:'Разогревает ткани и ускоряет лимфоток, поэтому уходит отёчность и кожа становится ровнее.\n\nКурс — 10 сеансов через день. Результат заметен уже после 4–5 процедур.\n\nПротивопоказания: варикоз, болезни кожи, беременность. Если сомневаетесь, задайте вопрос через «Консультацию».'},{type:'prices'},{type:'works'}],rating:0.5,promoted_until:iso(60*24*7),bio:'Антицеллюлитный и спортивный массаж.',created_at:iso(-700)},
    {id:'s',category:'repair',display_name:'Ремонт Профи',city:'Тверь',is_master:true,theme:'minimal',specialty:'Ремонт квартир',rating:3.6,bio:'Косметический и капитальный ремонт под ключ.',created_at:iso(-600)},
    {id:'a',category:'beauty',display_name:'Студия Аврора',city:'Тверь',is_master:true,theme:'rose',specialty:'Маникюр и брови',rating:null,promoted_until:iso(60*24*3),bio:'Новая студия. Маникюр, педикюр, оформление бровей.',created_at:iso(-500)},
    {id:'k',category:'beauty',display_name:'Кира Н.',city:'Тверь',is_master:true,theme:'night',specialty:'Массаж лица',rating:1.2,created_at:iso(-400)},
    {id:'m',category:'beauty',display_name:'Марина Белова',city:'Тверь',is_master:true,theme:'fresh',specialty:'Косметология, уход за лицом',design:{shape:'round',glass:'light',pos:'center'},rating:2.8,bio:'Чистки, пилинги и уходовые процедуры для любого типа кожи. Работаю на профессиональной косметике.',created_at:iso(-300)},
    {id:'l',category:'beauty',display_name:'Lumi — косметика',city:'Тверь',is_master:true,theme:'rose',specialty:'Магазин косметики',rating:3.9,show_prices:true,bio:'Профессиональная уходовая косметика и всё для мастеров красоты. Доставка по Твери.',slides:[{type:'main'},{type:'prices',title:'Каталог'},{type:'works',title:'Витрина'}],created_at:iso(-250)},
    {id:'g',category:'auto',display_name:'Гараж 77',city:'Тверь',is_master:true,theme:'night',specialty:'Автосервис',rating:3.1,promoted_until:iso(60*24*5),bio:'Ремонт и обслуживание любых марок.',created_at:iso(-200)},
    {id:'t',category:'edu',display_name:'Анна, английский',city:'Тверь',is_master:true,theme:'fresh',specialty:'Репетитор английского',rating:4.5,bio:'Готовлю к ЕГЭ и IELTS, разговорный английский для взрослых.',created_at:iso(-150)},
    {id:'h',category:'repair',display_name:'Мастер на час',city:'Тверь',is_master:true,theme:'minimal',specialty:'Мелкий ремонт по дому',rating:2.2,created_at:iso(-120)},
  ],
  services: [
    {id:20,master_id:'l',title:'Сыворотки и кремы',price:1200},{id:21,master_id:'l',title:'Наборы для мастеров',price:5400},
    {id:22,master_id:'g',title:'Замена масла',price:2500,duration_min:40},{id:23,master_id:'t',title:'Урок 60 минут',price:2000,duration_min:60},
    {id:24,master_id:'h',title:'Повесить полку или карниз',price:1500,duration_min:60},
    {id:1,master_id:'e',title:'Классический массаж спины',price:2500,duration_min:60},
    {id:2,master_id:'e',title:'Массаж лица',price:1800,duration_min:40},
    {id:9,master_id:'e',title:'Массаж шейно-воротниковой зоны',price:1500,duration_min:30},
    {id:30,master_id:'e',title:'Массаж ног',price:1600,duration_min:40},{id:31,master_id:'e',title:'Массаж рук',price:1200,duration_min:30},{id:32,master_id:'e',title:'Расслабляющий массаж',price:2800,duration_min:60},{id:33,master_id:'e',title:'Лимфодренажный массаж',price:3000,duration_min:60},{id:34,master_id:'e',title:'Массаж головы',price:1100,duration_min:30},{id:35,master_id:'e',title:'Спортивный массаж',price:3200,duration_min:60},{id:36,master_id:'e',title:'Детский массаж',price:1500,duration_min:30},{id:37,master_id:'e',title:'Массаж горячими камнями',price:3500,duration_min:75},{id:38,master_id:'e',title:'Медовый массаж',price:2600,duration_min:45},{id:39,master_id:'e',title:'Курс 10 сеансов спины',price:22000,duration_min:60},
    {id:3,master_id:'o',title:'Антицеллюлитный массаж',price:3000,duration_min:60},
    {id:4,master_id:'m',title:'Уходовая чистка лица',price:3500,duration_min:90},
    {id:5,master_id:'m',title:'Пилинг',price:2800,duration_min:45},
    {id:6,master_id:'s',title:'Косметический ремонт',price:45000},
    {id:7,master_id:'a',title:'Маникюр с покрытием',price:2200,duration_min:90},
    {id:8,master_id:'k',title:'Буккальный массаж',price:3200,duration_min:50},
  ],
  orders: [
    {id:1,client_id:'c',master_id:'e',service_id:1,status:'confirmed',scheduled_at:iso(60*24*2),note:'Можно вечером после 18:00?',created_at:iso(-120)},
  ],
  messages: [
    {id:1,order_id:1,sender_id:'c',body:'Здравствуйте! Записался на четверг.',created_at:iso(-90)},
    {id:2,order_id:1,sender_id:'e',body:'Добрый вечер, подтвердила. Жду вас в 18:30.',created_at:iso(-60)},
  ],
  works: [],
  listings: [],
  ads: [],
  contacts: [],
  trusted_clients: [],
  chat_reads: [],
  reviews: [],
  accounts: [],
  stories: [
    {id:501,master_id:'o',image_url:'room:o-st1',caption:'Свободные окна на пятницу: 12:00 и 18:00',created_at:iso(-300)},
    {id:502,master_id:'o',image_url:'gen:o-st2',caption:'Новые масла для антицеллюлитного массажа',created_at:iso(-120)},
    {id:503,master_id:'o',image_url:'room:o-st3',caption:null,created_at:iso(-30)},
    {id:504,master_id:'e',image_url:'room:e-st1',caption:'Подарочные сертификаты к Новому году',created_at:iso(-200)},
  ],
};
for (const p of DB.profiles) if (p.is_master) for (let i=0;i<6;i++) DB.works.push({id:++seq,master_id:p.id,image_url:'gen:'+p.id+'w'+i,created_at:iso(-i)});

const pick = (o, ks) => o && Object.fromEntries(ks.map(k => [k, o[k]]));
const prof = id => DB.profiles.find(p => p.id === id);
function expand(t, row){
  if (t === 'profiles') return {...row, services: DB.services.filter(s => s.master_id === row.id)};
  if (t === 'orders') return {...row,
    client: pick(prof(row.client_id), ['id','display_name','cover_url','avatar_url','design','theme']),
    master: pick(prof(row.master_id), ['id','display_name','cover_url','avatar_url','design','theme']),
    service: pick(DB.services.find(s => s.id === row.service_id), ['title','price'])};
  if (t === 'accounts') return {id: row.id, email: row.email};
  if (t === 'listings') { const o = prof(row.owner_id); return {...row, owner: o ? expand('profiles', o) : null}; }
  return {...row};
}

/* ===== Сохранение изменений =====
   Примерные данные выше — исходное состояние. Всё, что люди меняют, сохраняется поверх него:
   в онлайн-версии — в общей базе страницы (видно всем, кто открывает ссылку),
   иначе — в памяти этого браузера. */
seq = Math.max(seq, Date.now());
const LSK = 'mr_demo_v2', SESS = 'mr_session';
const lsGet = k => { try { return localStorage.getItem(k); } catch(e){ return null; } };
const lsSet = (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch(e){} };
let remote = null, assets = null;                // общая база и хранилище фото, если страница их получила
const local = (() => { try { return JSON.parse(lsGet(LSK) || '{}') || {}; } catch(e){ return {}; } })();
const keyOf = (t, id) => t + '~' + String(id).replace(/[^A-Za-z0-9_.:@+-]/g, '_');
const LDEL = new Set();   // удалённые «стартовые» объявления, чтобы не появлялись снова
function seedListings(){
  for (const p of DB.profiles) if (p.is_master && !DB.listings.some(l => l.owner_id === p.id) && !LDEL.has('L-' + p.id))
    DB.listings.push({id:'L-' + p.id, owner_id:p.id, title:p.specialty || 'Мастер', photo_url:p.avatar_url || null, category:p.category, sub:(p.design && p.design.sub) || null, tags:(p.design && p.design.tags) || [], rating:p.rating ?? null, created_at:p.created_at});
}
let adsSeeded = false;
function seedAds(){ if (adsSeeded) return; adsSeeded = true; seedListings();
  for (const p of DB.profiles) if (p.promoted_until && new Date(p.promoted_until) > new Date() && !DB.ads.some(a => a.listing_id === 'L-' + p.id))
    DB.ads.push({id:'A-' + p.id, listing_id:'L-' + p.id, owner_id:p.id, zone:'city', city:p.city, paid_at:new Date(Date.now() - 3600e3 * 30).toISOString(), until:p.promoted_until}); }
function applyOv(ov){                              // ov: {t, row} или {t, id, del:true}
  if (ov.t === 'listings' && ov.del) LDEL.add(String(ov.id));
  const tbl = DB[ov.t]; if (!tbl) return;
  const id = ov.del ? ov.id : ov.row.id, i = tbl.findIndex(r => String(r.id) === String(id));
  if (ov.del) { if (i >= 0) tbl.splice(i, 1); }
  else if (i >= 0) tbl[i] = ov.row; else tbl.push(ov.row);
  if (!ov.del && typeof ov.row.id === 'number') seq = Math.max(seq, ov.row.id);
}
Object.values(local).forEach(applyOv);
const chains = {};
function persist(t, row, del){
  const ov = del ? {t, id: row.id, del: true} : {t, row: JSON.parse(JSON.stringify(row))}, k = keyOf(t, row.id);
  const toLocal = () => { local[k] = ov; lsSet(LSK, JSON.stringify(local)); };
  if (!remote) return toLocal();
  chains[k] = (chains[k] || Promise.resolve()).then(() => remote.collection('rows').doc(k).set(ov)).catch(toLocal);
}
const ready = new Promise(done => {
  const t = setTimeout(done, 6000);
  if (!window.claude || !window.claude.use) { clearTimeout(t); return done(); }
  (async () => {
    try {
      remote = await window.claude.use('db');
      if (remote) {
        const snap = await remote.collection('rows').get();
        snap.docs.forEach(d => { const v = d.data(); if (v && v.t) applyOv(v); });
        Object.values(local).forEach(applyOv);   // своё, что не удалось сохранить на сервере, — поверх
      }
    } catch(e){ remote = null; }
    try { assets = await window.claude.use('assets'); } catch(e){ assets = null; }
    clearTimeout(t); done();
  })();
});
window.__demoStore = () => remote ? 'общая база' : 'этот браузер';

const listeners = [];
function q(t){
  let op = 'select', payload = null, single = false, f = {}, ord = null, gts = [], ins = [];
  const b = {
    select(){ return b }, single(){ single = true; return b },
    order(k, o){ ord = [k, o?.ascending !== false]; return b },
    eq(k, v){ f[k] = v; return b },
    gt(k, v){ gts.push([k, v]); return b },
    gte(k, v){ gts.push([k, v, 'gte']); return b }, lt(k, v){ gts.push([k, v, 'lt']); return b }, limit(){ return b }, in(k, v){ ins.push([k, v.map(String)]); return b },
    insert(o){ op = 'insert'; payload = o; return b },
    update(o){ op = 'update'; payload = o; return b },
    delete(){ op = 'delete'; return b },
    then(res, rej){
      const me = window.__ME, tbl = DB[t];
      if (t === 'listings') seedListings();
      if (t === 'ads') seedAds();
      const match = r => Object.entries(f).every(([k,v]) => String(r[k]) === String(v)) && ins.every(([k,v]) => v.includes(String(r[k]))) && gts.every(([k,v,m]) => m === 'gte' ? r[k] >= v : m === 'lt' ? r[k] < v : r[k] > v);
      let out = [];
      if (op === 'insert'){
        const row = {id: ++seq, created_at: new Date().toISOString(), ...(t==='orders'?{status:'new'}:{}), ...payload};
        if (t === 'services' || t === 'works'){ row.price = row.price ? +row.price : null; }
        tbl.push(row); out = [row]; persist(t, row);
        if (t === 'messages' || t === 'orders') listeners.forEach(l => l(t, 'INSERT', row));
      } else if (op === 'update'){
        tbl.filter(match).forEach(r => { Object.assign(r, payload); out.push(r); persist(t, r); if (t === 'orders') listeners.forEach(l => l(t, 'UPDATE', r)); });
      } else if (op === 'delete'){
        for (let i = tbl.length - 1; i >= 0; i--) if (match(tbl[i])) { if (t === 'listings') LDEL.add(String(tbl[i].id)); persist(t, tbl[i], true); tbl.splice(i, 1); }
      } else {
        out = tbl.filter(match);
        if (t === 'orders') out = out.filter(o => o.client_id === me || o.master_id === me);
        if (ord) out = [...out].sort((a,b) => (a[ord[0]] > b[ord[0]] ? 1 : -1) * (ord[1] ? 1 : -1));
      }
      out = out.map(r => expand(t, r));
      return Promise.resolve({data: single ? (out[0] || null) : out, error: null}).then(res, rej);
    }
  };
  return b;
}

/* фото: уменьшаем до 1600 px; в онлайн-версии кладём в хранилище страницы, иначе храним внутри данных */
function shrink(file, max, qlt){ return new Promise(ok => { const u = URL.createObjectURL(file), im = new Image();
  im.onload = () => { const k = Math.min(1, max / Math.max(im.width, im.height)), c = document.createElement('canvas');
    c.width = Math.round(im.width * k); c.height = Math.round(im.height * k); c.getContext('2d').drawImage(im, 0, 0, c.width, c.height);
    c.toBlob(b => ok(b || file), 'image/jpeg', qlt); };
  im.onerror = () => ok(file); im.src = u; }); }
const toDataUrl = blob => new Promise(ok => { const r = new FileReader(); r.onload = () => ok(r.result); r.onerror = () => ok(URL.createObjectURL(blob)); r.readAsDataURL(blob); });
const blobs = {};

/* учётные записи: простая регистрация по почте и паролю (пароль хранится только в виде отпечатка) */
async function hashPass(email, pass){
  const txt = 'mr:' + email.toLowerCase() + ':' + pass;
  try { const h = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(txt)); return [...new Uint8Array(h)].map(x => x.toString(16).padStart(2, '0')).join(''); }
  catch(e){ let h = 0; for (const ch of txt) h = (h * 31 + ch.charCodeAt(0)) | 0; return 'x' + h; }
}
const mailOk = e => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e);

let authCb = null;
window.__ME = 'c';
function signIn(id){ window.__ME = id; lsSet(SESS, id);
  document.querySelectorAll('[data-role]').forEach(b => b.classList.toggle('on', b.dataset.role === id));
  authCb && authCb('SIGNED_IN', {user:{id}}); }
window.supabase = { createClient(){ return {
  from: q,
  storage: { from(){ return {
    async upload(path, file){
      const small = await shrink(file, 1600, .85);
      if (assets) { try { const a = await assets.upload(small); blobs[path] = a.url; return {error:null}; } catch(e){} }
      blobs[path] = await toDataUrl(remote ? await shrink(file, 900, .8) : small); return {error:null}; },
    getPublicUrl(path){ return {data:{publicUrl: blobs[path]}}; }
  }; } },
  auth: {
    onAuthStateChange(cb){ authCb = cb; ready.then(() => { const s = lsGet(SESS);
      if (s === 'out') return cb('SIGNED_OUT', null);
      const id = s && prof(s) ? s : 'c'; window.__ME = id;
      document.querySelectorAll('[data-role]').forEach(b => b.classList.toggle('on', b.dataset.role === id));
      cb('SIGNED_IN', {user:{id}}); }); },
    async signInWithPassword({email, password}){
      email = (email || '').trim().toLowerCase();
      if (!email || !password) return {error:{message:'Введите почту и пароль. Или нажмите «Клиент» / «Мастер Наталья» внизу, чтобы войти без пароля.'}};
      const a = DB.accounts.find(x => x.email === email);
      if (!a || a.ph !== await hashPass(email, password)) return {error:{message:'Неверная почта или пароль'}};
      signIn(a.id); return {error:null}; },
    async signUp({email, password, options}){
      email = (email || '').trim().toLowerCase(); const name = (options?.data?.display_name || '').trim();
      if (!mailOk(email)) return {data:{}, error:{message:'Проверьте почту: например, anna@mail.ru'}};
      if ((password || '').length < 6) return {data:{}, error:{message:'Пароль должен быть не короче 6 символов'}};
      if (DB.accounts.some(x => x.email === email)) return {data:{}, error:{message:'Такая почта уже зарегистрирована. Нажмите «Войти».'}};
      const id = 'u' + (++seq).toString(36);
      const acc = {id, email, ph: await hashPass(email, password), created_at: new Date().toISOString()};
      const p = {id, display_name: name || email.split('@')[0], city: 'Тверь', is_master: false, created_at: acc.created_at};
      DB.accounts.push(acc); DB.profiles.push(p); persist('accounts', acc); persist('profiles', p);
      signIn(id); return {data:{session:{user:{id}}}, error:null}; },
    async signOut(){ lsSet(SESS, 'out'); authCb && authCb('SIGNED_OUT', null); },
    /* в демо настоящие окна ВКонтакте, Яндекса и Google открыть нельзя: только просим имя и сразу создаём кабинет */
    signInWithOAuth({provider}){
      const nm = {'custom:vk':'ВКонтакте','custom:yandex':'Яндекс','google':'Google'}[provider] || provider;
      return new Promise(done => {
        const bg = document.createElement('div'); bg.className = 'wmenu-bg';
        const box = document.createElement('div'); box.className = 'wmenu'; box.setAttribute('role','dialog');
        box.innerHTML = `<p class="wm-q"><b>Быстрый вход (демо)</b><br>На настоящем сайте здесь откроется окно «${nm}», и вход займёт одно нажатие. В демо просто напишите, как вас зовут.</p>
          <textarea style="min-height:0;height:52px" maxlength="60" placeholder="Имя"></textarea><div class="wm-err"></div>
          <div class="wm-row"><button data-b="x">Отмена</button><button class="ok" data-b="go">Войти</button></div>`;
        const close = r => { bg.remove(); box.remove(); done(r); };
        bg.onclick = () => close({error:null});
        box.querySelector('[data-b="x"]').onclick = () => close({error:null});
        box.querySelector('[data-b="go"]').onclick = () => {
          const name = box.querySelector('textarea').value.trim();
          if (!name) { box.querySelector('.wm-err').textContent = 'Напишите имя'; return; }
          const id = 'u' + (++seq).toString(36), at = new Date().toISOString();
          const acc = {id, email: null, via: provider, created_at: at};
          const p = {id, display_name: name, city: 'Тверь', is_master: false, created_at: at};
          DB.accounts.push(acc); DB.profiles.push(p); persist('accounts', acc); persist('profiles', p);
          close({error:null}); signIn(id);
        };
        document.body.append(bg, box); box.querySelector('textarea').focus();
      }); },
  },
  channel(){
    let fns = [];
    const c = { on(_e, cfg, fn){ fns.push([cfg, fn]); return c; }, subscribe(){
      c._l = (t, ev, row) => fns.forEach(([cfg, fn]) => {
        if (cfg.table !== t || cfg.event !== ev) return;
        const [k, v] = (cfg.filter || '').split('=eq.');
        if (!cfg.filter || String(row[k]) === v) setTimeout(() => fn({new: row}), 50);
      });
      listeners.push(c._l); return c; } };
    return c;
  },
  removeChannel(c){ const i = listeners.indexOf(c._l); if (i >= 0) listeners.splice(i, 1); }
}; } };

/* Переключатель «смотреть как клиент / как мастер» и выход к регистрации */
window.__switchRole = id => {
  try { history.replaceState(null, '', location.pathname); } catch(e){}
  authCb && authCb('SIGNED_OUT', null);
  setTimeout(() => signIn(id), 30);
};
window.__logout = () => { try { history.replaceState(null, '', location.pathname); } catch(e){}
  lsSet(SESS, 'out'); window.__ME = null; document.querySelectorAll('[data-role]').forEach(b => b.classList.remove('on'));
  authCb && authCb('SIGNED_OUT', null); setTimeout(() => window.needLogin && window.needLogin(), 60); window.scrollTo(0, 0); };
window.__resetDemo = () => { lsSet(LSK, null); lsSet(SESS, null); location.reload(); };
})();
