const path = require('node:path');
const { ContainerBuilder, TextDisplayBuilder, SectionBuilder, ThumbnailBuilder, ActionRowBuilder, ButtonBuilder, ButtonStyle, StringSelectMenuBuilder, MediaGalleryBuilder, MediaGalleryItemBuilder, MessageFlags, PermissionFlagsBits: P, escapeMarkdown } = require('discord.js');
const combat = require('./poro-combat');
const state = require('./poro-state');
const store = require('../utils/store');
const draw = require('../utils/poro-card');
const { say, fail } = require('../utils/helpers');
const text = value => new TextDisplayBuilder().setContent(value);
const card = title => new ContainerBuilder().setAccentColor(0x8ab7c8).addTextDisplayComponents(text(`## ${title}`));
const button = (action,label,disabled=false,style=ButtonStyle.Secondary) => new ButtonBuilder().setCustomId(`e:rpg:${action}`).setLabel(label).setDisabled(disabled).setStyle(style);
const row = (...buttons) => new ActionRowBuilder().addComponents(...buttons);
const select = (action, placeholder, options) => new ActionRowBuilder().addComponents(
 new StringSelectMenuBuilder().setCustomId(`e:rpg:${action}`).setPlaceholder(placeholder).addOptions(options),
);
const payload = (c,files=[]) => ({flags:MessageFlags.IsComponentsV2,components:[c],allowedMentions:{parse:[]},files,attachments:[]});
const colors = { common:0x9ca3af,rare:0x4c9be8,epic:0xb17be8,legendary:0xe7b44b };
const art = (id) => ({attachment:path.join(__dirname,'../../assets/poro/riot',combat.items[id]?`item-${combat.items[id].riotId}.png`:`${id}.png`),name:`${id}.png`});
const thumbnail = (body,id,description=id) => new SectionBuilder().addTextDisplayComponents(text(body)).setThumbnailAccessory(new ThumbnailBuilder().setURL(`attachment://${id}.png`).setDescription(description));
const labels = { hp:'can', attack:'saldırı', defense:'zırh', resist:'büyü direnci', mana:'mana', crit:'kritik', spell:'büyü gücü', penetration:'zırh delme', leech:'can çalma', regen:'mana yenileme', thorns:'yansıtma', healBonus:'iyileştirme', cleanseBonus:'arınma canı' };
const percentStats = new Set(['crit', 'leech']);
const attributes = (s) => Object.entries(s).filter(([key, value]) => labels[key] && value)
 .map(([key, value]) => `+${percentStats.has(key) ? '%' : ''}${value} ${labels[key]}`).join(' · ');
