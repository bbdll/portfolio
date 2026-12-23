const { randomInt, randomUUID } = require('node:crypto');
const { sets, extraItems, encounters, moves } = require('./poro-combat-data');
const level = p => 1 + Math.floor(Math.sqrt(p.xp / 25));
const rarities = { common: 'Sıradan', rare: 'Nadir', epic: 'Destansı', legendary: 'Efsanevi' };
const slots = { weapon: 'Silah', armor: 'Zırh', charm: 'Tılsım' };
const skills = {
 power: { name: 'Güç', description: 'Puan başına +2 saldırı.' },
 vitality: { name: 'Dayanıklılık', description: 'Puan başına +8 can ve +1 savunma.' },
 focus: { name: 'Odak', description: 'Puan başına +2 mana, buz saldırısına ve iyileştirmeye +2.' },
 precision: { name: 'İsabet', description: 'Puan başına +%2 kritik ve +1 delme.' },
 warding: { name: 'Tılsım ustalığı', description: 'Puan başına +3 büyü direnci.' },
 sorcery: { name: 'Büyücülük', description: 'Puan başına +3 büyü gücü.' },
};
const items = {};
const names = {
 weapon: ['Buzlu dal', 'Freljord baltası', 'Gerçek buz pençesi', 'Buzdoğan dişi'],
 armor: ['Yün yelek', 'Kurt postu', 'Buz zırhı', 'Muhafız zırhı'],
 charm: ['Kurabiye kolyesi', 'Donmuş uğur taşı', 'Kuzey yıldızı', 'Sonsuz Uçurum mührü'],
};
for (const [slot, labels] of Object.entries(names)) Object.keys(rarities).forEach((rarity, n) => {
 const id = `${slot}_${rarity}`;
 items[id] = { id, slot, rarity, name: labels[n], shards: [1, 3, 8, 20][n],
  stats: slot === 'weapon' ? { attack: [3, 6, 10, 15][n] }
   : slot === 'armor' ? { defense: [2, 4, 7, 10][n], hp: [8, 16, 25, 40][n] }
    : { mana: [2, 4, 6, 10][n], crit: [2, 4, 7, 10][n] } };
});
for (const [id,name,slot,rarity,riotId,stats,set] of extraItems) items[id] = {id,name,slot,rarity,riotId,stats,set,shards:{common:1,rare:3,epic:8,legendary:20}[rarity]};
const legacyIcons = [1036,3071,3031,3072,1029,3082,3075,3083,1006,1027,1027,3040];
Object.values(items).slice(0,12).forEach((item,n)=>{item.riotId=legacyIcons[n];});
const COOLDOWN = 5 * 60_000, TIMEOUT = 20 * 60_000;
function ensure(p, now = Date.now()) {
 const c = (p.combat ??= { skills: { power: 0, vitality: 0, focus: 0 }, inventory: {}, equipped: { weapon: null, armor: null, charm: null }, upgrades: {}, shards: 0, wins: 0, losses: 0, lastBattle: 0, battle: null, lastResult: null });
 for (const key of Object.keys(skills)) c.skills[key] ??= 0;
 c.kills ??= {};
 if (c.battle && c.battle.version !== 2) {
  c.battle=null;c.lastBattle=0;p.energy=Math.min(100,p.energy+15);p.food=Math.min(100,p.food+5);
  p.log='Yeni savaş sistemi açıldı. Eski savaşın enerji ve tokluk bedeli iade edildi.';
 }
 if (c.battle && c.battle.expiresAt <= now) {
  c.lastResult = { won: false, reason: '20 dakika hamle yapılmadığı için savaş bitti.', at: now };
  c.battle = null; c.losses++; p.log = c.lastResult.reason;
 }
 return c;
}
const points = p => Math.max(0, level(p) - 1 - Object.values(ensure(p).skills).reduce((a, b) => a + b, 0));
function itemStats(p, id) {
 const item = items[id]; if (!item) return {};
 const rank = ensure(p).upgrades[id] ?? 0;
 const extra = item.slot === 'weapon' ? { attack: 2 * rank } : item.slot === 'armor' ? { defense: rank, hp: 3 * rank } : { mana: rank, crit: rank };
 return Object.fromEntries(Object.entries(item.stats).map(([k, v]) => [k, v + (extra[k] ?? (['spell','resist','penetration'].includes(k) ? rank : 0))]));
}
function stats(p) {
 const c = ensure(p), l = level(p), s = c.skills;
 const result = { level: l, hp: 80 + l * 10 + s.vitality * 8, attack: 12 + l * 2 + s.power * 2, defense: 3 + l + s.vitality, mana: 10 + s.focus * 2, crit: 5+s.precision*2, focus: s.focus, resist:3+l+s.warding*3, spell:s.sorcery*3, penetration:s.precision, leech:0, regen:0, thorns:0, block:0, exploit:0, iceBonus:0, strikeBonus:0, reflect:0, haste:0, healBonus:0, cleanseBonus:0 };
 for (const [slot, id] of Object.entries(c.equipped)) if (items[id]?.slot === slot && c.inventory[id] > 0) {
  for (const [k, v] of Object.entries(itemStats(p, id))) result[k] += v;
 }
 const counts = {};
 for (const id of Object.values(c.equipped)) if (items[id]?.set && c.inventory[id]>0) counts[items[id].set]=(counts[items[id].set]??0)+1;
 for (const [key,count] of Object.entries(counts)) {
  for (const [k,v] of Object.entries(count>=2 ? sets[key].stats : {})) result[k]+=v;
  for (const [k,v] of Object.entries(count>=3 ? sets[key].full : {})) result[k]+=v;
 }
 result.sets=counts;result.crit = Math.min(60, result.crit);return result;
}
function learn(p, key) {
 const c = ensure(p);
 if (!skills[key]) return 'Bu beceri bulunamadı.';
 if (c.battle) return 'Becerileri savaş bittikten sonra değiştir.';
 if (points(p) < 1) return 'Boş beceri puanı yok. Her yeni Poro seviyesi 1 puan verir.';
 if (c.skills[key] >= 10) return 'Bu beceri en fazla 10 olabilir.';
 c.skills[key]++;return null;
}
function reset(p) {
 const c = ensure(p);
 if (c.battle) return 'Savaş sırasında beceriler sıfırlanamaz.';
 if (!Object.values(c.skills).some(Boolean)) return 'Henüz beceri puanı harcanmadı.';
 if (p.biscuits < 10) return 'Becerileri sıfırlamak için kavanozda 10 kurabiye gerekiyor.';
 p.biscuits -= 10; for (const key of Object.keys(skills)) c.skills[key] = 0;return null;
}
function equip(p, id) {
 const c = ensure(p), item = items[id];
 if (c.battle) return 'Savaş sırasında ekipman değiştirilemez.';
 if (!item || !c.inventory[id]) return 'Bu eşya çantada yok.';
 c.equipped[item.slot] = c.equipped[item.slot] === id ? null : id;return null;
}
function salvage(p, id) {
 const c = ensure(p), item = items[id];
 if (c.battle) return 'Savaş bitince eşya parçalayabilirsin.';
 if (!item || !(c.inventory[id] > 1)) return 'Yalnızca fazla kopyalar parçalanabilir. Son eşya korunur.';
 c.inventory[id]--; c.shards += item.shards;return null;
}
function upgrade(p, id) {
 const c = ensure(p), item = items[id], rank = c.upgrades[id] ?? 0;
 if (c.battle) return 'Savaş bitince ekipman geliştirebilirsin.';
 if (!item || !c.inventory[id] || c.equipped[item.slot] !== id) return 'Önce bu eşyayı kuşan.';
 if (rank >= 3) return 'Bu eşya +3 seviyesinde; daha fazla geliştirilemez.';
 const cost = (rank + 1) * 5;
 if (c.shards < cost) return `Geliştirmek için ${cost} buz parçası gerekiyor.`;
 c.shards -= cost; c.upgrades[id] = rank + 1;return null;
}
function craft(p,id) {
 const c=ensure(p),item=items[id];
 if(c.battle)return 'Savaş sırasında üretim yapamazsın.';
 if(!item)return 'Bu eşya bulunamadı.';
 const required={common:1,rare:3,epic:7,legendary:12}[item.rarity],cost={common:5,rare:15,epic:45,legendary:90}[item.rarity];
 if(level(p)<required)return `Üretim ${required}. seviyede açılır.`;
 if(c.shards<cost)return `Bu eşya için ${cost} buz parçası gerekiyor.`;
 c.shards-=cost;c.inventory[id]=(c.inventory[id]??0)+1;return null;
}
function enemyStats(p, kind) {
 const e = encounters[kind], l = level(p), scale=1+(l-1)*.085;
 let hp=Math.round(e.hp*scale),attack=Math.round(e.attack*(1+(l-1)*.045));
 if(e.adaptive){const s=stats(p);hp=Math.max(hp,Math.round((s.attack+s.spell*.65)*16));attack=Math.max(attack,Math.round(s.hp*.2+s.defense*.3));}
 return {name:e.name,level:l,hp,maxHp:hp,attack,defense:e.defense+Math.floor(l/3),resist:e.resist+Math.floor(l/3)};
}
function start(p, kind, now = Date.now()) {
 const c = ensure(p, now), e = encounters[kind];
 if (!e) return 'Bu düşman bulunamadı.';
 if (c.battle) return 'Zaten bir savaş sürüyor.';
 if (p.trip || p.sleepUntil > now) return 'Poro uyurken veya maceradayken savaşamaz.';
 if (level(p) < e.level) return `Bu savaş ${e.level}. seviyede açılır.`;
 if (c.lastBattle && now - c.lastBattle < COOLDOWN) return 'Poro 5 dakikada bir savaşa çıkabilir.';
 if (p.food < 20 || p.energy < 25) return 'Savaş için en az 20 tokluk ve 25 enerji gerekiyor.';
 const s = stats(p);
 c.battle = {version:2,id:randomUUID().slice(0,12),kind,turn:0,expiresAt:now+TIMEOUT,stats:s,hp:s.hp,mana:s.mana,enemy:enemyStats(p,kind),
  iceReady:0,healReady:0,dodgeReady:0,breakReady:0,cleanseReady:0,shield:0,exposed:0,broken:0,counter:false,statuses:{poison:0,burn:0},animation:'combat-idle',log:[`${e.name}: ${e.hint}`]};
 c.lastBattle=now;p.energy-=15;p.food-=5;return null;
}
function rollLoot(kind, rng=randomInt) {
 const e=encounters[kind];
 if(rng(100)>=e.drop)return null;
 const n=rng(100),epic=e.group==='epic',boss=e.group!=='camps';
 const rarity=epic?(n<75?'epic':'legendary'):boss?(n<45?'rare':n<90?'epic':'legendary'):(n<50?'common':n<85?'rare':n<98?'epic':'legendary');
 const pool=Object.values(items).filter(x=>x.rarity===rarity);
 return pool[rng(pool.length)].id;
}
const intent = b => encounters[b.kind].pattern[b.turn % encounters[b.kind].pattern.length];
function telegraph(b) {
 const key=intent(b),e=encounters[b.kind],phase=b.enemy.hp<=b.enemy.maxHp*.4&&e.group!=='camps',enraged=!!e.enrage&&b.turn>=e.enrage;
 return {...moves[key],key,phase:phase?2:1,enraged,turnsLeft:e.enrage?Math.max(0,e.enrage-b.turn):null};
}
function finish(p, won, reason, now, rng) {
 const c=ensure(p,now),b=c.battle,e=encounters[b.kind];
 const result={won,reason,enemy:b.enemy.name,kind:b.kind,at:now,xp:0,cookies:0,item:null,shards:0,first:false};
 if(won){
  result.first=!c.kills[b.kind];c.kills[b.kind]=(c.kills[b.kind]??0)+1;
  result.xp=e.xp;result.cookies=e.cookies;result.item=rollLoot(b.kind,rng);result.shards=(e.group==='camps'?3:e.group==='epic'?12:7)+(result.first?5:0);
  p.xp+=result.xp;p.biscuits+=result.cookies;c.shards+=result.shards;c.wins++;
  if(result.item)c.inventory[result.item]=(c.inventory[result.item]??0)+1;
  p.log=`${e.name} yenildi. +${result.xp} XP, +${result.cookies} kurabiye, +${result.shards} buz parçası.`;
 }else{c.losses++;p.log=reason;}
 c.lastResult=result;c.battle=null;
 p.combatReaction={mode:won?'victory':'defeat',until:now+20000};return result;
}
function turn(p,id,expectedTurn,action,now=Date.now(),rng=randomInt){
 const c=ensure(p,now),b=c.battle;
 if(!b||b.id!==id||String(b.turn)!==String(expectedTurn))return {error:'Bu hamle eski bir tura ait. Güncel paneli kullan.'};
 if(!['attack','ice','guard','heal','dodge','break','cleanse','flee'].includes(action))return {error:'Bu hamle bulunamadı.'};
 if(action==='flee')return {result:finish(p,false,'Savaştan çekildi. XP ve eşya kazanmadı.',now,rng)};
 const s=b.stats,logs=[],tell=telegraph(b),key=tell.key;
 const costs={ice:4,heal:5,dodge:2,break:3,cleanse:4};
 const timers={ice:'iceReady',heal:'healReady',dodge:'dodgeReady',break:'breakReady',cleanse:'cleanseReady'};
 if(costs[action]&&(b.mana<costs[action]||b.turn<b[timers[action]]))return {error:`Bu hamle için ${costs[action]} mana ve dolmuş bekleme süresi gerekiyor.`};
 if(action==='heal'&&b.hp>=s.hp)return {error:'İyileştirmek için eksik can gerekiyor.'};
 if(action==='cleanse'&&!b.statuses.poison&&!b.statuses.burn)return {error:'Temizlenecek zehir veya yanma yok.'};
 // Displayed intent is locked before player damage can trigger a phase transition.
 const enraged=tell.enraged?1+Math.min(3,(b.turn-encounters[b.kind].enrage+1)*.3):1;
 const phase=tell.phase===2?1.2:1;
 if(costs[action])b.mana-=costs[action];
 if(timers[action])b[timers[action]]=b.turn+Math.max(1,({ice:2,heal:3,dodge:2,break:3,cleanse:3}[action])-(['ice','heal','cleanse'].includes(action)?s.haste:0));
 let interrupted=false;
 if(action==='attack'||action==='ice'||action==='break'){
  const magic=action==='ice',critical=action!=='break'&&rng(100)<s.crit;
  const power=magic?s.attack*1.05+12+s.focus*2+s.spell:s.attack*(action==='break'?.65:1);
  const armor=(magic?b.enemy.resist:b.enemy.defense)*(b.broken>0?.45:1);
  let damage=Math.max(1,Math.round(power*100/(100+Math.max(0,armor-s.penetration)*2)*(critical?1.5:1)*(key==='vulnerable'||b.exposed>0?1.6+s.exploit/100:1)*(b.counter?1.3:1)*(1+(magic?s.iceBonus:s.strikeBonus)/100)));
  b.counter=false;
  if(action==='break'){b.shield=0;b.broken=4;if(key==='shield'){interrupted=true;b.exposed=3;}logs.push('Zırh kırıldı: 3 tur düşük savunma.');}
  if(magic&&['drain','shock'].includes(key)){interrupted=true;b.exposed=3;logs.push('Kanal kesildi. Düşman açıkta!');}
  const absorbed=Math.min(b.shield,damage);b.shield-=absorbed;damage-=absorbed;
  b.enemy.hp=Math.max(0,b.enemy.hp-damage);
  logs.push(`${magic?'Buz saldırısı':action==='break'?'Zırh kır':'Vuruş'}${critical?' · kritik':''}: ${damage} hasar${absorbed?' · '+absorbed+' kalkan emdi':''}.`);
  if(action==='attack')b.mana=Math.min(s.mana,b.mana+1+s.regen);
  if(s.leech&&damage){const heal=Math.min(s.hp-b.hp,Math.round(damage*s.leech/100));b.hp+=heal;if(heal)logs.push(`Can çalma: +${heal} can.`);}
 }else if(action==='heal'){
  const heal=Math.min(s.hp-b.hp,25+s.level*3+s.focus*2+s.spell*.25+s.healBonus);b.hp+=Math.round(heal);b.hp=Math.min(s.hp,b.hp);logs.push(`+${Math.round(heal)} can.`);
 }else if(action==='cleanse'){b.statuses={poison:0,burn:0};b.hp=Math.min(s.hp,b.hp+10+s.cleanseBonus);logs.push('Zehir ve yanma temizlendi; can yenilendi.');}
 else if(action==='guard'){b.mana=Math.min(s.mana,b.mana+3+s.regen);b.counter=true;logs.push('Savunma: mana toplandı, sonraki vuruş +%30.');}
 else logs.push('Sıyrılma: gelen saldırıya hazırlanıyor.');
 b.animationUntil=now+2200;
 b.animation=({attack:'strike',ice:'ice',guard:'guard',heal:'heal',dodge:'dodge',break:'strike',cleanse:'heal'})[action];
 if(b.enemy.hp<=0)return {result:finish(p,true,'Zafer',now,rng)};
 let hit=0;
 if(!interrupted){
  const protection=tell.type==='magic'?s.resist:s.defense;
  const reduction=action==='dodge'?.1:action==='guard'?(key==='blast'?.6:.3)*(1-s.block/100):1;
  hit=Math.max(1,Math.round(b.enemy.attack*tell.power*phase*enraged*100/(100+protection*2)*reduction));
  b.hp=Math.max(0,b.hp-hit);logs.push(`${tell.name}: ${hit} ${tell.type==='magic'?'büyü':'fiziksel'} hasar.`);
  if(tell.status&&!['guard','dodge','cleanse'].includes(action))b.statuses[tell.status]=Math.min(3,b.statuses[tell.status]+1);
  if(key==='shield'){b.shield=Math.round(b.enemy.maxHp*.12);logs.push(`${b.shield} kalkan kazandı.`);}
  if(key==='drain'){const healed=Math.min(b.enemy.maxHp-b.enemy.hp,Math.round(b.enemy.maxHp*.12));b.enemy.hp+=healed;logs.push(`Düşman ${healed} can yeniledi.`);}
  if(key==='shock'&&!['guard','dodge'].includes(action))b.mana=Math.max(0,b.mana-4);
  if(key==='execute'&&action!=='dodge'&&b.hp<s.hp*.3){b.hp=0;logs.push('İnfaz! %30 can eşiğinin altında kaldı.');}
 }
 if(s.thorns&&hit){const reflected=Math.round(s.thorns*(action==='guard'?1+s.reflect/100:1));b.enemy.hp=Math.max(0,b.enemy.hp-reflected);logs.push(`Dikenler: ${reflected} hasar.`);}
 const dot=Math.round(s.hp*(b.statuses.poison*.025+b.statuses.burn*.035));
 if(dot){b.hp=Math.max(0,b.hp-dot);logs.push(`Zehir/yanma: ${dot} hasar. Arındır ile temizlenir.`);}
 b.broken=Math.max(0,b.broken-1);b.exposed=Math.max(0,b.exposed-1);
 b.turn++;b.expiresAt=now+TIMEOUT;b.log=logs;
 if(b.hp<=0)return {result:finish(p,false,`${b.enemy.name} kazandı. ${encounters[b.kind].hint}`,now,rng)};
 if(b.enemy.hp<=0)return {result:finish(p,true,'Zafer',now,rng)};
 return {log:logs.join(' ')};
}
module.exports={ensure,level,points,stats,itemStats,learn,reset,equip,salvage,upgrade,craft,enemyStats,start,turn,intent,telegraph,rollLoot,items,skills,slots,rarities,sets,encounters,COOLDOWN,TIMEOUT};
