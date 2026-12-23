const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'), os=require('node:os'), path=require('node:path');
process.env.BOT_DB_FILE=path.join(fs.mkdtempSync(path.join(os.tmpdir(),'poro-test-')),'db.json');
const state=require('../src/features/poro-state');
const poro=require('../src/features/poro');
const store=require('../src/utils/store');
const H=3600000;
function nodes(payload){
 const visit=c=>[c,...(c.components??[]).flatMap(visit),...(c.accessory?visit(c.accessory):[])];
 return payload.components.flatMap(c=>visit(c.toJSON()));
}

test('Ortak durum, azalma sınırları, kalıcılık ve sunucu ayrımı',()=>{
 const p=state.get('one',10*H); assert.equal(state.get('one',10*H),p);
 state.get('one',11*H); assert.equal(p.food,67); assert.equal(p.energy,78);
 assert.equal(state.get('other',11*H).food,70);
 state.get('one',1000*H); assert.equal(p.food,0); assert.equal(p.energy,0);
 store.flush(); assert.equal(JSON.parse(fs.readFileSync(process.env.BOT_DB_FILE)).guilds.one.poro.food,0);
});
test('Bakım, cooldown, tokken harcama yok, günlük ödül ve huy bonusu',()=>{
 const p=state.get('care',10*H); p.trait='obur';
 assert.equal(state.act(p,'u','besle',10*H),null); assert.equal(p.food,100); assert.equal(p.biscuits,19);
 assert.match(state.act(p,'u','oyna',10*H),/5 dakika/);
 assert.match(state.act(p,'v','besle',10*H),/tok/); assert.equal(p.biscuits,19);
 assert.equal(state.act(p,'u','odul',10*H),null); assert.equal(p.biscuits,24);
 assert.match(state.act(p,'u','odul',11*H),/24 saat/);
 assert.equal(state.act(p,'u','odul',34*H),null);
 assert.equal(p.users.u.points,1);
});
test('Uyku gerçek geçen zamana göre enerji verir ve yeniden başlatmada bitiş korunur',()=>{
 const p=state.get('sleep',10*H);p.energy=10;
 assert.equal(state.act(p,'u','uyut',10*H),null);
 assert.match(state.act(p,'v','besle',11*H),/uyuyor/);
 state.get('sleep',11*H); assert.equal(p.energy,50);
 state.get('sleep',13*H); assert.equal(p.energy,88);assert.equal(p.sleepUntil,null);
});
test('Macera koşulları, tek sefer ödül, aksesuar ve 6 saat sınırı',()=>{
 const p=state.get('trip',10*H);
 assert.match(state.act(p,'u','macera',10*H),/3. seviye/);
 p.xp=100; assert.equal(state.act(p,'u','macera',10*H),null);
 assert.match(state.act(p,'v','besle',10*H),/macerada/);
 const xp=p.xp, cookies=p.biscuits;
 state.get('trip',11*H); assert.equal(p.xp,xp+20);assert.equal(p.biscuits,cookies+5);assert.ok(p.unlocked.includes('atki'));
 state.get('trip',11*H);assert.equal(p.xp,xp+20);
 p.food=80;p.energy=80;assert.match(state.act(p,'v','macera',11*H),/6 saatte/);
});
test('Kart görselleri, bileşenler, büyüme ve aksesuarlar geçerli',()=>{
 const p=state.get('render',10*H);
 for(const accessory of Object.keys(state.accessories)){
  p.accessory=accessory;p.xp+=100;
  const payload=poro.render(p);assert.equal(payload.flags,32768);assert.ok(nodes(payload).length<=40);
  assert.ok(['GIF','PNG'].includes(fs.readFileSync(payload.files[0].attachment).subarray(payload.files[0].name.endsWith('gif')?0:1,payload.files[0].name.endsWith('gif')?3:4).toString()));
 }
});
test('Kurulum tekrarında aynı kanal/panel; panel silinirse onarılır',async()=>{
 let creates=0,sends=0,edits=0,missing=false;
 const msg={id:'msg',pinned:true,url:'https://discord.com/channels/test/channel/msg',edit:async()=>edits++};
 const ch={id:'channel',send:async()=>{sends++;missing=false;return msg;},messages:{fetch:async()=>{if(missing)throw Object.assign(Error(),{code:10008});return msg;}}};
 const guild={id:'setup',channels:{cache:{find:()=>null},fetch:async(id)=>id?ch:null,create:async()=>{creates++;return ch;}}};
 await poro.install(guild);await poro.install(guild);assert.equal(creates,1);assert.equal(sends,1);assert.equal(edits,1);
 missing=true;await poro.install(guild);assert.equal(sends,2);assert.equal(creates,1);
});
test('Panel gönderilirken gelen yeni bakım durumu da aynı panele yansır',async()=>{
 const p=state.get('refresh');Object.assign(p,{channelId:'home',messageId:'msg'});
 const shown=[];
 let release, firstEdit;
 const paused=new Promise(resolve=>{release=resolve;});
 const editing=new Promise(resolve=>{firstEdit=resolve;});
 const message={edit:async payload=>{
  shown.push(nodes(payload).map(c=>c.content??'').join('\n'));
  if(shown.length===1){firstEdit();await paused;}
 }};
 const guild={id:'refresh',channels:{fetch:async()=>({messages:{fetch:async()=>message}})}};
 const first=poro.refresh(guild);
 await editing;
 assert.equal(state.act(p,'u','odul'),null);
 const second=poro.refresh(guild);
 release();
 await Promise.all([first,second]);
 assert.match(shown[0],/20 kurabiye/);
 assert.match(shown.at(-1),/25 kurabiye/);
});
test('Yetkisiz ayar değişmez; yanlış kanalda bakım yapılamaz; aynı anda iki tıklama tek bakım',async()=>{
 const replies=[];const p=state.get('controls');p.channelId='home';
 const i={guildId:'controls',channelId:'elsewhere',user:{id:'u'},guild:{id:'controls'},options:{getSubcommand:()=> 'ayarla'},memberPermissions:{has:()=>false},reply:async(x)=>replies.push(x),deferReply:async()=>{},editReply:async(x)=>replies.push(x)};
 await poro.execute(i);assert.match(JSON.stringify(replies.at(-1)),/yetkisi/);
 await poro.button(i,['besle']);assert.equal(p.biscuits,20);
 i.channelId='home';await Promise.all([poro.button(i,['besle']),poro.button(i,['besle'])]);assert.equal(p.biscuits,19);assert.equal(p.users.u.points,1);
});
test('Gerçek model animasyonu bakım/uyku/macera ve büyümeye göre seçilir',()=>{
 const visual=require('../src/utils/poro-card');
 const p=state.get('animations');
 p.reaction={mode:'eat',until:Date.now()+20000};
 const eating=visual(p);assert.equal(eating.name,'poro.gif');assert.equal(fs.readFileSync(eating.attachment).subarray(0,3).toString(),'GIF');
 p.reaction.until=0;assert.notDeepEqual(visual(p).attachment,eating.attachment);
 p.sleepUntil=Date.now()+10000;assert.notDeepEqual(visual(p).attachment,eating.attachment);
});
test('Dolap kilitli aksesuarı takmaz, açık aksesuar seçilir ve yeniden tıklama sınırlıdır',async()=>{
 const p=state.get('closet');p.channelId='home';p.unlocked.push('atki');const replies=[];
 const i={guildId:'closet',guild:{id:'closet'},channelId:'home',values:['tac'],reply:async(x)=>replies.push(x),update:async(x)=>replies.push(x)};
 await poro.select(i,['look']);assert.equal(p.accessory,'yok');
 i.values=['atki'];await poro.select(i,['look']);assert.equal(p.accessory,'atki');
 i.values=['yok'];await poro.select(i,['look']);assert.equal(p.accessory,'atki');
});
test('Ortak günlük hedefler ödülü tek sefer verir ve Varşova gece yarısında yenilenir',()=>{
 const now=Date.parse('2026-10-22T12:00:00Z'),p=state.get('goals',now);
 for(let n=0;n<10;n++)state.contribute(p,'u'+n%3,'cares',now);
 for(let n=0;n<3;n++)state.contribute(p,'u'+n,'quizzes',now);
 assert.equal(p.community.claimed,true);assert.equal(p.biscuits,40);assert.equal(p.xp,50);
 state.contribute(p,'u','quizzes',now);assert.equal(p.xp,50);
 state.community(p,Date.parse('2026-10-22T22:01:00Z'));assert.equal(p.community.claimed,false);assert.equal(p.community.cares,0);
});
test('Poro soruları: doğru cevap tek ödül, yabancı yanıt yok, 15 dakika sınırı',async()=>{
 const quiz=require('../src/features/poro-quiz');const p=state.get('quiz');p.channelId='home';
 const replies=[];const i={guildId:'quiz',channelId:'home',user:{id:'u'},reply:async(x)=>replies.push(x),update:async(x)=>replies.push(x)};
 await quiz.open(i);const q=p.users.u.quiz;const cookies=p.biscuits;
 i.user.id='other';await quiz.answer(i,['u',q.id,String(q.correct)]);assert.equal(p.biscuits,cookies);
 i.user.id='u';await Promise.all([quiz.answer(i,['u',q.id,String(q.correct)]),quiz.answer(i,['u',q.id,String(q.correct)])]);
 assert.equal(p.biscuits,cookies+2);assert.equal(p.users.u.quizWins,1);assert.equal(p.community.quizzes,1);
 await quiz.open(i);assert.equal(p.users.u.quiz.id,q.id);assert.match(JSON.stringify(replies.at(-1)),/15 dakika/);
});
test('Panel kalan seviye XP’sini gösterir, uygulanabilir bakımı öne çıkarır ve uykuda bakımı kapatır',()=>{
 const p=state.get('panel-details');p.xp=100;p.food=80;p.joy=0;p.energy=10;p.clean=80;
 let panel=poro.render(p);
 assert.match(nodes(panel).map(c=>c.content??'').join('\n'),/0\/125 XP/);
 let buttons=nodes(panel).filter(c=>c.type===2);
 assert.equal(buttons.find(b=>b.custom_id==='e:uyut').style,1);
 p.food=0;p.biscuits=0;panel=poro.render(p);buttons=nodes(panel).filter(c=>c.type===2);
 assert.equal(buttons.find(b=>b.custom_id==='e:odul').style,1);
 p.sleepUntil=Date.now()+60000;buttons=nodes(poro.render(p)).filter(c=>c.type===2);
 assert.equal(buttons.find(b=>b.custom_id==='e:besle').disabled,true);
 assert.equal(buttons.find(b=>b.custom_id==='e:oyun').disabled,false);
});

test('Özel durum kartında V2 ve ephemeral bayrakları korunur; menü yetkisiz bakım çalıştırmaz',async()=>{
 const p=state.get('panel-private');p.channelId='home';const replies=[];
 const i={guildId:'panel-private',channelId:'home',user:{id:'u'},options:{getSubcommand:()=> 'durum'},reply:async x=>replies.push(x),values:['besle']};
 await poro.execute(i);assert.equal(replies.at(-1).flags,32768|64);assert.equal(replies.at(-1).embeds,undefined);
 await poro.select(i,['menu']);assert.equal(p.biscuits,20);
 i.values=['dolap'];await poro.select(i,['menu']);assert.equal(replies.at(-1).embeds[0].toJSON().title,'Dolap');
});
