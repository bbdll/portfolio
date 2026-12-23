const { ActionRowBuilder, ButtonBuilder, ButtonStyle, StringSelectMenuBuilder, ChannelType, PermissionFlagsBits: P, ContainerBuilder, TextDisplayBuilder, MediaGalleryBuilder, MediaGalleryItemBuilder, MessageFlags, escapeMarkdown } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { say, fail } = require('../utils/helpers');
const state = require('./poro-state');
const draw = require('../utils/poro-card');
const quiz = require('./poro-quiz');
const combat = require('./poro-combat');
const combatUI = require('./poro-combat-ui');
const installing = new Set(), refreshing = new Map();
const careActions = new Set(['besle', 'oyna', 'sev', 'temizle', 'uyut', 'macera']);
const menuActions = new Set(['macera-bilgi', 'canta', 'beceriler', 'dolap', 'hedefler', 'siralama', 'rehber', 'yenile']);
const relative = (ms) => `<t:${Math.floor(ms / 1000)}:R>`;

function needs(p) {
  const choices = [
    { value: p.food, action: 'besle', text: 'Karnı aç. Bir kurabiye ver.' },
    { value: p.joy, action: 'oyna', text: 'Bir tur kartopu iyi gider.' },
    { value: p.energy, action: 'uyut', text: 'Yoruldu. Biraz uyusun.' },
    { value: p.clean, action: 'temizle', text: 'Tüylerini tarama zamanı.' },
  ];
  const need = p.food < 10 ? choices[0] : p.energy < 20 ? choices[2] : choices.sort((a, b) => a.value - b.value)[0];
  return need.action === 'besle' && p.biscuits === 0
    ? { ...need, action: 'odul', text: 'Kavanoz boş. Günlük +5 ile doldur.' }
    : need;
}
function goals(p) {
  const c = state.community(p);
  return [
    `**${Math.min(10, c.cares)}/10** bakım`,
    `**${Math.min(3, c.helpers.length)}/3** yardımcı`,
    `**${Math.min(3, c.quizzes)}/3** doğru cevap`,
    c.claimed ? '\nÖdül alındı: 20 kurabiye ve 50 XP.' : '\nÖdül: 20 kurabiye ve 50 XP.',
    'Hedefler Varşova saatiyle gece yarısı yenilenir.',
  ].join('\n');
}

