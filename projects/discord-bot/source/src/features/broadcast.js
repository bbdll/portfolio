const { ActionRowBuilder, ButtonBuilder, ButtonStyle, PermissionFlagsBits: P } = require('discord.js');
const { randomUUID } = require('node:crypto');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { say, fail, sleep } = require('../utils/helpers');
const dm = require('../utils/dm-preferences');
const access = require('./access-policy');
const pending = new Map();
const running = new Set();
const COOLDOWN = 10 * 60_000;
const PREVIEW_TTL = 2 * 60_000;

async function preview(i, scope = 'all') {
  if (!access.founderAllowed(i)) return say(i, fail('Toplu DM yalnızca kurucu rolüne açık.'));
  if (!i.memberPermissions?.has(P.ManageGuild)) return say(i, fail('Sunucuyu Yönet yetkisi gerekiyor.'));
  if (running.has(i.guildId)) return say(i, fail('Bu sunucuda bir toplu DM gönderimi devam ediyor.'));
  const g = store.guild(i.guildId);
  if (Date.now() - (g.lastBroadcastAt ?? 0) < COOLDOWN) return say(i, fail('Toplu DM için 10 dakika bekle.'));
  const text = i.options.getString('mesaj', true).trim();
  if (!text) return say(i, fail('Mesaj boş olamaz.'));
  await i.deferReply({ flags: 64 });
  const members = await i.guild.members.fetch();
  const recipients = [...members.values()].filter((m) => !m.user.bot && (scope !== 'all' || !dm.disabled(m.id)) && (scope !== 'registered' || g.lolProfiles?.[m.id]?.role)).map((m) => m.id);
  if (!recipients.length) return i.editReply({ embeds: [fail('Mesaj gönderilecek üye yok.')] });
  if (running.has(i.guildId)) return i.editReply({ embeds: [fail('Bu sunucuda bir toplu DM gönderimi başladı.')] });
  const id = randomUUID().slice(0, 8);
  const job = { id, scope, actor: i.user.id, text, recipients, createdAt: Date.now() };
  pending.set(i.guildId, job);
  const timer = setTimeout(() => { if (!running.has(i.guildId) && pending.get(i.guildId) === job) pending.delete(i.guildId); }, PREVIEW_TTL);
  timer.unref();
  return i.editReply({ embeds: [ui.panel({ title: scope === 'registered' ? '5v5 kayıtlılarına DM' : 'Toplu DM önizlemesi', description: `${text}\n\n**${recipients.length} kişi.** ${scope === 'all' ? 'DM’si kapalı olanlar ve /dmdisable kullananlar atlanır. Her mesajda /dmall kapatma bilgisi olur.' : 'DM’si kapalı olanlar atlanır. /dmdisable, 5v5 çağrılarını etkilemez.'}\nKalanını durdurabilirsin. Önizleme 2 dakika geçerli.` })],
    components: [new ActionRowBuilder().addComponents(
      new ButtonBuilder().setCustomId(`b:send:${id}`).setLabel(`${recipients.length} kişiye gönder`).setStyle(ButtonStyle.Primary),
      new ButtonBuilder().setCustomId(`b:cancel:${id}`).setLabel('Vazgeç').setStyle(ButtonStyle.Secondary),
    )], allowedMentions: { parse: [] } });
}
function progress(job, finished = false) {
  return { embeds: [ui.panel({ title: finished ? (job.cancelled ? 'Gönderim durduruldu' : 'Gönderim tamamlandı') : 'Mesajlar gönderiliyor', description: `Ulaştı: **${job.sent}**\nDM kapalı / engelli: **${job.closed}**\nDiğer hata / ayrılmış üye: **${job.failed}**\nBildirim kapalı: **${job.optedOut ?? 0}**\nKalan: **${job.recipients.length - job.sent - job.closed - job.failed - (job.optedOut ?? 0)}**` })],
    components: finished ? [] : [new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId(`b:stop:${job.id}`).setLabel('Kalan gönderimleri durdur').setStyle(ButtonStyle.Danger))], allowedMentions: { parse: [] } };
}
async function button(i, [action, id]) {
  if (!access.founderAllowed(i)) return say(i, fail('Toplu DM yalnızca kurucu rolüne açık.'));
  const job = pending.get(i.guildId);
  if (!i.memberPermissions?.has(P.ManageGuild) || job?.actor !== i.user.id) return say(i, fail('Bu gönderimi yalnızca onu hazırlayan yetkili yönetebilir.'));
  if (!job || job.id !== id) return say(i, fail('Bu önizleme artık geçerli değil. Komutu tekrar kullanarak yeniden hazırla.'));
  if (action === 'stop' && running.has(i.guildId)) { job.cancelled = true; return i.update(progress(job)); }
  if (running.has(i.guildId)) return say(i, fail('Gönderim zaten başladı.'));
  if (Date.now() - job.createdAt >= PREVIEW_TTL) { pending.delete(i.guildId); return say(i, fail('Önizlemenin süresi doldu.')); }
  if (action === 'cancel') { pending.delete(i.guildId); return i.update({ content: 'Gönderim iptal edildi.', embeds: [], components: [] }); }
  if (action !== 'send') return;
  const g = store.guild(i.guildId);
  if (Date.now() - (g.lastBroadcastAt ?? 0) < COOLDOWN) return say(i, fail('Toplu DM için 10 dakika bekle.'));
  running.add(i.guildId);
  job.sent = 0; job.closed = 0; job.failed = 0; job.optedOut = 0;
  try {
    await i.update(progress(job));
    g.lastBroadcastAt = Date.now(); store.save();
    const payload = { embeds: [ui.panel({ title: i.guild.name, description: job.text, footerText: `Gönderen: ${i.user.username}` })], allowedMentions: { parse: [] } };
    for (const userId of job.recipients) {
      if (!access.founderAllowed(i)) job.cancelled = true;
      if (job.cancelled) break;
      try {
        if (job.scope === 'all' && dm.disabled(userId)) { job.optedOut++; continue; }
        const member = await i.guild.members.fetch(userId);
        if (job.scope === 'all') await dm.send(member, payload);
        else await member.send(payload);
        job.sent++;
      } catch (err) {
        if (err.code === 'DM_DISABLED') job.optedOut++;
        else if (err.code === 50007) job.closed++;
        else job.failed++;
      }
      if ((job.sent + job.closed + job.failed) % 5 === 0) await i.editReply(progress(job)).catch(() => {});
      await sleep(750);
    }
    await i.editReply(progress(job, true)).catch(() => {});
  } finally {
    running.delete(i.guildId);
    if (pending.get(i.guildId) === job) pending.delete(i.guildId);
  }
}
module.exports = { prefix: 'b', preview, button };
