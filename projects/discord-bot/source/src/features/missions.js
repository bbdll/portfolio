const { ActionRowBuilder, ButtonBuilder, ButtonStyle, PermissionFlagsBits: P } = require('discord.js');
const { randomUUID } = require('node:crypto');
const store = require('../utils/store');
const ui = require('../utils/ui');
const missionLog = require('./mission-log');
const { say, fail, shuffle } = require('../utils/helpers');

const TASKS = require('./mission-tasks');
const rules = require('./mission-rules');
const manager = i => !!i.guild && (i.user.id === i.guild.ownerId || i.memberPermissions?.has(P.ManageGuild));
const rounds = (guildId) => (store.guild(guildId).missionRounds ??= {});
const active = (r) => r && !r.ended && r.endsAt > Date.now();
const find = (guildId, userId) => Object.values(rounds(guildId)).find((r) => active(r) && r.players[userId]);
const mentions = { parse: [] };
const status = { active: 'Devam ediyor', pending: 'Onay bekliyor', done: 'Tamamlandı · 1 puan', failed: 'Onaylanmadı', skipped: 'Pas geçti', exposed: 'İfşa edildi · görev kapandı', cancelled: 'Yönetici iptal etti' };
function buttons(r, ownerId, actions, nonce = '') {
  return [new ActionRowBuilder().addComponents(actions.map(([action, label, style]) => new ButtonBuilder()
    .setCustomId(`s:${action}:${r.guildId}:${r.id}:${ownerId}:${nonce}`).setLabel(label).setStyle(style)))];
}
function card(r, userId) {
  const p = r.players[userId];
  return { embeds: [ui.panel({ title: 'Gizli görevin', description: `**Hedef:** <@${p.targetId}>\n\n${p.task}\n\n${status[p.status]}\nİfşa hakkın: **${2 - (p.guesses ?? 0)}/2** · /görev ifsa\nBitiş: <t:${Math.floor(r.endsAt / 1000)}:R>\nGörev olduğunu söylemeden yap. Bitince Tamamladım’a bas; hedefin onaylar. Pas geçebilirsin.` })],
    components: active(r) && p.status === 'active' ? buttons(r, userId, [['claim', 'Tamamladım', ButtonStyle.Success], ['skip', 'Pas geç', ButtonStyle.Secondary]], `v${rules.version(p)}`) : [], allowedMentions: mentions };
}
function approval(r, ownerId) {
  const p = r.players[ownerId];
  return { embeds: [ui.panel({ title: 'Görev gerçekten yapıldı mı?', description: `<@${ownerId}> şu görevi seninle tamamladığını söylüyor:\n\n${p.task}\n\nGörev olduğunu önceden söylediyse onaylama.` })],
    components: buttons(r, ownerId, [['yes', 'Evet, yaptı', ButtonStyle.Success], ['no', 'Hayır', ButtonStyle.Danger]], p.claimId), allowedMentions: mentions };
}
async function start(i) {
  const member = await i.guild.members.fetch(i.user.id);
  const voice = member.voice.channel;
  if (!voice) return say(i, fail('Önce bir ses kanalına gir.'));
  const members = [...voice.members.values()].filter((m) => !m.user.bot);
  if (members.length < 2 || members.length > 20) return say(i, fail('Ses kanalında 2–20 kişi olmalı (botlar hariç).'));
  if (active(rounds(i.guildId)[voice.id]) || members.some((m) => find(i.guildId, m.id))) return say(i, fail('Bu odada veya katılımcılardan birinin devam eden bir görevi var. Önce mevcut turu bitirin.'));
  const previous = rounds(i.guildId)[voice.id];
  if (previous && Date.now() - previous.createdAt < 60_000) return say(i, fail('Yeni tur için bir dakika bekle.'));
  if (!i.channel.permissionsFor(i.guild.members.me)?.has([P.ViewChannel, P.SendMessages, P.EmbedLinks])) return say(i, fail('Bu kanalda mesaj ve embed gönderme yetkim olmalı.'));
  const previousTasks = new Set(Object.values(previous?.players ?? {}).map(p => rules.key(p.task)));
  const fresh = TASKS.filter(t => !previousTasks.has(rules.key(t)));
  const players = shuffle(members), tasks = shuffle(fresh.length >= members.length ? fresh : TASKS);
  const r = { id: randomUUID().slice(0, 8), guildId: i.guildId, hostId: i.user.id, channelId: i.channelId, voiceId: voice.id, createdAt: Date.now(), endsAt: Date.now() + (i.options.getInteger('sure') ?? 60) * 60_000, players: {} };
  players.forEach((m, n) => { r.players[m.id] = { targetId: players[(n + 1) % players.length].id, task: tasks[n], status: 'active', version: 0, guesses: 0 }; });
  r.usedTasks = Object.values(r.players).map(p => p.task);
  // Await öncesinde ayır: aynı anda ikinci dağıtım veya başka odadan katılım olmasın.
  rounds(i.guildId)[voice.id] = r;
  store.save();
  try { await i.deferReply(); }
  catch (err) { delete rounds(i.guildId)[voice.id]; store.save(); throw err; }
  await missionLog.sync(i.client, r);
  const failed = [];
  for (const m of players) {
    try { await m.send(card(r, m.id)); }
    catch { failed.push(m.id); }
  }
  return i.editReply({ embeds: [ui.panel({ title: 'Gizli görevler dağıtıldı', description: `<#${voice.id}> · **${players.length} kişi** · <t:${Math.floor(r.endsAt / 1000)}:R>\n\nGörev ve hedef herkese farklı. DM’ne bak veya **/görev durum** yaz.\nTamamlayan 1 puan alır; hedef onaylar. Tur boyunca **2 ifşa** hakkın var: **/görev ifsa**. Doğru tahminde görev kapanır; kararı yönetici verir. Görev değişse de haklar yenilenmez.\nBekleyen onaylar: **/görev onaylar**. Turu başlatan **/görev bitir** ile görevleri burada açar.${failed.length ? `\n\n${failed.length} kişiye DM ulaşmadı. Görevleri /görev durum ile aç.` : ''}` })], allowedMentions: mentions });
}
async function button(i, [action, guildId, roundId, ownerId, claimId]) {
  const r = Object.values(rounds(guildId)).find((x) => x.id === roundId);
  const p = r?.players[ownerId];
  if (!active(r) || !p) return say(i, fail('Bu görev turu sona ermiş.'));
  if (i.guildId && i.guildId !== guildId) return say(i, fail('Bu görev başka sunucuya ait.'));
  if (action === 'expose-yes' || action === 'expose-no') {
    if (!manager(i) && !(!i.guildId && i.user.id === missionLog.recipient(guildId))) return say(i, fail('İfşa kararını yalnızca sunucu sahibi veya Sunucuyu Yönet yetkilisi verebilir.'));
    const error = rules.resolve(r, claimId, action === 'expose-yes');store.save();
    if (error) return say(i, fail(error));
    const accusation = r.accusations.find(a => a.id === claimId);
    await i.update(missionLog.accusationCard(r, accusation));
    await missionLog.sync(i.client, r);
    return;
  }
  if (action === 'claim' || action === 'skip') {
    if (i.user.id !== ownerId) return say(i, fail('Bu görev sana ait değil.'));
    if (claimId !== `v${rules.version(p)}` && !(rules.version(p) === 0 && !claimId)) return say(i, fail('Görevin değişti. /görev durum ile yenisini aç.'));
    if (p.status !== 'active') return say(i, fail('Bu görev zaten işlendi. /görev durum ile kontrol et.'));
    p.status = action === 'skip' ? 'skipped' : 'pending';
    p.claimId = randomUUID().slice(0, 8);
    store.save();
    await i.deferUpdate();
    if (action === 'claim') {
      try { const user = await i.client.users.fetch(p.targetId); await user.send(approval(r, ownerId)); }
      catch { /* Hedef /görev onaylar ile aynı talebe erişebilir. */ }
    }
    await missionLog.sync(i.client, r);
    return i.editReply(card(r, ownerId));
  }
  if (action !== 'yes' && action !== 'no') return;
  if (i.user.id !== p.targetId) return say(i, fail('Bu görevi yalnızca hedef kişi onaylayabilir.'));
  if (p.status !== 'pending' || claimId !== p.claimId) return say(i, fail('Bu onay zaten işlendi veya artık geçerli değil.'));
  p.status = action === 'yes' ? 'done' : 'failed';
  store.save();
  await i.update({ embeds: [ui.panel({ title: action === 'yes' ? 'Görev onaylandı · 1 puan' : 'Görev onaylanmadı' })], components: [], allowedMentions: mentions });
  await missionLog.sync(i.client, r);
}
async function command(i) {
  const sub = i.options.getSubcommand();
  if (sub === 'baslat') return start(i);
  if (['liste', 'ayarla', 'islem', 'ifsalar'].includes(sub)) return manage(i, sub);
  const r = find(i.guildId, i.user.id);
  if (sub === 'ifsa') {
    if (!r) return say(i, fail('Aktif görev turun yok.'));
    if (!missionLog.configured(i.guildId)) return say(i, fail('İfşa sistemi için önce görev log kanalı kurulmalı.'));
    const target = i.options.getUser('oyuncu'), result = rules.accuse(r, i.user.id, target.id, i.options.getString('tahmin'));
    if (result.error) return say(i, fail(result.error));
    store.save();
    await say(i, `Tahminin değerlendirmeye gönderildi. Kalan ifşa hakkın: ${2 - r.players[i.user.id].guesses}/2.`);
    await missionLog.report(i.client, r, result.accusation);await missionLog.sync(i.client, r);return;
  }
  if (sub === 'durum') {
    if (!r) return say(i, fail('Aktif görevin yok. Sesteyken /görevses ile tur başlatabilirsiniz.'));
    return say(i, card(r, i.user.id));
  }
  if (sub === 'onaylar') {
    if (!r) return say(i, fail('Aktif görev turun yok.'));
    const pending = Object.entries(r.players).find(([, p]) => p.targetId === i.user.id && p.status === 'pending');
    return pending ? say(i, approval(r, pending[0])) : say(i, 'Bekleyen görev onayı yok.');
  }
  if (sub === 'bitir') {
    const choices = Object.values(rounds(i.guildId)).filter((x) => !x.ended && (x.hostId === i.user.id || manager(i)));
    const voiceId = i.member?.voice?.channelId;
    const inVoice = choices.filter(x => x.voiceId === voiceId);
    const inChannel = choices.filter(x => x.channelId === i.channelId);
    const candidates = inVoice.length ? inVoice : inChannel.length ? inChannel : choices;
    if (!candidates.length) return say(i, fail('Bitirebileceğin bir görev turu yok. Turu başlatan kişi veya sunucu yöneticisi bitirebilir.'));
    if (candidates.length > 1) return say(i, fail('Birden fazla görev turu var. Bitirmek istediğin turun ses kanalına girip tekrar kullan.'));
    const round = candidates[0];
    const lines = Object.entries(round.players).sort((a, b) => Number(b[1].status === 'done') - Number(a[1].status === 'done')).map(([id, p]) => `**<@${id}> → <@${p.targetId}>** · ${status[p.status]}\n${p.task}`);
    // 20 oyuncuda da Discord embed sınırının altında kal.
    const embeds = [];
    for (let n = 0; n < lines.length; n += 5) embeds.push(ui.panel({ title: n ? 'Görevler' : 'Perde açıldı', description: lines.slice(n, n + 5).join('\n\n') }));
    round.ended = true; store.save();
    try { await i.reply({ embeds, allowedMentions: mentions, ...(round.channelId !== i.channelId ? { flags: 64 } : {}) }); }
    catch (err) { round.ended = false; store.save(); throw err; }
    await missionLog.sync(i.client, round);
  }
}
async function manage(i, sub) {
  if (!manager(i)) return say(i, fail('Görevleri yalnızca sunucu sahibi veya Sunucuyu Yönet yetkilisi yönetebilir.'));
  const activeRounds = Object.values(rounds(i.guildId)).filter(active);
  if (!activeRounds.length) return say(i, fail('Aktif görev turu yok.'));
  if (sub === 'liste') {
    for (const r of activeRounds) await say(i, missionLog.payload(r));
    return;
  }
  if (sub === 'ifsalar') {
    for (const r of activeRounds) {
      const a = r.accusations?.find(a => a.status === 'pending' && rules.version(r.players[a.targetId]) === a.version && ['active', 'pending'].includes(r.players[a.targetId].status));
      if (a) return say(i, missionLog.accusationCard(r, a));
    }
    return say(i, 'Bekleyen ifşa tahmini yok.');
  }
  const target = i.options.getUser('oyuncu'), r = find(i.guildId, target.id);
  if (!r) return say(i, fail('Bu oyuncunun aktif görev turu yok.'));
  const p = r.players[target.id], before = p.task;
  if (sub === 'ayarla') {
    const error = rules.change(r, target.id, i.options.getString('metin'));
    if (error) return say(i, fail(error));
  } else {
    const next = { ifsa: 'exposed', iptal: 'cancelled', tamamlandi: 'done' }[i.options.getString('durum')];
    if (!next) return say(i, fail('Bu görev durumu bulunamadı.'));
    p.status = next;delete p.claimId;
  }
  store.save();await say(i, sub === 'ayarla' ? 'Görev değiştirildi. İfşa hakları aynı kaldı.' : `Görev durumu: ${status[p.status]}.`);
  try { const user = await i.client.users.fetch(target.id);await user.send(card(r, target.id)); } catch { /* Güncel görev /görev durum üzerinden de alınabilir. */ }
  await missionLog.event(i.client, r, `**<@${i.user.id}> → <@${target.id}>**\n${sub === 'ayarla' ? `Eski görev: ${before}\nYeni görev: ${p.task}` : `${p.task}\n${status[p.status]}`}`);
  await missionLog.sync(i.client, r);
}
module.exports = { prefix: 's', dm: true, button, start, command, TASKS, card, approval };
