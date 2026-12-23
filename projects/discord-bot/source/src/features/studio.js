const { ActionRowBuilder, ButtonBuilder, ButtonStyle, ChannelType, PermissionFlagsBits: P } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { say, EPHEMERAL, unix } = require('../utils/helpers');
const { account } = require('./economy');
const { guildId } = require('../config');

const topics = [
  'Yıldız tamircisinin çalışma masası', 'Ayın karanlık yüzünde bir çamaşır ipi', 'Kiraz çekirdeğinden daha küçük bir oda',
  'Yağmur başlamadan bir dakika önceki durak', 'Deniz kabuğunda bir gece treni', 'Bir ressamın hiç açmadığı mektup',
  'Kurdeleden yapılmış bir asma köprü', 'Mahallenin son açık dükkânı', 'Aynadaki yansıması uyuyakalan biri',
  'Yaz bitince boş kalan dönme dolap', 'Kütüphanede unutulan bir çift kanat', 'Bir terzinin gökyüzüne attığı ilk dikiş',
  'Bardağın dibinde kalan küçük bir kasaba', 'Sokağın kedileri için gece pazarı', 'Yeni taşınan bir hayaletin kolileri',
  'Uçurtmanın gözünden mahallenin çatıları', 'Sonbaharı bekleyen bir çay fincanı', 'Yanlış mevsimde açan bir çiçek',
  'Lunapark kapandıktan sonra bilet gişesi', 'Kardan yapılmış bir posta kutusu', 'Pencereden içeri sarkan bir takımyıldız',
  'İki kişinin aynı rüyadan hatırladığı farklı şeyler', 'Yüksek bir rafta gizli bir tiyatro', 'Gece vardiyasındaki çiçekçi',
  'Sahibini yürüyüşe çıkaran bir şemsiye', 'Gün batımını kavanozlara dolduran bir tezgâh', 'Unutulmuş tek bir eldivenin yolculuğu',
  'Terk edilmiş serada ilk sabah', 'İçinden kuş sesleri gelen bir müzik kutusu', 'Bir bulutun üzerinde piknik sonrası',
  'Işıkları hiç sönmeyen bir balkon',
];
const exercises = [
  'Aynı sahneyi üç küçük karede, üç farklı açıdan dene.', 'Yalnızca iki renk ve kâğıdın rengini kullan.',
  'Önce en koyu gölgeyi yerleştir. Işıkları sona bırak.', 'Kalemi kaldırmadan bir dakikalık ilk taslağı çiz.',
  'Karakteri göstermeden, bıraktığı üç izden hikâyesini anlat.', 'Önce küçük bir siluet çiz. Ana fikrin okunuyor mu?',
  'Sahneyi tek bir ışık kaynağıyla kur.',
];
const feedback = ['Renkler', 'Işık', 'Çizgiler', 'Kompozisyon'];
const DAY = 86400000;
const OFFSET = 3 * 3600000; // Atölye takvimi: UTC+3, sunucunun yerel saatinden bağımsız.
const dayOf = ms => Math.floor((ms + OFFSET) / DAY);
const today = () => dayOf(Date.now());
const monday = day => day - ((day + 3) % 7);
const row = (...items) => new ActionRowBuilder().addComponents(...items);
const button = (key, label, style = ButtonStyle.Secondary) => new ButtonBuilder().setCustomId(`d:${key}`).setLabel(label).setStyle(style);
const card = (title, description, ...components) => ({
  embeds: [ui.panel({ title, description, color: 0xff9fbb })], components, allowedMentions: { parse: [] },
});
const shortcuts = () => row(button('konu', 'Günün konusu'), button('sergi', 'Sergiyi gez'), button('defter', 'Defterim'));
const channelOf = g => g.settings.sush?.channels?.studio;
function topic(day) {
  return card(topics[day % topics.length], `**Kısa alıştırma**\n${exercises[day % exercises.length]}\n\nEskiz de olur. Çizimini atölye kanalına yükle, mesaj bağlantısını kopyala ve \`/atolye ekle\` yaz.\nYeni konu <t:${unix((day + 1) * DAY - OFFSET)}:R>.`, shortcuts());
}

