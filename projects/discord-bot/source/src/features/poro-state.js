const store = require('../utils/store');
const HOUR = 3_600_000;
const accessories = { yok: 'Aksesuar yok', atki: 'Freljord atkısı', tac: 'Minik taç', gozluk: 'Güneş gözlüğü', bıyık: 'Braum bıyığı' };
const traits = { oyuncu: 'Oyuncu', obur: 'Obur', uysal: 'Uysal' };
const clamp = (n) => Math.max(0, Math.min(100, n));
const level = (p) => 1 + Math.floor(Math.sqrt(p.xp / 25));
function community(p, now = Date.now()) {
  const day = new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Warsaw', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date(now));
  if(p.community?.day !== day) p.community = {day, cares:0, helpers:[], quizzes:0, claimed:false};
  return p.community;
}
function contribute(p,userId,kind,now=Date.now()) {
  const c=community(p,now);
  if(!c.helpers.includes(userId)) c.helpers.push(userId);
  c[kind]++;
  if(!c.claimed && c.cares>=10 && c.helpers.length>=3 && c.quizzes>=3){
    c.claimed=true;p.biscuits+=20;p.xp+=50;p.log+=' Günlük ortak hedefler tamamlandı: +20 kurabiye, +50 XP!';
  }
}
function get(guildId, now = Date.now()) {
  const g = store.guild(guildId);
  if (!g.poro) {
    g.poro = { name: 'Pofuduk', trait: 'oyuncu', xp: 0, food: 70, joy: 70, energy: 80, clean: 80, biscuits: 20, updatedAt: now, users: {}, unlocked: ['yok'], accessory: 'yok', log: 'Yuvaya yeni geldi.', createdAt: now };
    store.save();
  }
  const p = g.poro;
  const oldDay=p.community?.day;community(p,now);if(oldDay!==p.community.day)store.save();
  const elapsed = Math.max(0, now - p.updatedAt) / HOUR;
  if (elapsed) {
    const sleepHours = p.sleepUntil ? Math.max(0, Math.min(now, p.sleepUntil) - p.updatedAt) / HOUR : 0;
    p.food = clamp(p.food - elapsed * 3); p.joy = clamp(p.joy - elapsed * 2); p.clean = clamp(p.clean - elapsed * 2);
    p.energy = clamp(p.energy - (elapsed - sleepHours) * 2 + sleepHours * 40);
    p.updatedAt = now;
    if (p.sleepUntil && now >= p.sleepUntil) { p.sleepUntil = null; p.log = 'Uyandı. Enerjisini topladı.'; }
    if (p.trip && now >= p.trip.endsAt) {
      const reward = p.trip.reward;
      p.biscuits += 5; p.xp += 20;
      if (reward && !p.unlocked.includes(reward)) p.unlocked.push(reward);
      p.log = `Freljord macerasından 5 kurabiye${reward ? ` ve ${accessories[reward]}` : ''} ile döndü!`;
      p.trip = null;
    }
    store.save();
  }
  return p;
}
function act(p, userId, action, now = Date.now()) {
  const u = (p.users[userId] ??= { points: 0, lastCare: 0, lastDaily: 0 });
  if (action === 'odul') {
    if (u.lastDaily && now - u.lastDaily < 24 * HOUR) return 'Günlük kurabiyeni aldın; 24 saat sonra tekrar gel.';
    u.lastDaily = now; p.biscuits += 5; p.log = 'Kavanoza 5 kurabiye eklendi.'; return null;
  }
  if (!['besle', 'oyna', 'sev', 'temizle', 'uyut', 'macera'].includes(action)) return 'Bilinmeyen bakım işlemi.';
  if (p.combat?.battle) return 'Poro şu an savaşıyor. Bakımı savaş bittikten sonra yap.';
  if (p.trip) return 'Poro macerada. Dönünce birlikte ilgilenebilirsiniz.';
  if (p.sleepUntil > now) return 'Poro uyuyor. Biraz dinlensin; iki saat içinde kendisi uyanacak.';
  if (now - u.lastCare < 5 * 60_000) return 'Son bakımından sonra 5 dakika bekle.';
  if (action === 'besle') {
    if (!p.biscuits) return 'Kurabiye kalmadı! Günlük ödül düğmesinden 5 kurabiye al.';
    if (p.food >= 95) return 'Poro zaten tok. Biraz acıkmasını bekle.';
    p.biscuits--; p.food = clamp(p.food + (p.trait === 'obur' ? 30 : 20)); p.log = 'Kurabiyeyi tek lokmada yuttu.';
  }
  if (action === 'oyna') {
    if (p.energy < 20 || p.food < 10) return 'Oyun için önce yemek ve biraz dinlenme gerekiyor.';
    if (p.joy >= 95) return 'Poro şu an yeterince eğlendi. Başka bir ihtiyacına bakabilirsin.';
    p.energy -= 15; p.food = clamp(p.food - 5); p.clean = clamp(p.clean - 8); p.joy = clamp(p.joy + (p.trait === 'oyuncu' ? 30 : 20)); p.log = 'Kartopunun peşinden koştu, sonra kendi patilerine takılıp yuvarlandı.';
  }
  if (action === 'sev') {
    if (p.joy >= 95) return 'Sevgiye doydu; şimdilik kucağında keyif yapıyor.';
    p.joy = clamp(p.joy + (p.trait === 'uysal' ? 20 : 10)); p.log = 'Başını eline yasladı.';
  }
  if (action === 'temizle') {
    if (p.clean >= 95) return 'Tüyleri zaten tertemiz.';
    p.clean = clamp(p.clean + 30); p.joy = clamp(p.joy + 5); p.log = 'Tüyleri tarandı; şimdi olduğundan iki kat büyük görünüyor.';
  }
  if (action === 'uyut') {
    if (p.energy >= 85) return 'Henüz uykusu yok.';
    p.sleepUntil = now + 2 * HOUR; p.log = 'Kıvrılıp uyudu. İki saat dinlenecek.';
  }
  if (action === 'macera') {
    if (level(p) < 3) return 'Maceraya çıkmak için 3. seviye gerekiyor.';
    if (p.energy < 50 || p.food < 50 || p.clean < 30) return 'Macera için en az 50 tokluk, 50 enerji ve 30 temizlik gerekiyor.';
    if (p.lastTrip && now - p.lastTrip < 6 * HOUR) return 'Maceralara 6 saatte bir çıkabilir.';
    const reward = Object.keys(accessories).find((key) => !p.unlocked.includes(key)) ?? null;
    p.trip = { endsAt: now + 30 * 60_000, reward }; p.lastTrip = now; p.energy -= 30; p.food -= 20;
    p.log = 'Maceraya çıktı. Yarım saat sonra döner.';
  }
  u.lastCare = now; u.points += 1; p.xp += 10; contribute(p,userId,'cares',now);
  return null;
}
module.exports = { get, act, level, accessories, traits, community, contribute };
