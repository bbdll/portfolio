const { ActionRowBuilder, ButtonBuilder, ButtonStyle, PermissionFlagsBits: P, StringSelectMenuBuilder } = require('discord.js');
const crypto = require('node:crypto');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { account } = require('./economy');
const { say, unix } = require('../utils/helpers');
const { roleProblem } = require('./roles');
// Albümlerde dizi indeksi saklanıyor. Menü sırası değişse de kayıtlı kimlikler sabit kalır.
const stars = require('./constellation.json');
const order = [3, 1, 10, 6, 0, 7, 5, 2, 4, 8, 9, 11, 12, 13, 14];
const choices = order.map(value => ({ name: stars[value].name, value }));
const row = (...buttons) => new ActionRowBuilder().addComponents(...buttons);
const button = (key, text, prefix = 'w') => new ButtonBuilder().setStyle(ButtonStyle.Secondary).setLabel(text).setCustomId(`${prefix}:${key}`);
const quiet = { parse: [] };
const names = ['Ay tozu', 'Gün batımı', 'Gece yarısı'];
const prices = [3000, 6000, 10000];
const social = {
  hug: ['Sarılmak ister misin?', 'birbirine sarıldı.'],
  stargaze: ['Birlikte yıldızları izleyelim mi?', 'aynı anda bir yıldız kaydığını gördü.'],
  dream: ['Bu gece aynı rüyaya girelim mi?', 'rüyalarında ayın arka yüzünde buluştu.'],
  pat: ['Saçını okşayabilir miyim?', 'yan yana oturdu. Biri diğerinin saçını okşadı.'],
};
function book(g, id) {
  g.albums ??= {};
  return g.albums[id] ??= { owned: [], spirits: [], dry: 0, caught: 0 };
}
function page(title, description, components = [], color = 0xff9fbb) {
  return { embeds: [ui.panel({ title, description, color })], components, allowedMentions: quiet };
}
function shop(g) {
  const s = g.settings.sush;
  const select = new StringSelectMenuBuilder().setCustomId('w:choose').setPlaceholder('Renk seç · fiyatı gör');
  for (const { name, value } of choices) {
    select.addOptions({ label: name, value: String(value), description: `${ui.num(stars[value].price)} Wishlet` });
  }
  const lines = names.map((name, t) => {
    const group = [];
    for (const id of order) {
      const star = stars[id];
      if (star.price !== prices[t]) continue;
      const role = s.roles[id] ? `<@&${s.roles[id]}>` : star.name;
      group.push(role);
    }
    return `**${name}** · ${ui.num(prices[t])} Wishlet\n${group.join('  ')}`;
  });
  return page('Dilek dükkânı', `${lines.join('\n\n')}\n\n-# /gunluk ve /calis ile biriktir. Renkler kalıcıdır. Sadece ruhlar takas edilir.`, [row(select), row(button('odds', 'Dilek tut'), button('album', 'Albümüm'), button('adopt', 'Ruh sahiplen'), button('home', 'Koleksiyon ve ödüller', 'c'))]);
}
function reveal(id, title, details, components = []) {
  const star = stars[id];
  return page(`${title} · ${star.name}`, `${star.line}\n\n${details}`, components, parseInt(star.color.slice(1), 16));
}
function profile(g, user) {
  const a = book(g, user.id);
  const list = ids => ids.map(id => stars[id].name).join(' · ') || 'Henüz yok';
  const title = `${user.displayName} • dilek defteri`;
  const body = `**Renkler (${a.owned.length}/${stars.length})**\n${list(a.owned)}\n\n**Yıldız ruhları (${a.spirits.length}/${stars.length})**\n${list(a.spirits)}\n\n${a.caught} yıldız yakaladı. ${a.gifts ?? 0} hediye gönderdi.\n-# /adopt ile ruh bul, /trade ile takas et. /market liste ile renk seç.`;
  const favorite = a.favorite == null ? '' : `**Favori ruh** · ${stars[a.favorite].name}\n`;
  const wants = a.wants?.length ? `**Aradığı ruhlar** · ${list(a.wants)}\n` : '';
  return page(title, `${favorite}${wants}${favorite || wants ? '\n' : ''}${body}`);
}
// Tier weights apply to remaining tiers, not to individual characters.
function odds(a) {
  const pools = prices.map((price, t) => ({ weight: [72, 23, 5][t], ids: stars.flatMap((s, id) => s.price === price && !a.owned.includes(id) ? [id] : []) }));
  if (a.dry >= 4 && pools[2].ids.length) pools[0].weight = pools[1].weight = 0;
  for (const pool of pools) if (!pool.ids.length) pool.weight = 0;
  return { pools, total: pools.reduce((n, p) => n + p.weight, 0) };
}
function roll(a) {
  const { pools, total } = odds(a);
  if (!total) return null;
  let ticket = crypto.randomInt(total);
  for (const pool of pools) if ((ticket -= pool.weight) < 0) return pool.ids[crypto.randomInt(pool.ids.length)];
}
const snapshot = a => `${a.owned.length}-${a.dry}`;
function offer(i) {
  const g = store.guild(i.guildId);
  const a = book(g, i.user.id);
  const { pools, total } = odds(a);
  if (!total) return say(i, `Tüm renkler sende (${stars.length}/${stars.length}). Dükkândan istediğini takabilirsin.`);
  const lines = pools.map(({weight, ids}, t) => `${names[t]}: %${(weight / total * 100).toLocaleString('tr-TR', { maximumFractionDigits: 2 })} (${ids.length} kaldı)`);
  return say(i, page('Bir dilek tut', `3.000 Wishlet karşılığında sende olmayan bir renk açılır.\n\n${lines.join('\n')}\n\nAynı gruptaki renklerin şansı eşit. Dört dilekte Gece yarısı çıkmazsa beşincide garanti, o grupta renk kaldıysa.\nBakiye: ${ui.num(account(g, i.user.id).balance)} Wishlet`, [row(button(`roll:${i.user.id}:${snapshot(a)}`, '3.000 Wishlet harca'))]));
}
function unlock(g, uid, selected) {
  const a = book(g, uid);
  const id = selected ?? roll(a);
  if (id == null || !stars[id] || a.owned.includes(id)) return { error: 'Bu renk zaten albümünde.' };
  const cost = selected == null ? 3000 : stars[id].price;
  const acc = account(g, uid);
  if (acc.balance < cost) return { error: `${ui.num(cost - acc.balance)} Wishlet daha gerekiyor. /gunluk ödülüne baktın mı?` };
  acc.balance -= cost;
  a.owned.push(id);
  if (selected == null) a.dry = stars[id].price === 10000 ? 0 : a.dry + 1;
  return { id, balance: acc.balance };
}
function adopt(i) {
  const a = book(store.guild(i.guildId), i.user.id);
  const ids = stars.flatMap((s, id) => a.spirits.includes(id) ? [] : [id]);
  if (!ids.length) return say(i, 'Bütün ruhlar sende. /gift ile birine hediye verebilirsin.');
  if (a.next > Date.now()) return say(i, `Bir sonraki ruh <t:${unix(a.next)}:R> gelecek.`);
  const id = ids[crypto.randomInt(ids.length)];
  receive(a, id);
  a.next = Date.now() + 6 * 3_600_000;
  store.flush();
  return i.reply(reveal(id, 'Yeni ruh', `Albümün: ${a.spirits.length}/${stars.length}. Yeni ruh <t:${unix(a.next)}:R> gelecek.`));
}
function receive(a, id, position = a.spirits.length) {
  a.spirits.splice(position, 0, id);
  if (a.wants) a.wants = a.wants.filter(n => n !== id);
}
function giveAway(a, id) {
  // Elden çıkan ruh, benzersiz keşif sayısından düşmez.
  a.past ??= [];
  if (!a.past.includes(id)) a.past.push(id);
  const position = a.spirits.indexOf(id);
  a.spirits.splice(position, 1);
  if (a.favorite === id) delete a.favorite;
  return position;
}
function canExchange(from, to, { give, take, matched }) {
  if (matched && (!from.wants?.includes(take) || !to.wants?.includes(give) || from.favorite === give || to.favorite === take)) return false;
  return from.spirits.includes(give) && !to.spirits.includes(give) &&
    (take == null || (to.spirits.includes(take) && !from.spirits.includes(take)));
}
async function friend(i, pair) {
  const other = pair ? pair.user : i.options.getUser('user', true);
  if (other.bot || other.id === i.user.id || (!pair && !i.options.getMember('user'))) return say(i, 'Sunucudan başka bir üyeyi seç.');
  const g = store.guild(i.guildId);
  const uid = i.user.id;
  const me = book(g, uid);
  const action = pair ? 'trade' : i.commandName;
  const now = Date.now();
  if (me.socialUntil > now) return say(i, `Yeni daveti <t:${unix(me.socialUntil)}:R> gönderebilirsin.`);
  const offers = g.wishOffers ??= {};
  if (offers[uid]?.end > now) return say(i, 'Açık davetini önce iptal et veya yanıtı bekle.');
  const invite = { id: i.id, action, to: other.id, channel: i.channelId, end: now + 120000 };
  let title = social[action]?.[0];
  let text = `<@${uid}> ve <@${other.id}>`;
  if (action === 'gift' || action === 'trade') {
    if (pair) {
      invite.matched = true;
      invite.give = pair.give;
      invite.take = pair.take;
    } else {
      invite.give = i.options.getInteger(action === 'gift' ? 'ruh' : 'ver', true);
      if (action === 'trade') invite.take = i.options.getInteger('al', true);
    }
    if (!canExchange(me, book(g, other.id), invite)) return say(i, 'Albümleri /profile ile kontrol et. Her ruh yalnızca bir kez alınabilir.');
    title = action === 'gift' ? 'Ruh hediyesi' : 'Takas teklifi';
    text = `<@${uid}>, <@${other.id}> kişisine **${stars[invite.give].name}** veriyor.`;
    if (action === 'trade') text += ` Karşılığında **${stars[invite.take].name}** istiyor.`;
  }
  offers[uid] = invite;
  me.socialUntil = now + 60000;
  const ref = `${uid}:${i.id}`;
  try {
    const payload = page(title, `${text}\n\n<@${other.id}> yanıtlayabilir. Süre <t:${unix(invite.end)}:R> doluyor.`,
      [row(button(`yes:${ref}`, 'Kabul et'), button(`no:${ref}`, 'Reddet'), button(`cancel:${ref}`, 'İptal et'))]);
    const response = await i.reply({ ...payload, withResponse: true });
    invite.message = response.resource.message.id;
  } catch (error) {
    if (offers[uid] === invite) {
      delete offers[uid];
      delete me.socialUntil;
    }
    throw error;
  } finally { store.save(); }
}
async function answer(i, g, action, sender, id) {
  const invite = g.wishOffers?.[sender];
  const expired = () => !g.settings.sush?.active || g.wishOffers?.[sender] !== invite || invite.end <= Date.now();
  if (!invite || invite.id !== id || invite.message !== i.message.id || expired()) return say(i, 'Davet sona erdi.');
  if (i.user.id !== (action === 'cancel' ? sender : invite.to)) return say(i, 'Bu işlem sana ait değil.');
  let result = action === 'cancel' ? 'Davet iptal edildi.' : 'Davet reddedildi.';
  if (action === 'yes') {
    await i.deferUpdate();
    const member = await i.guild.members.fetch({ user: sender, force: true }).catch(() => null);
    // Başka bir tıklama veya durdurma, Discord yanıtını beklerken teklifi kapatmış olabilir.
    if (expired()) return say(i, 'Davet sona erdi.');
    if (!member || member.user.bot) return say(i, 'Gönderen sunucuda bulunamadı.');
    const { to, give, take } = invite;
    if (give == null) result = `<@${sender}> ve <@${to}> ${social[invite.action][1]}`;
    else {
      const from = book(g, sender);
      const dest = book(g, to);
      if (!canExchange(from, dest, invite)) result = 'Albümler değişti. İşlem yapılmadı.';
      else if (take == null) {
        giveAway(from, give);
        receive(dest, give);
        from.gifts = (from.gifts ?? 0) + 1;
        result = `<@${to}>, **${stars[give].name}** hediyesini aldı.`;
      } else {
        const fromIndex = giveAway(from, give);
        const destIndex = giveAway(dest, take);
        receive(from, take, fromIndex);
        receive(dest, give, destIndex);
        result = `<@${sender}> **${stars[take].name}**, <@${to}> **${stars[give].name}** aldı.`;
      }
    }
  }
  delete g.wishOffers[sender];
  store.flush();
  const payload = page('Davet kapandı', result);
  return i.deferred ? i.editReply(payload) : i.update(payload);
}
function safeRole(guild, role, id, legacy = false) {
  return guild.members.me?.permissions.has(P.ManageRoles) && !roleProblem(guild, role) && role.permissions.bitfield === 0n &&
    !role.hoist && !role.mentionable && role.name === (legacy ? stars[id].legacyName : stars[id].name) &&
    role.colors?.primaryColor === parseInt(stars[id].color.slice(1), 16) &&
    !guild.channels.cache.some(c => c.permissionOverwrites?.cache.has(role.id));
}
const wearing = new Set();
async function wear(i, g, id) {
  const a = book(g, i.user.id);
  if (!a.owned.includes(id)) return say(i, 'Bu renk albümünde yok.');
  const ids = g.settings.sush.roles;
  const role = i.guild.roles.cache.get(ids[id]);
  if (!safeRole(i.guild, role, id)) return say(i, 'Bu rengin rolü değişmiş. Bir yetkili kontrol etmeli.');
  const key = `${i.guildId}:${i.user.id}`;
  if (wearing.has(key)) return say(i, 'Önceki renk değişimi sürüyor.');
  wearing.add(key);
  try {
    await i.deferReply({ flags: 64 });
    const member = await i.guild.members.fetch({user: i.user.id, force: true});
    if (!g.settings.sush.active || ids[id] !== role.id || !safeRole(i.guild, i.guild.roles.cache.get(role.id), id)) {
      return i.editReply({ content: 'Rol artık kullanılamıyor. Rengin albümünde duruyor.' });
    }
    await member.roles.add(role, 'Dilek dükkânı');
    for (const old of a.owned) {
      const prev = i.guild.roles.cache.get(ids[old]);
      if (old !== id && prev && member.roles.cache.has(prev.id) && safeRole(i.guild, prev, old)) await member.roles.remove(prev, 'Dilek rengi değişti');
    }
    return i.editReply({ content: `${stars[id].name} takıldı. Daha üstte renkli bir rolün varsa o görünür.` });
  } catch {
    return i.editReply({ content: 'Renk değişimi tamamlanamadı. Renk albümünde duruyor. Yeniden takmayı dene.' });
  } finally { wearing.delete(key); }
}
function claim(g, messageId, uid, now) {
  const drop = g.starDrop;
  if (!drop || drop.id !== messageId || drop.end <= now || drop.users.includes(uid) || (!drop.group && drop.users.length)) return 0;
  drop.users.push(uid);
  const value = drop.group ? 150 : crypto.randomInt(250, 501);
  account(g, uid).balance += value;
  book(g, uid).caught++;
  return value;
}
async function summon(i) {
  const g = store.guild(i.guildId);
  const a = book(g, i.user.id);
  const now = Date.now();
  if (i.channelId !== g.settings.sush.channels.chat) return say(i, `Ruh çağırmak için <#${g.settings.sush.channels.chat}> kanalına gel.`);
  if (a.rollUntil > now) return say(i, `Tekrar <t:${unix(a.rollUntil)}:R> çağırabilirsin.`);
  if (g.spiritDrop?.end > now && !g.spiritDrop.taken) return say(i, 'Önceki ruh hâlâ burada.');
  const id = crypto.randomInt(stars.length);
  const drop = g.spiritDrop = { id, channel: i.channelId, end: now + 60000 };
  a.rollUntil = now + 900000;
  try {
    const res = await i.reply({ ...reveal(id, 'Bir ruh göründü', '60 saniye içinde ilk sahiplenen alır. Saatte bir ruh yakalayabilirsin.', [row(button('claim', 'Sahiplen'))]), withResponse: true });
    if (g.spiritDrop !== drop) return i.editReply({ embeds: [ui.info('Ruh uzaklaştı.')], components: [] });
    drop.message = res.resource.message.id;
    store.save();
  } catch (error) {
    if (g.spiritDrop === drop) delete g.spiritDrop;
    delete a.rollUntil;
    throw error;
  }
}
const active = new WeakMap();
async function onMessage(message) {
  const g = store.guild(message.guildId);
  const now = Date.now();
  if (message.author.bot || !g.settings.sush?.active || message.channelId !== g.settings.sush.channels.chat || !message.channelId || message.webhookId || !message.content?.trim() || now < (g.nextStar ?? 0) || now < (g.noStarUntil ?? 0)) return;
  const arrivals = (active.get(g.settings.sush) ?? []).filter(x => now - x.at < 240000);
  if (arrivals.some(x => x.id === message.author.id && now - x.at < 15000)) return;
  arrivals.push({ id: message.author.id, at: now });
  active.set(g.settings.sush, arrivals.slice(-20));
  if (arrivals.length < 6 || new Set(arrivals.map(x => x.id)).size < 3 || crypto.randomInt(8)) return;
  g.nextStar = now + 20 * 60000;
  const group = crypto.randomInt(4) === 0;
  const title = group ? 'Yıldız yağmuru' : 'Bir yıldız düştü';
  const text = group ? 'Bir dakika içinde katılan herkese 150 Wishlet.' : 'İlk yakalayana 250–500 Wishlet. Bir dakika sonra sönecek.';
  let msg;
  try {
    msg = await message.channel.send(page(title, text, [row(button('catch', group ? 'Katıl' : 'Yakala'))]));
  } catch (error) {
    g.nextStar = now + 60000;
    throw error;
  }
  if (!g.settings.sush.active || g.settings.sush.openedAt > now || g.noStarUntil > now) {
    return msg.edit({ embeds: [ui.info('Yıldız söndü.')], components: [] }).catch(() => {});
  }
  g.starDrop = { id: msg.id, channel: message.channelId, users: [], end: Date.now() + 60000, group };
  store.save();
}

