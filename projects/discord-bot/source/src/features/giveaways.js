const { ActionRowBuilder, ButtonBuilder, ButtonStyle } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { EPHEMERAL, fail, say, unix } = require('../utils/helpers');

function render(gw, ended = gw.ended) {
  const winners = gw.winnerIds?.length ? gw.winnerIds.map((id) => `<@${id}>`).join(', ') : 'kazanan yok';
  const lines = ended
    ? [`Kazanan: ${winners}`, `${gw.entries.length} katılımcı · düzenleyen <@${gw.hostId}>`]
    : [
        'Katılmak için bas, vazgeçersen bir daha bas.',
        'Booster\'lar 2 bilet, diğer herkes 1 bilet.',
        '',
        `Bitiş <t:${unix(gw.endsAt)}:R> · ${gw.winners} kazanan`,
        `${gw.entries.length} katılımcı · düzenleyen <@${gw.hostId}>${gw.roleId ? ` · gerekli rol <@&${gw.roleId}>` : ''}`,
      ];
  return {
    content: '',
    embeds: [ui.panel({ title: gw.prize, description: lines.join('\n'), color: ended ? colors.accent : colors.gold, footerText: ended ? (gw.testMode ? 'TEST MODU · kazanan elle ayarlandı' : 'Sona erdi') : undefined })],
    components: ended
      ? []
      : [new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId('g:join').setLabel('Katıl').setStyle(ButtonStyle.Primary))],
  };
}

function pickWinners(gw, exclude = [], boosters = new Set(), random = Math.random) {
  const entries = [...new Set(gw.entries)];
  const eligible = entries.filter((id) => !exclude.includes(id));
  const pool = eligible.length >= gw.winners || !exclude.length ? eligible : entries;
  const winners = [];
  while (pool.length && winners.length < gw.winners) {
    const total = pool.reduce((sum, id) => sum + (boosters.has(id) ? 2 : 1), 0);
    let ticket = random() * total;
    const index = pool.findIndex((id) => (ticket -= boosters.has(id) ? 2 : 1) < 0);
    winners.push(pool.splice(index, 1)[0]);
  }
  return winners;
}

const finishing = new Map();
function finish(client, guildId, messageId, options = {}) {
  const key = `${guildId}:${messageId}`;
  if (finishing.has(key)) return finishing.get(key);
  const promise = finishOnce(client, guildId, messageId, options).finally(() => finishing.delete(key));
  finishing.set(key, promise);
  return promise;
}

async function finishOnce(client, guildId, messageId, { reroll = false } = {}) {
  const guild = client.guilds.cache.get(guildId);
  const g = store.guild(guildId);
  const gw = g.giveaways[messageId];
  if (!guild || !gw) return null;
  if (gw.ended && !reroll) return gw;

  // Fetch current members before drawing; API failures leave the giveaway open for retry.
  const members = gw.entries.length ? await guild.members.fetch() : new Map();
  const boosterRole = guild.roles.premiumSubscriberRole?.id;
  const boosters = new Set([...members.values()]
    .filter((member) => member.premiumSinceTimestamp != null || (boosterRole && member.roles.cache.has(boosterRole)))
    .map((member) => member.id));
  // Test modu: kazanan .env'deki kullanıcıya sabitlenir ve sonuç mesajında açıkça belirtilir.
  const testWinner = process.env.GIVEAWAY_TEST_WINNER_ID;
  gw.winnerIds = testWinner ? [testWinner] : pickWinners(gw, reroll ? gw.winnerIds : [], boosters);
  gw.testMode = Boolean(testWinner);
  gw.ended = true;
  store.save();

  const channel = guild.channels.cache.get(gw.channelId);
  const message = await channel?.messages.fetch(messageId).catch(() => null);
  if (message) await message.edit(render(gw, true)).catch(() => {});
  if (channel) {
    const names = gw.winnerIds.map((id) => `<@${id}>`).join(', ');
    const text = (gw.testMode ? '**TEST MODU** · kazanan elle ayarlandı.\n' : '') + (gw.winnerIds.length
      ? (reroll ? `Yeni kazanan: ${names}. Ödül: **${gw.prize}**.` : `${names} **${gw.prize}** kazandı.`)
      : `**${gw.prize}** çekilişine kimse katılmadı, ayıp.`);
    await channel.send({ content: text, reply: message ? { messageReference: message.id, failIfNotExists: false } : undefined, allowedMentions: { users: gw.winnerIds } }).catch(() => {});
  }
  return gw;
}

async function tick(client) {
  const now = Date.now();
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    for (const [messageId, gw] of Object.entries(g.giveaways)) {
      if (!gw.ended && gw.endsAt <= now) await finish(client, guild.id, messageId);
      // Bitmiş çekilişleri 7 gün sonra veritabanından temizle.
      else if (gw.ended && now - gw.endsAt > 7 * 86_400_000) delete g.giveaways[messageId];
    }
  }
  store.save();
}

async function onJoin(interaction) {
  const g = store.guild(interaction.guildId);
  const gw = g.giveaways[interaction.message.id];
  if (!gw || gw.ended) return say(interaction, fail('Bu çekiliş bitti, geç kaldın.'));
  if (gw.roleId && !interaction.member.roles.cache.has(gw.roleId)) {
    return say(interaction, fail(`Bu çekilişe girmek için <@&${gw.roleId}> rolü lazım.`));
  }
  const uid = interaction.user.id;
  const joined = !gw.entries.includes(uid);
  gw.entries = joined ? [...gw.entries, uid] : gw.entries.filter((id) => id !== uid);
  store.save();
  await interaction.update(render(gw));
  return interaction.followUp({ content: joined ? 'Çekilişe girdin, bol şans.' : 'Çekilişten çıktın.', flags: EPHEMERAL });
}

module.exports = {
  prefix: 'g',
  render,
  pickWinners,
  finish,
  tick,
  button: (interaction, [action]) => (action === 'join' ? onJoin(interaction) : undefined),
};
