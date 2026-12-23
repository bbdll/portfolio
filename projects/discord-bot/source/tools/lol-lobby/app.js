const token = document.querySelector('meta[name=lobby-token]').content;
const $ = id => document.getElementById(id);
let loaded = false, busy = false, polling = false;
const labels = { ready: 'Doğru takımda', 'wrong-team': 'Diğer takıma geçmeli', unresolved: 'Riot ID bulunamadı / arama başarısız', waiting: 'Davet bekliyor', invited: 'Davet gönderildi', failed: 'Davet gönderilemedi' };
function notice(text, error = false) { $('notice').textContent = text; $('notice').classList.toggle('error', error); }
async function api(path, body) {
  const r = await fetch(`/api/${path}`, { method: body ? 'POST' : 'GET', headers: { 'X-Lobby-Token': token, 'Content-Type': 'application/json' }, ...(body ? { body: JSON.stringify(body) } : {}) });
  const result = await r.json(); if (!r.ok) throw Error(result.error); return result;
}
function draw(players) {
  for (const team of ['A', 'B']) {
    $( `team-${team}`).replaceChildren(...players.filter(p => p.team === team).map(p => {
      const row = document.createElement('div'); row.className = 'player';
      for (const [className, text] of [['role', p.role || '—'], ['name', p.riotId], [`state ${p.state ?? 'waiting'}`, labels[p.state] ?? 'LoL bağlantısı bekleniyor']]) {
        const el = document.createElement('span'); el.className = className; el.textContent = text; row.append(el);
      } return row;
    }));
  }
}
async function refresh() {
  if (!loaded || polling || busy) return;
  polling = true;
  try {
    const s = await api('status'); draw(s.players);
    $('connection').textContent = s.expired ? 'Maç dosyasının süresi doldu' : ({ None: 'LoL bağlı', Lobby: 'Lobi açık', InProgress: 'Maç devam ediyor', ChampSelect: 'Şampiyon seçimi' }[s.phase] ?? s.phase);
    $('count').textContent = `${s.players.filter(p => p.state === 'ready').length} / 10 yerinde`;
    $('detail').textContent = s.unknown ? `Lobide kadro dışında ${s.unknown} oyuncu var. Başlatmadan önce LoL’den kontrol et.` : s.ready ? 'Kadro tamam. Herkes doğru tarafta; şampiyon seçimini başlatabilirsin.' : 'Davetleri kabul eden oyuncular burada görünür. A mavi, B kırmızı tarafta olmalı.';
    const available = !s.expired && ['None', 'Lobby'].includes(s.phase);
    $('create').disabled = !available || s.phase !== 'None' || s.owned;
    $('invite').disabled = !available || !s.owned;
    $('team').disabled = !available || !s.owned;
    $('start').disabled = !available || !s.owned || !s.ready;
  } catch (e) { $('connection').textContent = 'Bağlantı kontrol edilmeli'; notice(e.message, true); document.querySelectorAll('[data-action]').forEach(b => b.disabled = true); }
  finally { polling = false; }
}
$('file').addEventListener('change', async e => {
  if (busy) return;
  const file = e.target.files[0]; if (!file) return;
  try {
    if (file.size > 24_000) throw Error('Bu dosya çok büyük. /lollobi dosyasını seç.');
    const result = await api('plan', JSON.parse(await file.text()));
    loaded = true; $('match').hidden = false; $('match-title').textContent = `Maç #${result.match}`; draw(result.players);
    notice('Takımlar yüklendi. Lobi boşken “Lobiyi aç” ile başlayabilirsin.'); await refresh();
  } catch (e) { notice(e instanceof SyntaxError ? 'Dosya okunamadı. /lollobi dosyasını seç.' : e.message, true); }
});
document.querySelectorAll('[data-action]').forEach(button => button.addEventListener('click', async () => {
  if (busy) return; busy = true; document.querySelectorAll('[data-action]').forEach(b => b.disabled = true); $('file').disabled = true;
  try { notice((await api('action', { action: button.dataset.action })).message); }
  catch (e) { notice(e.message, true); }
  finally { busy = false; $('file').disabled = false; await refresh(); }
}));
setInterval(refresh, 5000);