const publishing = new Set();
async function publish(i, g) {
  const s = g.settings.sush;
  if (i.guildId !== guildId || i.user.id !== i.guild.ownerId) return say(i, 'Panoyu yalnızca hedef sunucunun sahibi kurabilir.');
  if (i.channel.type !== ChannelType.GuildText || !i.appPermissions?.has([P.ViewChannel, P.ReadMessageHistory, P.SendMessages, P.EmbedLinks])) {
    return say(i, 'Botun mesaj geçmişini okuyup embed gönderebildiği bir metin kanalı seç.');
  }
  if (channelOf(g) && channelOf(g) !== i.channelId) return say(i, 'Atölye zaten başka bir kanala bağlı.');
  if (publishing.has(i.guildId)) return say(i, 'Pano güncelleniyor.');
  publishing.add(i.guildId);
  try {
    await i.deferReply({ flags: EPHEMERAL });
    const payload = card('Sush çizim atölyesi', [
      'Her gece 00.00’da (UTC+3) yeni bir konu açılır. Bitmiş bir iş yerine eskiz de paylaşabilirsin.',
      'Bugünkü çizimini bu kanala yükle. Mesaj bağlantısını **/atolye ekle** ile sergiye bırak. Günde bir eser, yedi gün sergide.',
      'Geri bildirim kapalı başlar. İstersen defterinden açabilirsin. Çizer istemedikçe eleştiri yazma.',
      'Pazartesiden pazara üç ayrı gün katılırsan 300 Wishlet kazanırsın.',
    ].join('\n\n'), shortcuts());
    let previous;
    if (s.studioPanel) {
      try { previous = await i.channel.messages.fetch(s.studioPanel); }
      catch (error) { if (error.code !== 10008) throw error; }
      if (previous && previous.author.id !== i.guild.members.me.id) return i.editReply('Kayıtlı pano bu bota ait değil.');
    }
    if (!s.active) return i.editReply('Atölye kapalı.');
    const msg = previous ? await previous.edit(payload) : await i.channel.send(payload);
    s.studioPanel = msg.id;
    s.channels.studio = i.channelId;
    store.flush();
    return i.editReply(previous ? 'Pano güncellendi.' : 'Atölye bu kanalda açıldı.');
  } finally { publishing.delete(i.guildId); }
}

