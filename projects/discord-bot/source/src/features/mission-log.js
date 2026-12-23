const store = require('../utils/store');
const ui = require('../utils/ui');
const { ChannelType, PermissionFlagsBits: P } = require('discord.js');
const statuses = { active: 'Devam ediyor', pending: 'Onay bekliyor', done: 'Tamamlandı · 1 puan', failed: 'Onaylanmadı', skipped: 'Pas geçti', exposed: 'İfşa edildi · görev kapandı', cancelled: 'Yönetici iptal etti' };
const pending = new Map();
const recipient = guildId => guildId === '100000000000000010' ? '100000000000000011' : null;
const configured = guildId => !!(recipient(guildId) || store.guild(guildId).settings.missionLogChannel);
async function destination(client, guildId) {
 const userId = recipient(guildId);
 if (userId) return (await client.users.fetch(userId)).createDM();
 const id = store.guild(guildId).settings.missionLogChannel;
 if (!id) return null;
 const channel = await client.channels.fetch(id);
 if (!channel || channel.guildId !== guildId) throw Error('Görev log kanalı bulunamadı.');
 return channel;
}
function payload(r) {
 const lines = Object.entries(r.players).map(([id, p]) => `**<@${id}> → <@${p.targetId}>**\n${p.task}\n${statuses[p.status]} · İfşa hakkı: ${2 - (p.guesses ?? 0)}/2`);
 const embeds = [ui.panel({ title: `Görev turu · ${r.id}`, description: `Başlatan: <@${r.hostId}> · Ses: <#${r.voiceId}>\nBaşlangıç: <t:${Math.floor(r.createdAt / 1000)}:f>\nBitiş: <t:${Math.floor(r.endsAt / 1000)}:f> · ${r.ended ? 'Bitirildi' : r.endsAt <= Date.now() ? 'Süresi doldu' : 'Devam ediyor'}` })];
 for (let n = 0; n < lines.length; n += 5) embeds.push(ui.panel({ title: `Görevler · ${n + 1}–${Math.min(n + 5, lines.length)}`, description: lines.slice(n, n + 5).join('\n\n') }));
 return { embeds, allowedMentions: { parse: [] } };
}
function sync(client, r) {
 if (!configured(r.guildId)) return Promise.resolve();
 const key = `${r.guildId}:${r.id}`;
 const work = (pending.get(key) ?? Promise.resolve()).then(async () => {
  const channel = await destination(client, r.guildId);
  const channelId = channel.id ?? store.guild(r.guildId).settings.missionLogChannel;
  if (r.logMessageId && r.logChannelId === channelId) {
   try { await channel.messages.edit(r.logMessageId, payload(r));return; }
   catch (err) { if (err.code !== 10008) throw err; }
  }
  const message = await channel.send(payload(r));r.logMessageId = message.id;r.logChannelId = channelId;store.save();
 }).catch(err => console.error('[görev-log]', err.message));
 pending.set(key, work);
 return work.finally(() => { if (pending.get(key) === work) pending.delete(key); });
}
async function install(guild) {
 const settings = store.guild(guild.id).settings;
 let channel = settings.missionLogChannel ? await guild.channels.fetch(settings.missionLogChannel).catch(() => null) : null;
 if (!channel) channel = await guild.channels.create({ name: 'görev-log', type: ChannelType.GuildText,
  topic: 'Görev dağıtımları ve sonuçları. Sunucu sahibine özel kayıt.',
  permissionOverwrites: [
   { id: guild.id, deny: [P.ViewChannel] },
   { id: guild.ownerId, allow: [P.ViewChannel, P.ReadMessageHistory] },
   { id: guild.client.user.id, allow: [P.ViewChannel, P.ReadMessageHistory, P.SendMessages, P.EmbedLinks] },
  ],
 });
 settings.missionLogChannel = channel.id;store.save();
 for (const r of Object.values(store.guild(guild.id).missionRounds ?? {})) await sync(guild.client, r);
 return channel;
}
module.exports = { payload, sync, install, recipient, configured };

function accusationCard(r, a) {
 const { ActionRowBuilder, ButtonBuilder, ButtonStyle } = require('discord.js');
 const labels = { pending: 'Karar bekliyor', correct: 'Doğru · görev ifşa edildi', wrong: 'Yanlış tahmin', stale: 'Görev değişti veya sona erdi' };
 return { embeds: [ui.panel({ title: 'İfşa tahmini', description: `**<@${a.accuserId}> → <@${a.targetId}>**\nTahmin: ${a.guess}\n\nGerçek görev: ${a.task}\n\n${labels[a.status]}\nTur: ${r.id} · <t:${Math.floor(a.at / 1000)}:f>` })],
  components: a.status === 'pending' && !r.ended && r.endsAt > Date.now() ? [new ActionRowBuilder().addComponents(
   new ButtonBuilder().setCustomId(`s:expose-yes:${r.guildId}:${r.id}:${a.targetId}:${a.id}`).setLabel('Doğru · ifşa et').setStyle(ButtonStyle.Danger),
   new ButtonBuilder().setCustomId(`s:expose-no:${r.guildId}:${r.id}:${a.targetId}:${a.id}`).setLabel('Yanlış tahmin').setStyle(ButtonStyle.Secondary),
  )] : [], allowedMentions: { parse: [] } };
}
async function report(client, r, a) {
 if (!configured(r.guildId)) return;
 try { const channel = await destination(client, r.guildId);await channel.send(accusationCard(r, a)); }
 catch (err) { console.error('[görev-ifşa]', err.message); }
}
async function event(client, r, description) {
 if (!configured(r.guildId)) return;
 try { const channel = await destination(client, r.guildId);await channel.send({ embeds: [ui.panel({ title: `Görev düzenlendi · ${r.id}`, description, timestamp: true })], allowedMentions: { parse: [] } }); }
 catch (err) { console.error('[görev-düzenle]', err.message); }
}
module.exports.accusationCard = accusationCard;
module.exports.report = report;
module.exports.event = event;
