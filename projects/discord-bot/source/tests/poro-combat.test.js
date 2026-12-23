const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'poro-combat-')), 'db.json');
const state = require('../src/features/poro-state');
const combat = require('../src/features/poro-combat');
const views = require('../src/features/poro-combat-ui');
const poro = require('../src/features/poro');
const store = require('../src/utils/store');
const now = Date.now();
const pet = (id, xp = 0) => { const p = state.get(id);p.xp = xp;return p; };
const rng = n => n - 1;
const sequence = values => n => { const v = values.shift();assert.ok(v >= 0 && v < n, `rng ${v}/${n}`);return v; };
test('Her seviye bir puan; aynı seviye yeniden puan üretmez, reset maliyeti ve tavan uygulanır', () => {
 const p = pet('skills', 100);assert.equal(combat.points(p), 2);
 assert.equal(combat.learn(p, 'power'), null);assert.equal(combat.stats(p).attack, 20);
 assert.equal(combat.learn(p, 'focus'), null);assert.equal(combat.stats(p).mana, 12);
 assert.match(combat.learn(p, 'vitality'), /Boş/);assert.equal(combat.points(p), 0);
 p.xp = 225;assert.equal(combat.points(p), 1);assert.equal(combat.points(p), 1);
 assert.equal(combat.reset(p), null);assert.equal(p.biscuits, 10);assert.equal(combat.points(p), 3);
 assert.match(combat.reset(p), /Henüz/);assert.equal(p.biscuits, 10);
 p.xp = 40000;p.combat.skills.power = 10;assert.match(combat.learn(p, 'power'), /10/);
});
test('Eşya sahipliği, kuşanma, son kopyayı koruma ve +3 geliştirme', () => {
 const p = pet('equipment');const c = combat.ensure(p), base = combat.stats(p);
 assert.match(combat.equip(p, 'weapon_legendary'), /yok/);
 c.inventory.armor_epic = 2;assert.equal(combat.equip(p, 'armor_epic'), null);
 assert.equal(combat.stats(p).defense, base.defense + 7);assert.equal(combat.stats(p).hp, base.hp + 25);
 assert.equal(combat.salvage(p, 'armor_epic'), null);assert.equal(c.shards, 8);assert.equal(c.inventory.armor_epic, 1);
 assert.match(combat.salvage(p, 'armor_epic'), /Son eşya/);
 assert.equal(combat.upgrade(p, 'armor_epic'), null);assert.equal(c.shards, 3);assert.equal(combat.stats(p).defense, base.defense + 8);
 assert.match(combat.upgrade(p, 'armor_epic'), /10 buz/);
 c.shards = 25;assert.equal(combat.upgrade(p, 'armor_epic'), null);assert.equal(combat.upgrade(p, 'armor_epic'), null);
 assert.equal(c.upgrades.armor_epic, 3);assert.equal(c.shards, 0);assert.match(combat.upgrade(p, 'armor_epic'), /daha fazla/);
 assert.equal(combat.equip(p, 'armor_epic'), null);assert.equal(combat.stats(p).hp, base.hp);
});
test('Ganimet oranları, eşya havuzu ve nadirlik sınırları', () => {
 assert.equal(combat.rollLoot('scout',sequence([55])),null);
 for(const [kind,expected] of [['scout',{common:50,rare:35,epic:13,legendary:2}],['boss',{rare:45,epic:45,legendary:10}],['nightmare',{epic:75,legendary:25}]]){
  const counts={};
  for(let n=0;n<100;n++){const id=combat.rollLoot(kind,sequence([0,n,0]));const rarity=combat.items[id].rarity;counts[rarity]=(counts[rarity]??0)+1;}
  assert.deepEqual(counts,expected);
 }
 assert.equal(Object.keys(combat.items).length,48);
});
test('Başlatma koşulları, savaşta bakım/ekipman kilidi ve bekleme süresi', () => {
 const p = pet('start');assert.match(combat.start(p, 'boss', now), /5. seviye/);
 p.energy = 24;assert.match(combat.start(p, 'scout', now), /25 enerji/);p.energy = 80;
 assert.equal(combat.start(p, 'scout', now), null);assert.equal(p.energy, 65);assert.equal(p.food, 65);
 assert.match(combat.start(p, 'scout', now), /Zaten/);assert.match(state.act(p, 'u', 'besle', now), /savaşıyor/);
 assert.equal(state.act(p, 'u', 'odul', now), null);
 const c = combat.ensure(p);c.inventory.weapon_common = 1;
 assert.match(combat.equip(p, 'weapon_common'), /Savaş sırasında/);assert.match(combat.learn(p, 'power'), /savaş bittikten/);
 combat.turn(p, c.battle.id, 0, 'flee', now, rng);
 assert.match(combat.start(p, 'scout', now + 1), /5 dakikada/);
 assert.equal(combat.start(p, 'scout', now + combat.COOLDOWN), null);
});
test('Buz, iyileşme ve savunma mana/tur sınırları; geçersiz hamle tur tüketmez', () => {
 const p = pet('actions');combat.start(p, 'scout', now);const b = p.combat.battle;b.enemy.hp = 999;
 assert.equal(combat.turn(p, b.id, 0, 'ice', now, rng).error, undefined);assert.equal(b.mana, 6);assert.equal(b.turn, 1);
 const hp = b.enemy.hp;assert.ok(combat.turn(p, b.id, 1, 'ice', now, rng).error);assert.equal(b.turn, 1);assert.equal(b.enemy.hp, hp);
 combat.turn(p, b.id, 1, 'guard', now, rng);assert.equal(b.mana, 9);assert.equal(b.turn, 2);assert.equal(combat.intent(b), 'heavy');
 combat.turn(p, b.id, 2, 'ice', now, rng);assert.equal(b.turn, 3);assert.equal(b.mana, 5);
 combat.turn(p, b.id, 3, 'heal', now, rng);assert.equal(b.mana, 0);assert.ok(combat.turn(p, b.id, 4, 'heal', now, rng).error);assert.equal(b.turn, 4);
});
test('Telegraph edilen güçlü saldırıya savunma hasarı azaltır', () => {
 const a = pet('heavy-a'), b = pet('heavy-b');combat.start(a, 'scout', now);combat.start(b, 'scout', now);
 for (const p of [a, b]) {p.combat.battle.turn = 2;p.combat.battle.enemy.hp = 999;}
 combat.turn(a, a.combat.battle.id, 2, 'attack', now, rng);combat.turn(b, b.combat.battle.id, 2, 'guard', now, rng);
 assert.ok(90 - b.combat.battle.hp < (90 - a.combat.battle.hp) / 2);
});
test('Zafer ödülü ve eşya tek kez; eski tur veya tekrar tıklama XP üretemez', () => {
 const p = pet('reward');combat.start(p, 'scout', now);const b = p.combat.battle;b.enemy.hp = 1;
 const result = combat.turn(p, b.id, 0, 'attack', now, sequence([99, 0, 99, 2]));
 assert.equal(result.result.won, true);assert.equal(p.xp, 25);assert.equal(p.biscuits, 22);assert.equal(p.combat.inventory.charm_legendary, 1);
 assert.ok(combat.turn(p, b.id, 0, 'attack', now, rng).error);assert.equal(p.xp, 25);assert.equal(p.combat.wins, 1);
 combat.start(p, 'scout', now + combat.COOLDOWN);const next = p.combat.battle;next.enemy.hp = 1;
 combat.turn(p, next.id, 0, 'attack', now + combat.COOLDOWN, sequence([99, 99]));assert.equal(p.xp, 50);assert.equal(combat.points(p), 1);
});
test('Yenilgi ve süre aşımı ödülsüz biter; süre aşımı yalnızca bir kez sayılır', () => {
 const p = pet('loss');combat.start(p, 'scout', now);const b = p.combat.battle;b.hp = 1;b.enemy.hp = 999;
 assert.equal(combat.turn(p, b.id, 0, 'guard', now, rng).result.won, false);assert.equal(p.xp, 0);assert.equal(p.combat.losses, 1);
 combat.start(p, 'scout', now + combat.COOLDOWN);
 combat.ensure(p, now + combat.COOLDOWN + combat.TIMEOUT);assert.equal(p.combat.battle, null);assert.equal(p.combat.losses, 2);
 combat.ensure(p, now + combat.COOLDOWN + combat.TIMEOUT);assert.equal(p.combat.losses, 2);assert.equal(p.xp, 0);
});
test('Aktif savaş ve ganimet JSON’da korunur; bütün savaş/çanta/beceri kartları geçerli', () => {
 const p = pet('persist', 400);combat.ensure(p);for (const id of Object.keys(combat.items)) p.combat.inventory[id] = 2;
 combat.start(p, 'boss', now);combat.turn(p, p.combat.battle.id, 0, 'guard', now, rng);store.flush();
 const saved = JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds.persist.poro;
 assert.deepEqual(saved.combat, p.combat);
 const walk = c => [c, ...(c.components ?? []).flatMap(walk), ...(c.accessory ? walk(c.accessory) : [])];
 for (const data of [poro.render(p), views.encounters(p), views.bag(p), views.skills(p, true), ...Object.keys(combat.items).map(id => views.inspect(p, id))]) {
  const nodes = data.components.flatMap(c => walk(c.toJSON()));assert.ok(nodes.length <= 40);assert.equal(data.flags, 32768);
 }
});
test('Yanlış kanaldan savaş başlatılamaz; beceri sıfırlama yetkisi ve eski hamle doğrulanır', async () => {
 const p = pet('ui', 100);p.channelId = 'home';combat.ensure(p);const replies = [];
 const i = { guildId: 'ui', guild: { id: 'ui' }, channelId: 'elsewhere', user: { id: 'u' }, memberPermissions: { has: () => false }, reply: async v => replies.push(v), deferReply: async () => {}, editReply: async v => replies.push(v), update: async v => replies.push(v) };
 await views.handle(i, ['start', 'scout'], async () => {});assert.equal(p.combat.battle, null);
 i.channelId = 'home';combat.learn(p, 'power');await views.handle(i, ['reset'], async () => {});assert.equal(p.combat.skills.power, 1);
 await views.handle(i, ['start', 'scout'], async () => {});assert.ok(p.combat.battle);
 const b = p.combat.battle;await Promise.all([views.handle(i, ['turn', b.id, '0', 'guard'], async () => {}), views.handle(i, ['turn', b.id, '0', 'guard'], async () => {})]);
 assert.equal(b.turn, 1);assert.equal(p.combat.wins, 0);
});