function render(p) {
  if (combat.ensure(p).battle) return combatUI.battle(p);

  const level = state.level(p), previous = (level - 1) ** 2 * 25, next = level ** 2 * 25;
  const visual = draw(p), now = Date.now(), need = needs(p);
  const busy = Boolean(p.trip || p.sleepUntil > now);
  const status = p.trip ? `Macerada · Dönüş ${relative(p.trip.endsAt)}`
    : p.sleepUntil > now ? `Uyuyor · Uyanış ${relative(p.sleepUntil)}`
    : need.value < 40 ? need.text : 'Keyfi yerinde.';
  const outfit = p.accessory === 'yok' ? '' : ` · ${state.accessories[p.accessory]}`;
  const button = (action, label) => new ButtonBuilder().setCustomId(`e:${action}`).setLabel(label)
    .setStyle(!busy && need.value < 40 && action === need.action ? ButtonStyle.Primary : ButtonStyle.Secondary)
    .setDisabled(busy && careActions.has(action));
  const vitals = `Tokluk **${Math.round(p.food)}** · Neşe **${Math.round(p.joy)}**\nEnerji **${Math.round(p.energy)}** · Temizlik **${Math.round(p.clean)}**`;
  const menu = new StringSelectMenuBuilder().setCustomId('e:menu').setPlaceholder('Macera, çanta ve diğerleri').addOptions(
    { label: 'Macera', value: 'macera-bilgi', description: level < 3 ? '3. seviyede açılır' : 'Koşulları ve dönüş ödülünü gör' },
    { label: 'Çanta', value: 'canta', description: 'Ekipman, eşya ve demirci' },
    { label: 'Beceriler', value: 'beceriler', description: `${combat.points(p)} boş puan` },
    { label: 'Dolap', value: 'dolap' },
    { label: 'Günlük hedefler', value: 'hedefler', description: state.community(p).claimed ? 'Ödül alındı' : 'Ortak ilerlemeyi gör' },
    { label: 'Bakım sıralaması', value: 'siralama' },
    { label: 'Rehber', value: 'rehber' },
    { label: 'Paneli yenile', value: 'yenile' },
  );
  const card = new ContainerBuilder().setAccentColor(0x8ab7c8)
    .addTextDisplayComponents(new TextDisplayBuilder().setContent(`## ${escapeMarkdown(p.name)}\n-# Sv. ${level} · ${p.xp - previous}/${next - previous} XP · ${state.traits[p.trait]}${outfit}`))
    .addTextDisplayComponents(new TextDisplayBuilder().setContent(`**${status}**\n${vitals}\n**${p.biscuits} kurabiye**`))
    .addActionRowComponents(
      new ActionRowBuilder().addComponents(button('besle', 'Besle'), button('oyna', 'Kartopu'), button('uyut', 'Uyut'), button('temizle', 'Tara')),
      new ActionRowBuilder().addComponents(button('sev', 'Sev'), button('odul', 'Günlük +5'), button('oyun', 'Soru çöz'), button('savas', 'Savaş')),
      new ActionRowBuilder().addComponents(menu),
    )
    .addMediaGalleryComponents(new MediaGalleryBuilder().addItems(new MediaGalleryItemBuilder().setURL(`attachment://${visual.name}`).setDescription(`${p.name}, Sonsuz Uçurum köprüsünde.`)))
    .addTextDisplayComponents(new TextDisplayBuilder().setContent(`-# ${p.log}\n-# Poro ve ARAM: Riot Games · Model aktarımı: Khada`));
  return { flags: MessageFlags.IsComponentsV2, files: [visual], attachments: [], components: [card], allowedMentions: { parse: [] } };
}

function refresh(guild) {
  const active = refreshing.get(guild.id);
  if (active) {
    active.pending = true;
    return active.promise;
  }
  const p = store.guild(guild.id).poro;
  if (!p?.channelId || !p.messageId) return Promise.resolve();

  const job = { pending: false };
  job.promise = Promise.resolve().then(async () => {
    try {
      const channel = await guild.channels.fetch(p.channelId);
      const message = await channel.messages.fetch(p.messageId);
      do {
        job.pending = false;
        await message.edit({ ...render(state.get(guild.id)), content: null, embeds: [] });
      } while (job.pending);
    } finally {
      refreshing.delete(guild.id);
    }
  });
  refreshing.set(guild.id, job);
  return job.promise;
}
async function install(guild) {
  if (installing.has(guild.id)) throw Error('Poro yuvası zaten kuruluyor. Biraz sonra tekrar dene.');
  installing.add(guild.id);
  try {
    const p = state.get(guild.id);
    let channel;
    if (p.channelId) { try { channel = await guild.channels.fetch(p.channelId); } catch (err) { if (err.code !== 10003) throw err; } }
    if (!channel) {
      await guild.channels.fetch();
      channel = guild.channels.cache.find((c) => c.name === 'poro-yuvasi' && c.type === ChannelType.GuildText);
      channel ??= await guild.channels.create({ name: 'poro-yuvasi', type: ChannelType.GuildText, topic: 'Poro’ya bakmak, soru çözmek veya savaşmak için sabit paneli aç. Rehber: /poro rehber', reason: 'Sunucu sahibinin istediği ortak Poro yuvası' });
      p.channelId = channel.id; p.messageId = null; store.flush();
    }
    let message;
    if (p.messageId) { try { message = await channel.messages.fetch(p.messageId); } catch (err) { if (err.code !== 10008) throw err; } }
    if (message) await message.edit({...render(p),content:null,embeds:[]});
    else { message = await channel.send(render(p)); p.messageId = message.id; store.flush(); }
    if(!message.pinned) await message.pin('Poro yuvasının kalıcı bakım paneli').catch(()=>{});
    return message.url;
  } finally { installing.delete(guild.id); }
}
function ranking(p) {
  const score = (u) => u.points + (u.quizWins ?? 0);
  const sorted = Object.entries(p.users).filter(([, u]) => score(u) > 0).sort((a, b) => score(b[1]) - score(a[1])).slice(0, 10);
  return { embeds: [ui.panel({ title: 'Bakım sıralaması', description: sorted.length ? sorted.map(([id, u], n) => `${n + 1}. <@${id}> · ${u.points} bakım${u.quizWins ? ` · ${u.quizWins} doğru` : ''}`).join('\n') : 'Sıralama ilk bakım veya doğru cevapla başlar.' })], allowedMentions: { parse: [] } };
}

