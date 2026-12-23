const { ActionRowBuilder, ButtonBuilder, ButtonStyle, PermissionFlagsBits: P, StringSelectMenuBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { say, unix } = require('../utils/helpers');
const { account } = require('./economy');
const { stars, choices, book, canExchange, friend } = require('./stars');

const row = (...items) => new ActionRowBuilder().addComponents(...items);
const button = (id, label) => new ButtonBuilder().setCustomId(`c:${id}`).setLabel(label).setStyle(ButtonStyle.Secondary);
const menu = (id, text) => new StringSelectMenuBuilder().setCustomId(`c:${id}`).setPlaceholder(text);
const panel = (title, description, components) => ({
  embeds: [ui.panel({ title, description, color: 0xff9fbb })], components, allowedMentions: { parse: [] },
});
const discoveries = a => new Set([...a.spirits, ...(a.past ?? [])]).size;
const prizes = [
  ['ruh', 3, 300], ['ruh', 6, 600], ['ruh', 12, 1200], ['ruh', 15, 1500],
  ['seviye', 5, 500], ['seviye', 20, 1000], ['seviye', 45, 2000],
];
function milestones(g, uid, a) {
  const counts = { ruh: discoveries(a), seviye: g.levels[uid]?.level ?? 0 };
  return prizes.filter(([kind]) => kind !== 'seviye' || !g.settings.levelDisabled).map(([kind, n, amount]) => {
    const id = `${kind}:${n}`;
    const claimed = a.prizes?.includes(id);
    const ready = !claimed && counts[kind] >= n;
    const status = claimed ? 'alındı' : ready ? 'hazır' : `${counts[kind]}/${n}`;
    return { id, ready, amount, line: `${kind === 'ruh' ? `${n} farklı ruh` : `Seviye ${n}`} · ${ui.num(amount)} Wishlet · ${status}` };
  });
}
function dashboard(g, uid, notice) {
  const a = book(g, uid);
  const targets = milestones(g, uid, a);
  const due = targets.reduce((sum, t) => sum + (t.ready ? t.amount : 0), 0);
  const when = t => t > Date.now() ? `<t:${unix(t)}:R>` : 'hazır';
  const lines = [
    `**${discoveries(a)}/${stars.length} keşif** · ${a.spirits.length} ruh sende · ${ui.num(account(g, uid).balance)} Wishlet`,
    `Sahiplenme: ${when(a.next)} · Çağırma: ${when(a.rollUntil)} · Yakalama: ${when(a.claimUntil)}`,
    '', '**Tek seferlik ödüller**', ...targets.map(t => t.line), '',
    `**Aradıkların:** ${a.wants?.map(id => stars[id].name).join(', ') || 'Seçilmedi'}`,
    `**Favorin:** ${stars[a.favorite]?.name ?? 'Seçilmedi'}`,
    'Listen ve favorin profilinde görünür. Favorin otomatik takas önerilerine girmez.',
  ];
  if (notice) lines.unshift(notice, '');
  const rows = [];
  const missing = choices.map(c => c.value).filter(id => !a.spirits.includes(id));
  if (missing.length) rows.push(row(menu(`want:${uid}`, 'Aradığın ruhları seç · en fazla 3')
    .setMinValues(0).setMaxValues(Math.min(missing.length, 3))
    .addOptions(missing.map(id => ({ label: stars[id].name, value: String(id), default: a.wants?.includes(id) ?? false })))));
  if (a.spirits.length) rows.push(row(menu(`favorite:${uid}`, 'Favori ruhunu seç').setMinValues(0)
    .addOptions(a.spirits.map(id => ({ label: stars[id].name, value: String(id), default: a.favorite === id })))));
  rows.push(row(
    button(`find:${uid}`, 'Takas bul').setDisabled(!a.wants?.length || !a.spirits.length),
    button(`collect:${uid}`, due ? `${ui.num(due)} Wishlet al` : 'Bekleyen ödül yok').setDisabled(!due),
    button(`clear:${uid}`, 'Listemi temizle').setDisabled(!a.wants?.length),
  ));
  return panel('Koleksiyonum', lines.join('\n'), rows);
}
const home = (i, g) => say(i, dashboard(g, i.user.id));

function partner(i, id) {
  const member = i.guild.members.cache.get(id);
  if (!member || id === i.user.id || member.user.bot || !i.channel?.permissionsFor(member)?.has(P.ViewChannel)) return null;
  return member;
}
function find(i, g, a) {
  if (!a.wants?.length || !a.spirits.length) return say(i, 'Önce bir ruh sahiplen ve aradığın ruhları seç.');
  const options = [];
  for (const [id, other] of Object.entries(g.albums)) {
    if (!other.wants?.length) continue;
    const give = other.wants.find(n => a.spirits.includes(n) && n !== a.favorite);
    const take = a.wants.find(n => other.spirits.includes(n) && n !== other.favorite);
    if (give == null || take == null) continue;
    const member = partner(i, id);
    if (!member) continue;
    options.push({ label: member.displayName, description: `Ver: ${stars[give].name} · Al: ${stars[take].name}`, value: `${id}:${give}:${take}` });
    if (options.length === 25) break;
  }
  if (!options.length) return say(i, 'Bu kanalda karşılıklı bir eşleşme yok. Aradığın ruhları değiştirebilir veya daha sonra tekrar bakabilirsin.');
  return say(i, panel('Karşılıklı takaslar', 'Önce teklifi incele. Gönderene kadar yalnızca sen görürsün.',
    [row(menu(`preview:${i.user.id}`, 'Bir takas seç').addOptions(options))]));
}
async function handle(i, [action, owner, ...args]) {
  const g = store.guild(i.guildId);
  if (!g.settings.sush?.active) return say(i, 'Dilek dükkânı henüz açılmadı.');
  if (action === 'home') return home(i, g);
  const uid = i.user.id;
  if (uid !== owner) return say(i, 'Bu koleksiyon sana ait değil.');
  const a = book(g, uid);
  if (action === 'find') return find(i, g, a);
  if (action === 'preview' || action === 'send') {
    const [id, giveId, takeId] = action === 'send' ? args : i.values[0].split(':');
    const member = partner(i, id);
    const give = Number(giveId), take = Number(takeId);
    if (!member || !g.albums[id] || !canExchange(a, g.albums[id], { give, take, matched: true })) {
      return say(i, 'Bu eşleşme artık geçerli değil. Yeniden takas ara.');
    }
    if (action === 'send') return friend(i, { user: member.user, give, take });
    return i.update(panel('Teklif önizlemesi', `<@${id}> kişisine **${stars[give].name}** vereceksin. Karşılığında **${stars[take].name}** alacaksın.\n\nTeklif bu kanalda görünür. Karşı taraf kabul etmeden hiçbir ruh el değiştirmez.`,
      [row(button(`send:${uid}:${id}:${give}:${take}`, 'Teklifi kanala gönder'))]));
  }
  let notice;
  if (action === 'collect') {
    const ready = milestones(g, uid, a).filter(t => t.ready);
    if (!ready.length) return say(i, 'Şu an alınabilecek ödül yok.');
    const amount = ready.reduce((sum, t) => sum + t.amount, 0);
    (a.prizes ??= []).push(...ready.map(t => t.id));
    account(g, uid).balance += amount;
    notice = `**+${ui.num(amount)} Wishlet** cüzdanına eklendi.`;
  } else if (action === 'clear') a.wants = [];
  else if (action === 'want' || action === 'favorite') {
    const ids = i.values.map(Number);
    const want = action === 'want';
    if (ids.length > (want ? 3 : 1) || new Set(ids).size !== ids.length ||
        ids.some((id, n) => String(id) !== i.values[n] || !stars[id] || a.spirits.includes(id) === want)) {
      return say(i, 'Seçim albümünle uyuşmuyor. /koleksiyon ile tekrar dene.');
    }
    if (want) a.wants = ids;
    else if (ids.length) a.favorite = ids[0];
    else delete a.favorite;
  } else return say(i, 'Koleksiyonu yeniden aç.');
  store.flush();
  return i.update(dashboard(g, uid, notice));
}
module.exports = { prefix: 'c', button: handle, select: handle, home };