test('Ana Poro yönlendiricisi çanta seçimini ve eşya düğmesini çalıştırır', async () => {
 const p = pet('routes', 100);p.channelId = 'home';combat.ensure(p).inventory.weapon_rare = 1;const replies = [];
 const i = { guildId: 'routes', guild: { id: 'routes' }, channelId: 'home', user: { id: 'u' }, memberPermissions: { has: () => false }, values: ['weapon_rare'], reply: async v => replies.push(v), update: async v => replies.push(v) };
 await poro.select(i, ['rpg','inspect']);assert.match(JSON.stringify(replies.at(-1).components[0].toJSON()), /Freljord baltası/);
 await poro.button(i, ['rpg','equip','weapon_rare']);assert.equal(p.combat.equipped.weapon, 'weapon_rare');
 i.values = ['beceriler'];await poro.select(i,['menu']);assert.equal(replies.at(-1).flags,32768|64);
});

test('Düşman gücü seviyeyi izler; seçim ekranı ve başlayan savaş aynı değerleri kullanır', () => {
 for (const kind of Object.keys(combat.encounters)) {
  const low = pet(`scale-low-${kind}`, 400), high = pet(`scale-high-${kind}`, 9025);
  const a = combat.enemyStats(low, kind), b = combat.enemyStats(high, kind);
  assert.equal(a.level, 5);assert.equal(b.level, 20);
  for (const key of ['hp', 'attack', 'defense']) assert.ok(b[key] > a[key]);
  assert.equal(combat.start(high, kind, now), null);assert.deepEqual(high.combat.battle.enemy, b);
  high.xp += 10000;assert.deepEqual(high.combat.battle.enemy, b);
  assert.match(JSON.stringify(views.encounters(low,combat.encounters[kind].group,kind).components[0].toJSON()), new RegExp(`${a.hp} can`));
 }
});
test('Savaş ve ganimet kartları gerçek yerel görselleri bağlar, ödül yanıtı görsel kart olur', async () => {
 const p = pet('art', 400);p.channelId = 'home';combat.start(p, 'boss', now);
 const b = p.combat.battle, battle = views.battle(p), nodes = battle.components[0].toJSON().components;
 assert.equal(nodes.find(c => c.type === 12).items.length, 1);
 assert.equal(battle.files[1].name, 'sru_riftherald.png');assert.ok(fs.statSync(battle.files[1].attachment).size > 1000);
 for (const id of Object.keys(combat.items)) {
  p.combat.inventory[id] = 1;const data = views.inspect(p, id);
  assert.ok(fs.statSync(data.files[0].attachment).size > 100);
  assert.equal(data.components[0].toJSON().components[1].accessory.media.url, `attachment://${id}.png`);
 }
 const replies = [];const i = {guildId:'art',guild:{id:'art'},channelId:'home',memberPermissions:{has:()=>false},reply:async v=>replies.push(v),deferReply:async()=>{},editReply:async v=>replies.push(v)};
 await views.handle(i,['turn',b.id,'0','flee'],async()=>{});
 assert.equal(replies[0].flags,32768|64);assert.equal(p.combat.battle,b);
 const confirm = replies[0].components[0].toJSON().components.at(-1).components[0].custom_id;
 combat.turn(p,b.id,0,'guard',Date.now(),rng);
 await views.handle(i,confirm.split(':').slice(2),async()=>{});
 assert.equal(p.combat.battle,b);assert.equal(p.combat.losses,0);
 await views.handle(i,['retreat-confirm',b.id,'1'],async()=>{});
 assert.equal(replies.at(-1).flags,32768);assert.equal(replies.at(-1).content,null);assert.equal(p.combat.losses,1);
 const won=views.result(p,{won:true,enemy:'Test',xp:90,cookies:8,item:'charm_epic'});
 assert.equal(won.components[0].toJSON().accent_color,0xb17be8);assert.equal(won.files[0].name,'charm_epic.png');
});