function adventure(p) {
  const now = Date.now();
  let blocked;
  if (p.combat?.battle) blocked = 'Poro şu an savaşıyor.';
  else if (p.trip) blocked = `Poro macerada. Dönüş ${relative(p.trip.endsAt)}.`;
  else if (p.sleepUntil > now) blocked = `Poro uyuyor. Uyanış ${relative(p.sleepUntil)}.`;
  else if (state.level(p) < 3) blocked = 'Macera 3. seviyede açılır.';
  else if (p.lastTrip && now - p.lastTrip < 6 * 3_600_000) blocked = `Yeni macera ${relative(p.lastTrip + 6 * 3_600_000)} açılır.`;
  else if (p.food < 50 || p.energy < 50 || p.clean < 30) blocked = 'Gerekli: 50 tokluk, 50 enerji ve 30 temizlik.';
  return {
    embeds: [ui.panel({ title: 'Macera', description: `${blocked ?? 'Poro yola çıkmaya hazır.'}\n\n30 dakika · 30 enerji ve 20 tokluk\nDönüşte **5 kurabiye ve 20 XP**${p.unlocked.length < Object.keys(state.accessories).length ? ', ayrıca sıradaki aksesuar' : ''}.` })],
    components: [new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId('e:macera').setLabel('Maceraya çık').setStyle(ButtonStyle.Primary).setDisabled(Boolean(blocked)))],
  };
}

