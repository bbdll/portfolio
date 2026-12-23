/**
 * Sayfalı sıralamalar (5v5 ELO, seviye, ekonomi). Önce görsel kart, canvas yoksa embed ile gösterir.
 * customId: p:<tür>:<argüman>:<sayfa>
 */
const { ActionRowBuilder, AttachmentBuilder, ButtonBuilder, ButtonStyle } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const cards = require('../utils/cards');
const { colors } = require('../config');
const { fail, say } = require('../utils/helpers');
const leveling = require('./leveling');
const { GAMES, tierOf } = require('./match');

const PAGE_SIZE = 10;

const KINDS = {
  elo(g, game) {
    const entries = Object.entries(g.players[game] ?? {})
      .filter(([, p]) => p.wins + p.losses > 0)
      .sort((a, b) => b[1].elo - a[1].elo)
      .map(([id, p]) => ({ id, main: ui.num(p.elo), unit: 'ELO', sub: `${tierOf(p.elo, game).label} • ${p.wins}W ${p.losses}L` }));
    return { category: '5v5', title: `${GAMES[game]?.full ?? game} Leaderboard`, empty: `${GAMES[game]?.full ?? game} için henüz maç oynanmamış.`, entries };
  },
  lp(g) {
    const spec = KINDS.elo(g, 'lol');
    return { ...spec, title: 'LoL 5v5 · LP Leaderboard', entries: spec.entries.map(e => {
      const p = g.players.lol[e.id];
      return { ...e, unit: 'LP', sub: `${e.sub} • %${Math.round(p.wins / (p.wins + p.losses) * 100)} WR` };
    }) };
  },
  lvl(g) {
    const entries = leveling.ranking(g).map(([id, e]) => ({ id, main: String(e.level), unit: 'Level', sub: `${ui.num(e.totalXp)} XP • ${ui.num(e.total)} messages` }));
    return { category: 'Level', title: 'Level Leaderboard', empty: 'Henüz kimse XP kazanmamış.', entries };
  },
  eco(g) {
    const entries = Object.entries(g.economy)
      .filter(([, a]) => a.balance > 0)
      .sort((a, b) => b[1].balance - a[1].balance)
      .map(([id, a]) => ({ id, main: ui.num(a.balance), unit: g.settings.sush?.active ? 'Wishlet' : 'Altın' }));
    return { category: 'Ekonomi', title: 'En Zenginler', empty: 'Henüz kimsenin bakiyesi yok.', entries };
  },
};

async function build(guild, kind, arg, requestedPage) {
  const g = store.guild(guild.id);
  const spec = KINDS[kind]?.(g, arg);
  if (!spec) return null;
  if (!spec.entries.length) return { empty: spec.empty };

  const pages = Math.max(1, Math.ceil(spec.entries.length / PAGE_SIZE));
  const page = Math.min(Math.max(1, requestedPage), pages);
  const slice = spec.entries.slice((page - 1) * PAGE_SIZE, page * PAGE_SIZE);

  await guild.members.fetch({ user: slice.map((e) => e.id) }).catch(() => {});
  const rows = slice.map((e, i) => {
    const member = guild.members.cache.get(e.id);
    const user = member?.user ?? guild.client.users?.cache?.get(e.id);
    return {
      rank: (page - 1) * PAGE_SIZE + i + 1,
      name: member?.displayName ?? user?.username ?? `Oyuncu ${e.id.slice(-4)}`,
      avatarUrl: (member ?? user)?.displayAvatarURL?.({ extension: 'png', size: 128 }) ?? null,
      id: e.id,
      main: e.main,
      unit: e.unit,
      sub: e.sub,
    };
  });

  const components = [];
  if (pages > 1) {
    const id = (p) => `p:${kind}:${arg ?? '_'}:${p}`;
    components.push(
      new ActionRowBuilder().addComponents(
        new ButtonBuilder().setCustomId(id(page - 1)).setLabel('Previous').setStyle(ButtonStyle.Secondary).setDisabled(page <= 1),
        new ButtonBuilder().setCustomId('p:noop').setLabel(`${page} / ${pages}`).setStyle(ButtonStyle.Secondary).setDisabled(true),
        new ButtonBuilder().setCustomId(id(page + 1)).setLabel('Next').setStyle(ButtonStyle.Secondary).setDisabled(page >= pages),
      ),
    );
  }

  const png = kind === 'eco' && g.settings.sush?.active ? null : await cards.leaderboard({ category: spec.category, title: spec.title, rows, page, pages }).catch(() => null);
  if (png) {
    return {
      content: '',
      embeds: [],
      files: [new AttachmentBuilder(png, { name: 'siralama.png', description: `${spec.title}, sayfa ${page}` })],
      attachments: [],
      components,
    };
  }
  const medals = ['🥇', '🥈', '🥉'];
  return {
    content: '',
    files: [],
    attachments: [],
    embeds: [
      ui.panel({
        category: spec.category,
        title: spec.title,
        color: colors.gold,
        description: rows.map((r) => `${medals[r.rank - 1] ?? `\`${String(r.rank).padStart(2, ' ')}.\``}  <@${r.id}>  **${r.main}**  ${ui.subtext([r.unit, r.sub].filter(Boolean).join(' • '))}`).join('\n'),
        footerText: pages > 1 ? `Page ${page}/${pages}` : undefined,
      }),
    ],
    allowedMentions: { parse: [] },
    components,
  };
}

/** Komuttan ilk sayfayı gönderir. */
async function reply(interaction, kind, arg) {
  await interaction.deferReply();
  const payload = await build(interaction.guild, kind, arg, 1);
  if (!payload) return interaction.editReply({ embeds: [fail('Sıralama oluşturulamadı.')] });
  if (payload.empty) return interaction.editReply({ embeds: [fail(payload.empty)] });
  return interaction.editReply(payload);
}

module.exports = {
  prefix: 'p',
  reply,
  build,
  async button(interaction, [kind, arg, page]) {
    if (kind === 'noop') return undefined;
    await interaction.deferUpdate();
    const payload = await build(interaction.guild, kind, arg === '_' ? undefined : arg, Number(page) || 1);
    if (!payload || payload.empty) return say(interaction, fail('Sıralama artık görüntülenemiyor.'));
    return interaction.editReply(payload);
  },
};