test('Kâbus Baron ekipmana uyum sağlar, normal bosslar ekipmanı etkisizleştirmez', () => {
 const p=pet('nightmare-scale',4900),base=combat.enemyStats(p,'nightmare'),normal=combat.enemyStats(p,'baron'),c=combat.ensure(p);
 c.inventory.void_staff=1;c.equipped.weapon='void_staff';c.skills.power=10;c.skills.sorcery=10;
 const equipped=combat.enemyStats(p,'nightmare');assert.ok(equipped.hp>base.hp);
 assert.deepEqual(combat.enemyStats(p,'baron'),normal);
 combat.start(p,'nightmare',now);assert.equal(views.battle(p).files[1].name,'sru_baron.png');
 const enemy=structuredClone(c.battle.enemy);p.xp+=1000;assert.deepEqual(c.battle.enemy,enemy);
});
test('Savaş menüsü macera engelini ve gerçek dönüş zamanını gösterir', () => {
 const p=pet('trip-reason',100);p.trip={endsAt:now+60000};
 const content=JSON.stringify(views.encounters(p).components[0].toJSON());assert.match(content,/Poro macerada/);assert.ok(content.includes(String(Math.floor(p.trip.endsAt/1000))));assert.ok(!content.includes('NaN'));
});

test('Eski savaş güvenle kapanır, kaynak iadesi bir kez yapılır; eşya ve puanlar korunur',()=>{
 const p=pet('migration',400),c=combat.ensure(p);c.inventory.weapon_epic=2;c.skills.power=2;
 p.energy=50;p.food=50;c.lastBattle=now;c.battle={id:'old',expiresAt:now+60000};
 combat.ensure(p,now);assert.equal(c.battle,null);assert.equal(p.energy,65);assert.equal(p.food,55);assert.equal(c.losses,0);assert.equal(c.lastBattle,0);
 combat.ensure(p,now);assert.equal(p.energy,65);assert.equal(c.inventory.weapon_epic,2);assert.equal(c.skills.power,2);
});
test('Set bonusları yalnızca sahip olunan takılı parçalardan gelir; üretim kaynak tüketir',()=>{
 const p=pet('sets',3025),c=combat.ensure(p),base=combat.stats(p);
 for(const id of ['frost_wand','frost_robe','frost_orb']){c.inventory[id]=1;combat.equip(p,id);}
 let s=combat.stats(p);assert.equal(s.sets.frost,3);assert.equal(s.spell,base.spell+20+7+10);assert.equal(s.iceBonus,25);assert.equal(s.regen,1);
 combat.equip(p,'frost_orb');s=combat.stats(p);assert.equal(s.iceBonus,0);assert.equal(s.sets.frost,2);
 c.shards=45;assert.equal(combat.craft(p,'frost_orb'),null);assert.equal(c.shards,0);assert.equal(c.inventory.frost_orb,2);
 assert.match(combat.craft(p,'frost_orb'),/parçası/);
 const low=pet('craft-low');combat.ensure(low).shards=100;assert.match(combat.craft(low,'void_staff'),/12/);assert.equal(low.combat.shards,100);
});
function prepare(id,kind,turn){
 const p=pet(id,4900);combat.start(p,kind,now);const b=p.combat.battle;b.turn=turn;b.hp=b.stats.hp*10;b.stats.hp=b.hp;b.enemy.hp=b.enemy.maxHp=10000;return p;
}
test('Buz iyileşme kanalını keser; zırh kır kalkanı engeller ve açık hedef yaratır',()=>{
 const p=prepare('interrupt','ocean',2),b=p.combat.battle;b.enemy.hp=5000;
 combat.turn(p,b.id,b.turn,'ice',now,rng);assert.ok(b.enemy.hp<5000);assert.ok(b.exposed>0);assert.match(b.log.join(' '),/Kanal kesildi/);
 const q=prepare('shield','mountain',0),v=q.combat.battle;v.shield=100;
 combat.turn(q,v.id,0,'break',now,rng);assert.equal(v.shield,0);assert.equal(v.broken,3);assert.ok(v.exposed>0);
});
test('Arındır hasar birikimini temizler; manasız veya beklemede hamle tur tüketmez',()=>{
 const p=prepare('cleanse','baron',0),b=p.combat.battle;b.statuses={poison:3,burn:2};b.mana=3;
 assert.ok(combat.turn(p,b.id,0,'cleanse',now,rng).error);assert.equal(b.turn,0);assert.equal(b.statuses.poison,3);
 b.mana=10;combat.turn(p,b.id,0,'cleanse',now,rng);assert.deepEqual(b.statuses,{poison:0,burn:0});assert.equal(b.mana,6);
});
test('Sıyrıl infazı önler; düşük canla normal saldırı ölümcüldür',()=>{
 for(const action of ['attack','dodge']){
  const p=prepare('execute-'+action,'elder',2),b=p.combat.battle;b.hp=b.stats.hp*.25;
  const out=combat.turn(p,b.id,2,action,now,rng);
  assert.equal(!!out.result,!['dodge'].includes(action));
  if(out.result)assert.equal(out.result.won,false);
 }
});
test('İkinci faz ve öfke görünür; açık hedef ve savunma karşı saldırısı hasarı artırır',()=>{
 const p=prepare('phase','baron',24),b=p.combat.battle;b.enemy.hp=b.enemy.maxHp*.39;
 assert.equal(combat.telegraph(b).phase,2);assert.equal(combat.telegraph(b).enraged,true);
 const damages=[];
 for(const open of [false,true]){
  const q=prepare('window-'+open,'boss',open?2:0),v=q.combat.battle;
  const before=v.enemy.hp;combat.turn(q,v.id,v.turn,'attack',now,rng);damages.push(before-v.enemy.hp);
 }
 assert.ok(damages[1]>damages[0]*1.5);
});
test('Her bossun ekranı, bütün çanta yuvaları ve rehber Discord sınırlarına uyar',()=>{
 const p=pet('limits',10000),c=combat.ensure(p);for(const id of Object.keys(combat.items))c.inventory[id]=1;
 const viewsToCheck=[...Object.entries(combat.encounters).map(([id,e])=>views.encounters(p,e.group,id)),...Object.keys(combat.slots).flatMap(slot=>[views.bag(p,slot),views.bag(p,slot,true)]),...[0,1,2,3].map(views.guide)];
 const walk=n=>[n,...(n.components??[]).flatMap(walk),...(n.accessory?walk(n.accessory):[])];
 for(const v of viewsToCheck){
  const nodes=v.components.flatMap(x=>walk(x.toJSON()));assert.ok(nodes.length<=40);
  assert.ok(nodes.filter(x=>x.type===10).reduce((n,x)=>n+x.content.length,0)<=4000);
  for(const n of nodes)if(n.type===3)assert.ok(n.options.length<=25);
  for(const f of v.files)assert.ok(fs.statSync(f.attachment).size>100);
 }
});
test('Rehber sunucunun her kanalından açılır ve komut şemasında bulunur',async()=>{
 const replies=[],i={guildId:'guide',channelId:'anywhere',reply:async x=>replies.push(x)};
 await views.handle(i,['guide','0'],async()=>{});assert.equal(replies[0].flags,32768|64);
 assert.ok(require('../src/commands/poro').data.toJSON().options.some(x=>x.name==='rehber'));
});