function prune(g, day = today()) {
  for (const [id, art] of Object.entries(g.studio ?? {})) {
    if (art.day <= day - 7) { delete g.studio[id]; store.save(); }
  }
  if (g.studioBonus && g.studioBonus.week !== monday(day)) { delete g.studioBonus; store.save(); }
}
function weekCount(g, uid, day) {
  return new Set(Object.values(g.studio ?? {}).filter(a => a.uid === uid && a.day >= monday(day)).map(a => a.day)).size;
}
async function submit(i, g) {
  const match = /^https:\/\/(?:(?:ptb|canary)\.)?discord\.com\/channels\/(\d+)\/(\d+)\/(\d{17,20})\/?$/.exec(i.options.getString('mesaj', true).trim());
  if (!match || match[1] !== i.guildId || match[2] !== i.channelId) return say(i, 'Bu kanaldaki kendi çiziminin mesaj bağlantısını gir.');
  const id = match[3];
  await i.deferReply({ flags: EPHEMERAL });
  const msg = await i.channel.messages.fetch({ message: id, force: true }).catch(() => null);
  if (!msg || msg.author.id !== i.user.id || msg.author.bot || msg.webhookId || msg.channelId !== i.channelId) {
    return i.editReply('Mesaj okunamadı veya sana ait değil.');
  }
  if (!msg.attachments.some(a => !a.spoiler && a.contentType?.startsWith('image/'))) return i.editReply('Mesajda spoiler olarak gizlenmemiş bir çizim dosyası olmalı.');
  const day = today();
  if (dayOf(msg.createdTimestamp) !== day) return i.editReply('Sergiye yalnızca bugün paylaştığın çizimi ekleyebilirsin.');
  if (!g.settings.sush?.active || channelOf(g) !== i.channelId) return i.editReply('Atölye kapalı.');
  prune(g, day);
  const uid = i.user.id;
  const works = g.studio ??= {};
  if (Object.values(works).some(a => a.uid === uid && a.day === day)) return i.editReply('Bugün bir eser ekledin. Değiştirmek için önce defterinden kaldır.');
  const week = monday(day);
  const bonus = g.studioBonus ??= { week, paid: [] };
  works[id] = { uid, day, entry: i.id, votes: i.options.getBoolean('geribildirim') ? {} : null };
  const earned = weekCount(g, uid, day) >= 3 && !bonus.paid.includes(uid);
  if (earned) {
    bonus.paid.push(uid);
    account(g, uid).balance += 300;
  }
  store.flush();
  return i.editReply(view(i, g, 'defter', i.id, earned ? 'Bu haftanın üçüncü çizimi. +300 Wishlet!' : 'Çizimin sergiye eklendi.'));
}
function view(i, g, mode, entry, notice) {
  const uid = i.user.id;
  const day = today();
  const personal = mode === 'defter';
  const works = Object.entries(g.studio ?? {}).filter(([, a]) => !personal || a.uid === uid).reverse();
  const lines = notice ? [notice, ''] : [];
  if (personal) {
    const paid = g.studioBonus?.paid.includes(uid);
    lines.push(`Bu hafta ${weekCount(g, uid, day)} gün · ${paid ? '300 Wishlet alındı' : '3 farklı gün için 300 Wishlet'}`, '');
  }
  if (!works.length) return card(personal ? 'Defterim' : 'Sergi', [...lines, 'Henüz çizim yok. İlk eskizini `/atolye ekle` ile paylaş.'].join('\n'), shortcuts());
  const n = Math.max(0, works.findIndex(([, a]) => a.entry === entry));
  const [id, art] = works[n];
  const mine = art.uid === uid;
  const key = `${mode}:${art.entry}`;
  lines.push(`**${topics[art.day % topics.length]}**`, `<@${art.uid}> · <t:${unix(art.day * DAY - OFFSET + 12 * 3600000)}:d>`, '');
  const rows = [row(new ButtonBuilder().setStyle(ButtonStyle.Link).setLabel('Çizimi aç').setURL(`https://discord.com/channels/${i.guildId}/${i.channelId}/${id}`))];
  if (!art.votes) lines.push('Geri bildirim kapalı.');
  else if (mine) {
    const values = Object.values(art.votes);
    lines.push('**En çok ne dikkat çekti?**', ...feedback.map((text, k) => `${text}: ${values.filter(v => v === k).length}`), 'Geri bildirimi kapatırsan bu oylar silinir.');
  } else {
    lines.push('Çizimde en çok ne dikkatini çekti? Tekrar seçersen oyunu geri alırsın.');
    rows.push(row(...feedback.map((text, k) => button(`vote:${key}:${k}`, text, art.votes[uid] === k ? ButtonStyle.Success : ButtonStyle.Secondary))));
  }
  if (mine) rows[0].addComponents(button(`feedback:${key}:${art.votes ? 'off' : 'on'}`, art.votes ? 'Geri bildirimi kapat' : 'Geri bildirimi aç'));
  if (mine || i.memberPermissions?.has(P.ManageMessages)) rows[0].addComponents(button(`remove:${key}`, 'Sergiden kaldır'));
  if (works.length > 1) {
    const nav = row(button(`page:${mode}:${works[(n + 1) % works.length][1].entry}`, 'Sonraki'));
    if (works.length > 2) nav.addComponents(button(`page:${mode}:${works[(n + works.length - 1) % works.length][1].entry}`, 'Önceki'));
    rows.push(nav);
  }
  return card(`${personal ? 'Defterim' : 'Sergi'} · ${n + 1}/${works.length}`, lines.join('\n'), ...rows);
}
function allowed(i, g) {
  return channelOf(g) === i.channelId && i.memberPermissions?.has([P.ViewChannel, P.ReadMessageHistory]);
}
async function execute(i) {
  const g = store.guild(i.guildId);
  if (!g.settings.sush?.active) return say(i, 'Atölye kapalı.');
  const action = i.options.getSubcommand();
  if (action === 'pano') return publish(i, g);
  if (action === 'konu') {
    const idea = topic(today());
    if (!allowed(i, g)) idea.components = [];
    return say(i, idea);
  }
  if (!allowed(i, g)) return say(i, 'Atölye kanalında mesaj geçmişine erişim gerekiyor. Kurulum: `/atolye pano`.');
  prune(g);
  if (action === 'ekle') return submit(i, g);
  return say(i, view(i, g, action));
}
async function buttonAction(i, [action, mode, entry, value]) {
  const g = store.guild(i.guildId);
  if (!g.settings.sush?.active || !allowed(i, g)) return say(i, 'Atölye kapalı veya bu kanala erişimin yok.');
  prune(g);
  if (action === 'konu') return say(i, topic(today()));
  if (action === 'sergi' || action === 'defter') return say(i, view(i, g, action));
  if (!['sergi', 'defter'].includes(mode)) return say(i, 'Sergiyi yeniden aç.');
  const pair = Object.entries(g.studio ?? {}).find(([, a]) => a.entry === entry);
  if (!pair) return say(i, 'Eser artık sergide değil.');
  const [id, art] = pair;
  const uid = i.user.id;
  if (mode === 'defter' && art.uid !== uid) return say(i, 'Bu defter sana ait değil.');
  if (action === 'page') return i.update(view(i, g, mode, entry));
  if (action === 'vote') {
    if (!art.votes || uid === art.uid || !/^[0-3]$/.test(value)) return say(i, 'Bu eser için oy veremezsin.');
    if (art.votes[uid] === Number(value)) delete art.votes[uid];
    else art.votes[uid] = Number(value);
  } else if (action === 'feedback' && uid === art.uid) {
    if (value === 'off') art.votes = null;
    else if (value === 'on') art.votes ??= {};
  } else if (action === 'remove' && (uid === art.uid || i.memberPermissions?.has(P.ManageMessages))) {
    delete g.studio[id];
  } else return say(i, 'Bu işlem için yetkin yok.');
  store.flush();
  return i.update(view(i, g, mode, entry, action === 'remove' ? 'Sergi kaydı kaldırıldı. Discord mesajı silinmedi.' : null));
}
module.exports = { prefix: 'd', execute, button: buttonAction, prune };