const itemName = (p,id) => combat.items[id].name+(combat.ensure(p).upgrades[id]?` +${p.combat.upgrades[id]}`:'');
const summary = s => `${s.hp} can · ${s.mana} mana · ${s.attack} saldırı${s.spell ? ` · ${s.spell} büyü gücü` : ''}`;
const suggestedMoves = {
 heavy: ['guard'], blast: ['dodge', 'guard'], poison: ['cleanse', 'guard'], burn: ['cleanse', 'dodge', 'guard'],
 shield: ['break'], drain: ['ice'], shock: ['ice', 'guard'], vulnerable: ['ice', 'attack'],
 swarm: ['guard'], execute: ['dodge'],
};
function battle(p) {
 const b = combat.ensure(p).battle, tell = combat.telegraph(b), encounter = combat.encounters[b.kind], visual = draw(p);
 const actionState = {
  attack: { label: 'Vur', gain: 1 + b.stats.regen },
  guard: { label: 'Savun', gain: 3 + b.stats.regen },
  ice: { label: 'Buz', cost: 4 },
  break: { label: 'Zırh kır', cost: 3 },
  dodge: { label: 'Sıyrıl', cost: 2 },
  heal: { label: 'İyileş', cost: 5, blocked: b.hp >= b.stats.hp },
  cleanse: { label: 'Arındır', cost: 4, blocked: !(b.statuses.poison || b.statuses.burn) },
 };
 const disabled = (key) => {
  const a = actionState[key];
  return a.blocked || b.mana < (a.cost ?? 0) || b.turn < (b[`${key}Ready`] ?? 0);
 };
 const suggested = (suggestedMoves[tell.key] ?? []).find(key => !disabled(key)) ?? 'attack';
 const turnButton = (key) => {
  const a = actionState[key], wait = (b[`${key}Ready`] ?? 0) - b.turn;
  const gain = a.gain ? Math.min(a.gain, b.stats.mana - b.mana) : 0;
  const detail = wait > 0 ? ` ${wait} tur` : a.cost ? ` −${a.cost}` : gain > 0 ? ` +${gain}` : '';
  return button(`turn:${b.id}:${b.turn}:${key}`, a.label + detail, Boolean(disabled(key)), key === suggested ? ButtonStyle.Primary : ButtonStyle.Secondary);
 };
 const round = [`Tur ${b.turn + 1}`, ...(tell.phase === 2 ? ['Faz 2'] : []), ...(tell.enraged ? ['Öfkeli'] : tell.turnsLeft !== null ? [`Öfkeye ${tell.turnsLeft} tur`] : [])];
 const enemyEffects = [b.shield && `${b.shield} kalkan`, b.broken && `Kırık zırh ${b.broken} tur`, b.exposed && `Açık hedef ${b.exposed} tur`].filter(Boolean);
 const poroEffects = [b.statuses.poison && `Zehir ${b.statuses.poison}/3`, b.statuses.burn && `Yanma ${b.statuses.burn}/3`, b.counter && 'Karşı vuruş hazır'].filter(Boolean);
 const c = card(`${escapeMarkdown(p.name)} vs ${b.enemy.name}`).setAccentColor(tell.phase === 2 ? 0xc75a66 : 0x8ab7c8)
  .addSectionComponents(thumbnail(`-# ${round.join(' · ')}\n**Sırada: ${tell.name}**\n${tell.hint}\n**Düşman** · ${b.enemy.hp}/${b.enemy.maxHp} can${enemyEffects.length ? `\n-# ${enemyEffects.join(' · ')}` : ''}`, encounter.asset, encounter.name))
  .addTextDisplayComponents(text(`**Poro** · ${b.hp}/${b.stats.hp} can · ${b.mana}/${b.stats.mana} mana${poroEffects.length ? `\n-# ${poroEffects.join(' · ')}` : ''}`))
  .addActionRowComponents(row(...['attack', 'guard', 'ice', 'dodge'].map(turnButton)))
  .addActionRowComponents(row(...['break', 'heal', 'cleanse'].map(turnButton), button(`retreat:${b.id}:${b.turn}`, 'Çekil')))
  .addActionRowComponents(row(button('guide:1', 'Hamle rehberi')))
  .addMediaGalleryComponents(new MediaGalleryBuilder().addItems(new MediaGalleryItemBuilder().setURL(`attachment://${visual.name}`).setDescription('Poro savaşta')));
 if (b.turn > 0 && b.log.length) c.addTextDisplayComponents(text(`-# Son tur: ${b.log.join(' ')}`));
 return payload(c, [visual, art(encounter.asset)]);
}
const groups={camps:'Orman',void:'Hiçlik',dragons:'Ejderler',epic:'Bosslar'};
function encounters(p,group='camps',selected) {
 if (!Object.hasOwn(groups, group)) group = 'camps';
 const list = Object.entries(combat.encounters).filter(([, e]) => e.group === group);
 const key = list.some(([k]) => k === selected) ? selected : list[0][0];
 const e = combat.encounters[key], enemy = combat.enemyStats(p, key), c = combat.ensure(p), now = Date.now();
 let blocked;
 if (c.battle) blocked = 'Ortak panelde bir savaş sürüyor.';
 else if (p.trip) blocked = `Poro macerada. Dönüş <t:${Math.floor(p.trip.endsAt / 1000)}:R>.`;
 else if (p.sleepUntil > now) blocked = `Poro uyuyor. Uyanış <t:${Math.floor(p.sleepUntil / 1000)}:R>.`;
 else if (combat.level(p) < e.level) blocked = `Bu düşman ${e.level}. seviyede açılır.`;
 else if (p.food < 20 || p.energy < 25) blocked = 'En az 20 tokluk ve 25 enerji gerekiyor.';
 else if (c.lastBattle && now - c.lastBattle < combat.COOLDOWN) blocked = `Yeni savaş <t:${Math.floor((c.lastBattle + combat.COOLDOWN) / 1000)}:R>.`;
 const shards = (e.group === 'camps' ? 3 : e.group === 'epic' ? 12 : 7) + (c.kills[key] ? 0 : 5);
 const panel = card('Savaş')
  .addActionRowComponents(row(...Object.entries(groups).map(([k, label]) => button(`browse:${k}`, label, k === group))))
  .addActionRowComponents(select('enemy', 'Düşman seç', list.map(([k, x]) => ({ label: x.name, value: k, default: k === key, description: `En az Sv. ${x.level} · ${c.kills[k] ?? 0} zafer` }))))
  .addSectionComponents(thumbnail(`**${e.name}**\n${enemy.hp} can · ${enemy.attack} saldırı\n${enemy.defense} zırh · ${enemy.resist} direnç\n${e.hint}`, e.asset, e.name))
  .addTextDisplayComponents(text(`**Zafer:** ${e.xp} XP · ${e.cookies} kurabiye · ${shards} parça\n${e.drop === 100 ? 'Eşya garantili' : `%${e.drop} eşya şansı`}${c.kills[key] ? '' : ' · İlk zafer bonusu dahil'}`))
  .addTextDisplayComponents(text(`-# ${blocked ?? 'Giriş bedeli: 15 enerji, 5 tokluk.'}`))
  .addActionRowComponents(row(button(`start:${key}`, 'Savaşa gir', Boolean(blocked), ButtonStyle.Primary), button('guide:0', 'Rehber'), button('bag', 'Çanta')));
 return payload(panel, [art(e.asset)]);
}
function bag(p,slot='weapon',forge=false) {
 if (!Object.hasOwn(combat.slots, slot)) slot = 'weapon';
 const c = combat.ensure(p), s = combat.stats(p);
 const equipped = Object.entries(combat.slots).map(([key, name]) => {
  const id = c.equipped[key];
  return `**${name}** · ${combat.items[id] && c.inventory[id] > 0 ? itemName(p, id) : 'Boş'}`;
 });
 const choices = Object.values(combat.items).filter(x => x.slot === slot && (forge || c.inventory[x.id] > 0));
 const panel = card(forge ? 'Demirci' : 'Çanta').addTextDisplayComponents(text(`**${c.shards} buz parçası**${forge ? '' : `\n${summary(s)}`}`));
 if (!forge) {
  panel.addTextDisplayComponents(text(equipped.join('\n')));
  const sets = Object.entries(s.sets).map(([key, n]) => `${combat.sets[key].name} ${n}/3`);
  if (sets.length) panel.addTextDisplayComponents(text(`-# ${sets.join(' · ')}`));
 }
 if (c.battle) panel.addTextDisplayComponents(text('-# Eşyaları savaş bittikten sonra değiştirebilirsin.'));
 panel.addActionRowComponents(row(...Object.entries(combat.slots).map(([key, name]) => button(`${forge ? 'forge' : 'bag'}:${key}`, name, key === slot))));
 if (choices.length) {
  panel.addActionRowComponents(select('inspect', forge ? 'Üretilecek eşya' : 'Eşya seç', choices.map(x => ({
   label: itemName(p, x.id), value: x.id,
   description: `${combat.rarities[x.rarity]} · ${forge ? `${craftCost[x.rarity]} parça` : `${c.inventory[x.id]} adet`}${c.equipped[slot] === x.id ? ' · Takılı' : ''}`,
  }))));
 } else panel.addTextDisplayComponents(text('Bu yuvada eşya yok. Ganimet için savaş veya Demirci’yi aç.'));
 panel.addActionRowComponents(row(button(forge ? `bag:${slot}` : `forge:${slot}`, forge ? 'Çanta' : 'Demirci'), button('guide:2', 'Eşya rehberi')));
 return payload(panel);
}
const craftCost = { common: 5, rare: 15, epic: 45, legendary: 90 };
const craftLevel = { common: 1, rare: 3, epic: 7, legendary: 12 };
function inspect(p,id){
 const c = combat.ensure(p), item = combat.items[id];
 if (!item) return null;
 const rank = c.upgrades[id] ?? 0, equipped = c.equipped[item.slot] === id, count = c.inventory[id] ?? 0, busy = Boolean(c.battle);
 const cost = craftCost[item.rarity], level = craftLevel[item.rarity], upgradeCost = (rank + 1) * 5;
 const set = combat.sets[item.set];
 const details = [`${combat.rarities[item.rarity]} · ${combat.slots[item.slot]} · ${count} adet${equipped ? ' · Takılı' : ''}`];
 const bonus = attributes(combat.itemStats(p, id));
 if (bonus) details.push(`**${bonus}**`);
 if (set) details.push(`${set.name}\n-# 2 parça: ${set.two}\n-# 3 parça: ${set.three}`);
 const costs = [rank >= 3 ? 'Geliştirme: +3 üst sınır' : `Geliştirme: ${upgradeCost} parça`, `Üretim: ${cost} parça · Sv. ${level}`];
 if (count > 1) costs.push(`Fazla kopya: +${item.shards} parça`);
 const panel = card(itemName(p, id)).setAccentColor(colors[item.rarity])
  .addSectionComponents(thumbnail(details.join('\n'), id, item.name))
  .addTextDisplayComponents(text(`${costs.join('\n')}\n-# Çantada ${c.shards} parça${busy ? ' · Savaş sürüyor' : ''}`));
 const actions = [];
 if (count) actions.push(button(`equip:${id}`, equipped ? 'Çıkar' : 'Kuşan', busy, ButtonStyle.Primary));
 if (equipped && rank < 3) actions.push(button(`upgrade:${id}`, 'Geliştir', busy || c.shards < upgradeCost));
 if (count > 1) actions.push(button(`salvage:${id}`, 'Parçala', busy));
 actions.push(button(`craft:${id}`, 'Üret', busy || c.shards < cost || combat.level(p) < level, count ? ButtonStyle.Secondary : ButtonStyle.Primary));
 panel.addActionRowComponents(row(...actions), row(button(`bag:${item.slot}`, 'Çanta'), button(`forge:${item.slot}`, 'Demirci')));
 return payload(panel, [art(id)]);
}
function result(p,outcome){
 const item=combat.items[outcome.item],visual=draw(p);
 const panel=card(outcome.won?`Zafer · ${outcome.enemy}`:'Savaş bitti').setAccentColor(item?colors[item.rarity]:outcome.won?0x65b987:0xc86b6b)
 .addTextDisplayComponents(text(outcome.won?`**+${outcome.xp} XP · +${outcome.cookies} kurabiye · +${outcome.shards??0} buz parçası**${outcome.first?'\nİlk zafer bonusu dahil.':''}`:outcome.reason));
 if(item)panel.addSectionComponents(thumbnail(`**${itemName(p,item.id)}**\n${combat.rarities[item.rarity]} · ${attributes(combat.itemStats(p,item.id))}\nÇantaya eklendi.`,item.id,item.name));
 panel.addActionRowComponents(row(button('bag','Çanta'),button('choose','Savaş menüsü')))
  .addMediaGalleryComponents(new MediaGalleryBuilder().addItems(new MediaGalleryItemBuilder().setURL(`attachment://${visual.name}`).setDescription(outcome.won?'Poro zafer sevinci':'Poro dinleniyor')));
 return payload(panel,[...(item?[art(item.id)]:[]),visual]);
}
function skills(p,admin){
 const c = combat.ensure(p), points = combat.points(p);
 const list = Object.entries(combat.skills);
 const available = list.filter(([key]) => c.skills[key] < 10);
 const panel = card('Beceriler').addTextDisplayComponents(text(`**${points} boş puan** · Seviye başına 1 puan\n\n${list.map(([key, s]) => `${s.name} **${c.skills[key]}/10**`).join('\n')}`));
 if (c.battle) panel.addTextDisplayComponents(text('-# Becerileri savaş bittikten sonra değiştirebilirsin.'));
 else if (points && available.length) panel.addActionRowComponents(select('skill', 'Bir beceri seç', available.map(([key, s]) => ({ label: s.name, value: key, description: s.description }))));
 const actions = [button('guide:2', 'Beceri rehberi')];
 if (admin && Object.values(c.skills).some(Boolean)) actions.push(button('reset-check', 'Puanları iade et', Boolean(c.battle) || p.biscuits < 10));
 panel.addActionRowComponents(row(...actions));
 return payload(panel);
}
const lessons=[
 ['Poro’ya başla', '**Bakım:** Sabit panelde öne çıkan düğmeyi kullan. **Günlük +5** ve **Soru çöz** ile kurabiye kazan.\n\n**İlk savaş:** En az 20 tokluk ve 25 enerjiyle **Savaş → Orman → Alacakurt**. Her tur ilk geçerli hamle işlenir. Ganimeti **Çanta**’dan kuşan.\n\nSavaş 15 enerji ve 5 tokluk harcar. 20 dakika hamle yapılmazsa biter.'],
 ['Hamleler', '**Vur** · Fiziksel hasar, +1 mana.\n**Savun** · Hasarı azaltır, +3 mana, sonraki vuruşa +%30.\n**Buz** · 4 mana. Can çekmeyi ve elektrik yükünü keser.\n**Zırh kır** · 3 mana. Kalkanı kırar, zırhı 3 tur düşürür.\n**Sıyrıl** · 2 mana. Hasarın %90’ını ve infazı önler.\n**İyileş** · 5 mana. Can yeniler.\n**Arındır** · 4 mana. Zehri ve yanmayı temizler, can yeniler.\n\nÖne çıkan düğme o tur için bir öneri. Düğmedeki + ve − mana değişimini gösterir.'],
 ['Eşya ve beceriler', '**Beceriler:** Seviye başına 1 puan. Dayanıklılık canı, Güç normal vuruşu, Büyücülük buz saldırısını artırır.\n**Çanta:** Silah, zırh ve tılsım kuşan. Aynı setin 2. ve 3. parçası bonus açar.\n**Demirci:** Buz parçasıyla eşya üret, takılı eşyayı +3’e çıkar veya fazla kopyaları parçala.\n\nDayanıklılık için Muhafız veya Diken, büyü için Buz büyücüsü veya Fırtına setini dene.'],
 ['Bosslar', '**Alamet:** Göz açılınca vur. **Dağ:** Zırh kır. **Okyanus:** Can çekmeyi Buz ile kes.\n**Alev ve Kimya:** Yanmayı ya da zehri arındır. **Bulut:** Patlamadan sıyrıl. **Hextech:** Yükü Buz ile kes.\n**Kadim:** %30 can altındayken infazdan sıyrıl. **Baron:** Patlama, zehir ve can çekmeye dikkat et.\n\nBoss %40 cana inince ikinci faza geçer. Öfke başladıktan sonra hasarı her tur artar. Kâbus Baron ekipmana da uyum sağlar.'],
];
function guide(page=0){
 page=Math.max(0,Math.min(lessons.length-1,Math.trunc(Number(page))||0));const [title,body]=lessons[page];
 return payload(card(title).addTextDisplayComponents(text(`-# Poro rehberi · ${page + 1}/${lessons.length}\n\n${body}`))
  .addActionRowComponents(row(button(`guide:${page - 1}`, 'Önceki', page === 0), button(`guide:${page + 1}`, 'Sonraki', page === lessons.length - 1), button('choose', 'Savaş'))));
}
function reply(i,body){const data={...body,flags:MessageFlags.IsComponentsV2|MessageFlags.Ephemeral};return i.replied||i.deferred?i.followUp(data):i.reply(data);}
const navigate = (i, view) => i.message?.flags?.has(MessageFlags.Ephemeral) ? i.update(view) : reply(i, view);
const animationTimers=new Map();
function settleAnimation(guild,refresh,delay=2400){
 const old=animationTimers.get(guild.id);if(old)clearTimeout(old);
 const timer=setTimeout(()=>{animationTimers.delete(guild.id);refresh(guild).catch(err=>console.error('[poro-animation]',err.message));},delay);
 timer.unref?.();animationTimers.set(guild.id,timer);
}
async function handle(i,[action,...args],refresh){
 if(action==='guide')return navigate(i,guide(args[0]));
 const p=state.get(i.guildId),c=combat.ensure(p);store.save();
 if(i.channelId!==p.channelId)return say(i,fail(`Savaş ve ekipman için <#${p.channelId}> kanalına gel.`));
 const admin=i.memberPermissions?.has(P.ManageGuild)??false;
 if(action==='choose')return navigate(i,c.battle?battle(p):encounters(p));
 if(action==='browse')return i.update(encounters(p,args[0]));
 if(action==='enemy'){const e=combat.encounters[args[0]];return e?i.update(encounters(p,e.group,args[0])):say(i,fail('Düşman bulunamadı.'));}
 if(action==='bag'||action==='forge')return navigate(i,bag(p,args[0],action==='forge'));
 if(action==='skills')return navigate(i,skills(p,admin));
 if(action==='inspect'){const data=inspect(p,args[0]);return data?i.update(data):say(i,fail('Eşya bulunamadı.'));}
 if(action==='skill'){
  const [key]=args;
  if(!Object.hasOwn(combat.skills,key))return say(i,fail('Beceri bulunamadı.'));
  const s=combat.skills[key];
  const view=card(s.name).addTextDisplayComponents(text(`${s.description}\n**${c.skills[key]}/10** · ${combat.points(p)} boş puan`))
   .addActionRowComponents(row(button(`learn:${key}`,'1 puan harca',!!c.battle||!combat.points(p)||c.skills[key]>=10,ButtonStyle.Primary),button('skills','Geri')));
  return navigate(i,payload(view));
 }
 if(action==='retreat'||(action==='turn'&&args[2]==='flee')){
  const [id,turn]=args;
  if(!c.battle||c.battle.id!==id||String(c.battle.turn)!==String(turn))return say(i,fail('Tur değişti. Güncel paneli kullan.'));
  return navigate(i,payload(card('Savaştan çekil')
   .addTextDisplayComponents(text('Savaş biter ve ödül alınmaz.'))
   .addActionRowComponents(row(button(`retreat-confirm:${id}:${turn}`,'Çekilmeyi onayla',false,ButtonStyle.Danger),button('choose','Geri')))));
 }
 if(action==='start'||action==='turn'||action==='retreat-confirm'){
  const outcome=action==='start'?{error:combat.start(p,args[0])}:combat.turn(p,args[0],args[1],action==='retreat-confirm'?'flee':args[2]);
  if(outcome.error)return say(i,fail(outcome.error));
  p.reaction={mode:outcome.result?.won?'happy':'play',until:Date.now()+20000};store.save();
  await i.deferReply({flags:MessageFlags.Ephemeral});
  const updated=await refresh(i.guild).then(()=>true,err=>{console.warn('[poro] panel yenilenemedi:',err.message);return false;});
  settleAnimation(i.guild,refresh,outcome.result?21000:2400);
  if(outcome.result)return i.editReply({...result(p,outcome.result),content:null,embeds:[]});
  const receipt=action==='start'?'Savaş başladı.':outcome.log;
  return i.editReply({content:updated?receipt:`${receipt}\nOrtak panel birazdan yenilenecek.`,allowedMentions:{parse:[]}});
 }
 if((action==='reset'||action==='reset-check')&&!admin)return say(i,fail('Becerileri sıfırlamak için Sunucuyu Yönet yetkisi gerekiyor.'));
 if(action==='reset-check')return navigate(i,payload(card('Beceri puanlarını iade et')
  .addTextDisplayComponents(text('Tüm harcanan puanlar iade edilir. Kavanozdan 10 kurabiye alınır.'))
  .addActionRowComponents(row(button('reset','10 kurabiye harca',!!c.battle||p.biscuits<10||!Object.values(c.skills).some(Boolean),ButtonStyle.Danger),button('skills','Geri')))));
 const operations={equip:combat.equip,salvage:combat.salvage,upgrade:combat.upgrade,learn:combat.learn,reset:combat.reset,craft:combat.craft};
 if(!operations[action])return say(i,fail('Bu işlem bulunamadı.'));
 const error=operations[action](p,args[0]);if(error)return say(i,fail(error));
 store.save();await i.update(['learn','reset'].includes(action)?skills(p,admin):inspect(p,args[0]));await refresh(i.guild);
}
module.exports={battle,encounters,bag,inspect,result,skills,guide,handle};