function builtPet(id,set){
 const p=pet(id,4900),c=combat.ensure(p);let points=14;
 const order=set==='frost'?['sorcery','focus','vitality','warding']:['power','precision','vitality'];
 while(points-->0)c.skills[order[points%order.length]]++;
 for(const x of Object.values(combat.items))if(x.set===set){c.inventory[x.id]=1;c.equipped[x.slot]=x.id;c.upgrades[x.id]=3;}
 return p;
}
test('Bosslar saldırı spamini cezalandırır; aynı build doğru hamlelerle kazanabilir',()=>{
 const routes={
  elder:'guard,ice,guard,heal,ice,guard,ice,cleanse,heal,attack,ice,break,ice',
  baron:'dodge,ice,heal,ice,break,ice,dodge,ice,guard,ice',
  nightmare:'dodge,guard,dodge,ice,guard,ice,guard,guard,dodge,ice,guard,ice,guard,dodge,heal,ice,dodge,ice,guard,guard,dodge,ice,dodge,ice,dodge,ice',
 };
 for(const [kind,route] of Object.entries(routes)){
  for(const smart of [false,true]){
   const p=builtPet('strategy-'+kind+smart,'frost');assert.equal(combat.start(p,kind,now),null);
   const actions=smart?route.split(','):Array(60).fill('attack');
   for(const action of actions){const b=p.combat.battle;if(!b)break;assert.ok(!combat.turn(p,b.id,b.turn,action,now,rng).error);}
   assert.equal(p.combat.lastResult?.won,smart,kind);
  }
 }
 const p=builtPet('hunter-baron','hunter');combat.start(p,'baron',now);
 for(const a of 'guard,ice,guard,attack,break,ice,guard,attack,dodge,attack,break,attack'.split(',')){
  const b=p.combat.battle;if(!b)break;combat.turn(p,b.id,b.turn,a,now,rng);
 }
 assert.equal(p.combat.lastResult.won,true);
});
test('Görsel kaynaklar AI yerine izlenebilir Riot dosyalarına dayanır',()=>{
 const crypto=require('node:crypto'),folder=path.join(__dirname,'../assets/poro/riot');
 const manifest=JSON.parse(fs.readFileSync(path.join(folder,'sources.json')));
 for(const file of Object.values(combat.encounters).map(e=>e.asset+'.png').concat(Object.values(combat.items).map(e=>'item-'+e.riotId+'.png'))){
  assert.equal(manifest[file].creator,'Riot Games');assert.ok(manifest[file].url.startsWith('https://raw.communitydragon.org/'));
  assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(folder,file))).digest('hex'),manifest[file].sha256);
 }
});