// Süreyi tıklama anında denetle; zamanlayıcı yalnızca eski mesajları ve kayıtları temizler.
async function tick(client) {
  const now = Date.now();
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    if (!g.settings.sush?.active) continue;
    const edits = [];
    const close = (channel, message, text) => {
      const dest = guild.channels.cache.get(channel);
      if (dest && message) edits.push(dest.messages.edit(message, page('Süre doldu', text)).catch(() => {}));
    };
    for (const [uid, invite] of Object.entries(g.wishOffers ?? {})) {
      if (invite.end > now) continue;
      delete g.wishOffers[uid];
      close(invite.channel, invite.message, 'Bu davet kapandı.');
      store.save();
    }
    const spirit = g.spiritDrop;
    if (spirit?.end <= now) {
      delete g.spiritDrop;
      if (!spirit.taken) close(spirit.channel, spirit.message, `${stars[spirit.id].name} uzaklaştı.`);
      store.save();
    }
    const drop = g.starDrop;
    if (drop?.end <= now) {
      delete g.starDrop;
      if (drop.group || !drop.users.length) close(drop.channel, drop.id, drop.users.length ? `${drop.users.length} kişi yıldız topladı.` : 'Yıldız söndü.');
      store.save();
    }
    await Promise.all(edits);
  }
}
function preview(i, id) {
  const uid = i.user.id;
  const a = book(store.guild(i.guildId), uid);
  const star = stars[id];
  if (!star) return say(i, 'Renk bulunamadı.');
  const mine = a.owned.includes(id);
  return say(i, reveal(id, 'Renk seçimi', mine ? 'Bu renk sende.' : `Fiyat: ${ui.num(star.price)} Wishlet`, [row(button(`${mine ? 'wear' : 'buy'}:${uid}:${id}`, mine ? 'Rengi tak' : `${ui.num(star.price)} Wishlet öde`))]));
}
async function handle(i, [action, owner, other]) {
  const g = store.guild(i.guildId);
  const uid = i.user.id;
  if (!g.settings.sush?.active) return say(i, 'Dilek dükkânı henüz açılmadı.');
  if (['yes', 'no', 'cancel'].includes(action)) return answer(i, g, action, owner, other);
  if (['buy', 'roll', 'wear'].includes(action) && owner !== uid) return say(i, 'Bu davet sana ait değil.');
  const a = book(g, uid);
  if (action === 'perks') return say(i, require('./wish-guide').progress(i, g));
  if (action === 'album') return say(i, profile(g, i.user));
  if (action === 'adopt') return adopt(i);
  if (action === 'odds') return offer(i);
  if (action === 'catch') {
    const reward = claim(g, i.message.id, uid, Date.now());
    if (!reward) return say(i, 'Yıldız söndü ya da ödülünü aldın.');
    store.flush();
    if (g.starDrop.group) return say(i, `Albümüne bir yıldız, cüzdanına ${reward} Wishlet eklendi.`);
    return i.update({ embeds: [ui.info(`<@${uid}> yıldızı yakaladı. +${reward} Wishlet`)], components: [], attachments: [], allowedMentions: quiet });
  }
  if (action === 'claim') {
    const drop = g.spiritDrop;
    if (!drop || drop.message !== i.message.id || drop.end <= Date.now() || drop.taken) return say(i, 'Bu ruh artık burada değil.');
    if (a.spirits.includes(drop.id)) return say(i, 'Bu ruh sende var. Başkası alabilir.');
    if (a.claimUntil > Date.now()) return say(i, `Yeni bir ruhu <t:${unix(a.claimUntil)}:R> yakalayabilirsin.`);
    drop.taken = uid;
    receive(a, drop.id);
    a.claimUntil = Date.now() + 3600000;
    store.flush();
    return i.update(reveal(drop.id, 'Sahiplendi', `<@${uid}> bu ruhu albümüne ekledi.`));
  }
  if (action === 'choose') return preview(i, Number(i.values[0]));
  if (action === 'wear') return wear(i, g, Number(other));
  if (action === 'roll' || action === 'buy') {
    if (Date.now() - i.message.createdTimestamp >= 120000 || i.message.createdTimestamp < g.settings.sush.openedAt) return say(i, 'Onay süresi doldu. Fiyatı yeniden kontrol et.');
    const check = action === 'buy' ? [Number(other)] : stars.map((_, n) => n).filter(n => !a.owned.includes(n));
    if (check.some(n => !stars[n] || !safeRole(i.guild, i.guild.roles.cache.get(g.settings.sush.roles[n]), n))) return say(i, 'Rol ayarları değişmiş. Puan harcanmadı.');
    if (action === 'roll' && snapshot(a) !== other) return say(i, 'Oranlar değişti. Yeniden /makeawish yaz.');
    const result = unlock(g, uid, action === 'buy' ? Number(other) : null);
    if (result.error) return say(i, result.error);
    store.flush();
    return i.update({ ...reveal(result.id, 'Yeni renk', `Kalan: ${ui.num(result.balance)} Wishlet`, [row(button(`wear:${uid}:${result.id}`, 'Rengi tak'))]), attachments: [] });
  }
}
module.exports = { prefix: 'w', button: handle, select: handle, stars, choices, safeRole, shop, preview, offer, profile, adopt, summon, friend, canExchange, onMessage, tick, odds, book };