async function handle(i, action) {
  const p = state.get(i.guildId);
  combat.ensure(p);
  if (action === 'rehber') return combatUI.handle(i, ['guide', '0'], refresh);
  if (!p.channelId) return say(i, fail('Önce bir yetkili /poro kur ile Poro yuvasını açmalı.'));
  if (['savas','canta','beceriler'].includes(action))return combatUI.handle(i,[{savas:'choose',canta:'bag',beceriler:'skills'}[action]],refresh);
  if (action === 'oyun') return quiz.open(i);
  if (action === 'hedefler') return say(i, ui.panel({ title: 'Günlük hedefler', description: goals(p) }));
  if (action === 'macera-bilgi') return say(i, adventure(p));
  if (action === 'dolap') return say(i, wardrobe(p));
  if (action === 'siralama') return say(i, ranking(p));
  if (action === 'durum') {
    const payload={...render(p),flags:MessageFlags.IsComponentsV2|MessageFlags.Ephemeral};
    return i.deferred||i.replied?i.followUp(payload):i.reply(payload);
  }
  if (i.channelId !== p.channelId) return say(i, fail(`Bakım için <#${p.channelId}> kanalına gel.`));
  if (action !== 'yenile') {
    const error = state.act(p, i.user.id, action);
    if (error) return say(i, fail(error));
    p.reaction = { mode: action === 'besle' ? 'eat' : action === 'oyna' ? 'play' : 'happy', until: Date.now() + 20_000 };
    store.save();
  }
  const receipt = p.log;
  await i.deferReply({ flags: 64 });
  try { await refresh(i.guild); }
  catch { return i.editReply({ content: action === 'yenile' ? 'Panel yenilenemedi. Bir yetkili `/poro kur` ile onarabilir.' : 'İşlem kaydedildi. Paneli onarmak için bir yetkili `/poro kur` kullanabilir.' }); }
  return i.editReply({ content: action === 'yenile' ? 'Poro’nun durumu yenilendi.' : receipt, allowedMentions: { parse: [] } });
}
function wardrobe(p) {
  const locked = Object.keys(state.accessories).filter((key) => !p.unlocked.includes(key));
  const description = [`**Şu an** · ${state.accessories[p.accessory]}`];
  if (locked.length) description.push(`İlk dört macerada birer aksesuar açılır. Sıradaki: ${state.accessories[locked[0]]}.`);
  const menu = new StringSelectMenuBuilder().setCustomId('e:look').setPlaceholder('Aksesuar seç').addOptions(
    p.unlocked.map(value => ({ label: value === 'yok' ? 'Aksesuarı çıkar' : state.accessories[value], value, default: p.accessory === value })),
  );
  return { embeds: [ui.panel({ title: 'Dolap', description: description.join('\n') })], components: [new ActionRowBuilder().addComponents(menu)], allowedMentions: { parse: [] } };
}
async function select(i,[action,...args]) {
  if(action==='rpg')return combatUI.handle(i,[...args,...i.values],refresh);
  if(action==='menu'){
    if(!menuActions.has(i.values[0]))return say(i,fail('Bu seçenek bulunamadı.'));
    return handle(i,i.values[0]);
  }
  if(action!=='look') return;
  const p=state.get(i.guildId), value=i.values[0];
  if(i.channelId!==p.channelId) return say(i,fail(`Aksesuar değiştirmek için <#${p.channelId}> kanalına gel.`));
  if(!p.unlocked.includes(value)) return say(i,fail('Bu aksesuar henüz açılmadı.'));
  if(p.lastOutfit && Date.now()-p.lastOutfit<60_000) return say(i,fail('Aksesuar değiştirmek için bir dakika bekle.'));
  p.accessory=value;p.lastOutfit=Date.now();store.save();
  await i.update(wardrobe(p));await refresh(i.guild);
}
async function execute(i) {
  const sub = i.options.getSubcommand();
  if (sub === 'macera') return handle(i, 'macera-bilgi');
  if (sub === 'kur' || sub === 'ayarla') {
    if (!i.memberPermissions?.has(P.ManageGuild)) return say(i, fail('Sunucuyu Yönet yetkisi gerekiyor.'));
    await i.deferReply({ flags: 64 });
    if (sub === 'kur') return i.editReply({ content: `Poro yuvası hazır: ${await install(i.guild)}` });
    const p = state.get(i.guildId), name = i.options.getString('isim')?.trim(), trait = i.options.getString('huy'), accessory = i.options.getString('aksesuar');
    if (name === '') return i.editReply({ content: 'İsim boş olamaz.' });
    if (accessory && !p.unlocked.includes(accessory)) return i.editReply({ content: 'Bu aksesuar henüz açılmadı. Poro maceralardan aksesuar getirir.' });
    if (name) p.name = name;
    if (trait) p.trait = trait;
    if (accessory) p.accessory = accessory;
    store.save();
    await refresh(i.guild);
    return i.editReply({ content: 'Poro ayarları güncellendi.' });
  }
  return handle(i, sub);
}
module.exports = { prefix: 'e', select, button: async (i, [action,...args]) => { if(action==='rpg')return combatUI.handle(i,args,refresh);if(action==='quiz'){if(await quiz.answer(i,args))await refresh(i.guild);return;}return handle(i,action); }, execute, render, install, refresh };