test('Savaş klibi hamle bitince döngülü bekleyişe döner; kozmetik korunur',()=>{
 const draw=require('../src/utils/poro-card'),p=pet('combat-animation');p.accessory='bıyık';combat.start(p,'scout',now);
 let b=p.combat.battle;assert.ok(fs.readFileSync(draw(p).attachment).equals(fs.readFileSync(path.join(__dirname,'../assets/poro/battle/biyik-combat-idle.gif'))));
 combat.turn(p,b.id,0,'guard',Date.now(),rng);
 assert.ok(fs.readFileSync(draw(p).attachment).equals(fs.readFileSync(path.join(__dirname,'../assets/poro/battle/biyik-guard.gif'))));
 b.animationUntil=Date.now()-1;
 assert.ok(fs.readFileSync(draw(p).attachment).equals(fs.readFileSync(path.join(__dirname,'../assets/poro/battle/biyik-combat-idle.gif'))));
 const checks=JSON.parse(fs.readFileSync(path.join(__dirname,'../assets/poro/battle/checks.json')));
 assert.equal(Object.keys(checks).length,45);
 for(const [key,check] of Object.entries(checks)){assert.ok(check.seamMean<=1);assert.equal(check.loop,key.endsWith('combat-idle'));assert.ok(check.bytes<1000000);}
});
