/**
 * 5v5 sistemi (LoL / Valorant / Genel):
 * lobi -> takım kurma (rastgele / ELO dengeli / kaptan seçimi) -> [Valorant: harita ban/pick + taraf]
 * -> ses kanalları -> sonuç -> oyun başına ayrı ELO.
 * Aktif maçlar veritabanında tutulur, bot yeniden başlasa da butonlar çalışmaya devam eder.
 */
const {
  ActionRowBuilder,
  ButtonBuilder,
  ButtonStyle,
  ChannelType,
  PermissionFlagsBits: P,
  StringSelectMenuBuilder,
  escapeMarkdown,
} = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const cards = require('../utils/cards');
const { colors, match: cfg } = require('../config');
const { AttachmentBuilder } = require('discord.js');
const { EPHEMERAL, fail, say, shuffle, unix } = require('../utils/helpers');

const MODES = {
  random: 'Random',
  elo: 'ELO Balanced',
  captain: 'Captain Draft',
};

const GAMES = {
  lol: { name: 'LoL', full: 'League of Legends', roles: ['Top', 'Jungle', 'Mid', 'ADC', 'Support'] },
  valorant: { name: 'Valorant', full: 'Valorant', roles: ['Duelist', 'Initiator', 'Controller', 'Sentinel', 'Flex'] },
  genel: { name: 'General', full: 'General', roles: null },
};

const MAP_MODES = {
  veto: 'Captain Veto',
  random: 'Random',
  none: 'No Map',
};

/* ------------------------------------------------------------------ */
/* Saf fonksiyonlar (test edilebilir)                                  */
/* ------------------------------------------------------------------ */

const expectedScore = (own, opp) => 1 / (1 + 10 ** ((opp - own) / 400));

function eloDelta(ownAvg, oppAvg, won, k = cfg.kFactor) {
  return Math.round(k * ((won ? 1 : 0) - expectedScore(ownAvg, oppAvg)));
}

/** Oyuncuları iki eşit takıma böler, ELO toplamları farkını en aza indirir (eşitlerde rastgele). */
function balanceTeams(players, size) {
  const n = players.length;
  if (n !== size * 2) throw new Error('Oyuncu sayısı takım boyutunun iki katı olmalı.');
  const total = players.reduce((s, p) => s + p.elo, 0);
  const candidates = [];
  let best = Infinity;
  // İlk oyuncu hep A'da: simetrik çözümleri eler.
  for (let mask = 1; mask < 1 << n; mask += 2) {
    let count = 0;
    let sumA = 0;
    for (let i = 0; i < n; i++) {
      if (mask & (1 << i)) {
        count++;
        sumA += players[i].elo;
      }
    }
    if (count !== size) continue;
    const diff = Math.abs(total - sumA - sumA);
    candidates.push({ mask, diff });
    if (diff < best) best = diff;
  }
  const pool = candidates.filter((c) => c.diff <= best + 20);
  const { mask } = pool[Math.floor(Math.random() * pool.length)];
  const A = [];
  const B = [];
  players.forEach((p, i) => (mask & (1 << i) ? A : B).push(p.id));
  return { A, B };
}

/** Kaptan draftı sırası: A B B A A B B A ... */
function buildPickOrder(poolSize) {
  return Array.from({ length: poolSize }, (_, i) => (i % 4 === 0 || i % 4 === 3 ? 'A' : 'B'));
}

/** Takımdaki herkese rastgele pozisyon/rol verir ({ userId: rol }). */
function assignRoles(ids, roles) {
  const mixed = shuffle(roles);
  return Object.fromEntries(ids.map((id, i) => [id, mixed[i]]));
}

/** "Her yer olur" tercihi. */
const FILL = 'Fill';

/** Bir dizinin tüm sıralamaları (5 pozisyon için 120). */
function permutations(list) {
  if (list.length <= 1) return [list];
  return list.flatMap((x, i) => permutations([...list.slice(0, i), ...list.slice(i + 1)]).map((rest) => [x, ...rest]));
}

/** Takım içinde tercihleri en çok tutturan pozisyon dağılımı. Tercih edilen pozisyon ya da Fill: 2 puan. */
function bestRoleAssign(ids, prefs, perms) {
  let best = { score: -1, assign: {} };
  for (const perm of perms) {
    let score = 0;
    for (let i = 0; i < ids.length; i++) {
      const want = prefs[ids[i]];
      if (!want || want === FILL || want === perm[i]) score += 2;
    }
    if (score > best.score) best = { score, assign: Object.fromEntries(ids.map((id, i) => [id, perm[i]])) };
  }
  return best;
}

/**
 * Sıra (queue) maçları için takım kurar: önce herkesin pozisyon tercihini en çok tutturan bölünmeler, onların arasından
 * ELO farkı en az olanlar seçilir (eşitlerde rastgele). players: [{ id, elo, role }]. { A, B, assign } döner.
 */
function balanceWithRoles(players, size, roles) {
  const n = players.length;
  if (n !== size * 2) throw new Error('Oyuncu sayısı takım boyutunun iki katı olmalı.');
  if (roles.length !== size) throw new Error('Pozisyon sayısı takım boyutuna eşit olmalı.');
  const prefs = Object.fromEntries(players.map((p) => [p.id, p.role]));
  const perms = permutations(roles);
  const total = players.reduce((sum, p) => sum + p.elo, 0);
  const options = [];
  for (let mask = 1; mask < 1 << n; mask += 2) {
    const A = [];
    const B = [];
    let sumA = 0;
    players.forEach((p, i) => {
      if (mask & (1 << i)) {
        A.push(p.id);
        sumA += p.elo;
      } else B.push(p.id);
    });
    if (A.length !== size) continue;
    const a = bestRoleAssign(A, prefs, perms);
    const b = bestRoleAssign(B, prefs, perms);
    options.push({ A, B, assign: { ...a.assign, ...b.assign }, fit: a.score + b.score, diff: Math.abs(total - sumA - sumA) });
  }
  const bestFit = Math.max(...options.map((o) => o.fit));
  const fitting = options.filter((o) => o.fit === bestFit);
  const bestDiff = Math.min(...fitting.map((o) => o.diff));
  const pool = fitting.filter((o) => o.diff <= bestDiff + 20);
  const { A, B, assign } = pool[Math.floor(Math.random() * pool.length)];
  return { A, B, assign };
}

/* ------------------------------------------------------------------ */
/* Veri yardımcıları                                                   */
/* ------------------------------------------------------------------ */

function getPlayer(g, id, game) {
  const table = (g.players[game] ??= {});
  return (table[id] ??= { elo: cfg.defaultElo, wins: 0, losses: 0, streak: 0, bestStreak: 0 });
}

const LADDERS = cfg.ladders;
/** Genel (oyuna bağlı olmayan) merdiven; eski kodla uyum için TIERS adıyla da dışa verilir. */
const TIERS = LADDERS.genel;

const LOL_DIVISIONS = ['IV', 'III', 'II', 'I'];

/**
 * ELO değerine karşılık gelen kademe ve basamağı döndürür: { name, color, level, label, division, ... }.
 * label örnekleri: "Gold II" (LoL), "Silver 2" (Valorant), "Master" (basamaksız kademeler).
 * Basamaklar kademenin ELO aralığına eşit bölünür; en düşük basamak LoL'de IV, Valorant'ta 1'dir.
 */
function tierOf(elo, game = 'genel') {
  const ladder = LADDERS[game] ?? TIERS;
  let index = 0;
  for (let i = 0; i < ladder.length; i++) if (elo >= ladder[i].min) index = i;
  const tier = ladder[index];
  const next = ladder[index + 1];
  let division = '';
  if (tier.divisions && next) {
    const step = (next.min - tier.min) / tier.divisions;
    const n = Math.min(tier.divisions - 1, Math.max(0, Math.floor((elo - tier.min) / step)));
    division = game === 'lol' ? LOL_DIVISIONS[n + (4 - tier.divisions)] : String(n + 1);
  } else if (tier.divisions) {
    division = game === 'lol' ? 'I' : String(tier.divisions);
  }
  return { ...tier, level: index + 1, division, label: division ? `${tier.name} ${division}` : tier.name };
}

/** Rol eşlemesinden (kademe adı -> rol id) bu kademenin rolünü bulur; eski adlarla (aliases) kurulmuş eşlemeleri de tanır. */
const roleFor = (map, tier) => [tier.name, ...(tier.aliases ?? [])].map((k) => map?.[k]).find(Boolean);

/** Oyuncunun rank rolünü güncel kademesine göre düzeltir (ayarlıysa). */
async function syncRankRole(guild, g, game, userId, elo) {
  const map = g.settings.rankRoles?.[game];
  if (!map) return;
  const member = guild.members.cache.get(userId) ?? (await guild.members.fetch(userId).catch(() => null));
  if (!member) return;
  const wanted = roleFor(map, tierOf(elo, game));
  const others = Object.values(map).filter((id) => id !== wanted && member.roles.cache.has(id));
  if (others.length) await member.roles.remove(others, '5v5 rank güncellemesi').catch(() => {});
  if (wanted && guild.roles.cache.has(wanted) && !member.roles.cache.has(wanted)) {
    await member.roles.add(wanted, '5v5 rank güncellemesi').catch(() => {});
  }
}

/**
 * Bir oyunun rank rollerini gerçek merdivene göre kurar ya da günceller (tekrar çalıştırmak güvenli):
 * var olan roller adı ve rengiyle düzeltilir (eski adlar ör. Legend -> Challenger olarak yeniden kullanılır),
 * eksik olanlar oluşturulur, merdivende olmayanlar silinir, roller en düşük kademe en altta olacak şekilde dizilir.
 * { created, updated, removed } döndürür.
 */
async function ensureRankRoles(guild, g, game) {
  const ladder = LADDERS[game];
  const stored = ((g.settings.rankRoles ??= {})[game] ??= {});
  await guild.roles.fetch?.().catch(() => {});
  const next = {};
  const used = new Set();
  const result = { created: [], updated: [], removed: [] };

  // En yüksek kademeden başlanır: yeni roller listenin altına eklendiği için sıra kendiliğinden doğru kurulur.
  for (const tier of [...ladder].reverse()) {
    const name = `${GAMES[game].name} • ${tier.name}`;
    const existing = [tier.name, ...(tier.aliases ?? [])].map((k) => guild.roles.cache.get(stored[k])).find((r) => r && !used.has(r.id));
    if (existing) {
      if (existing.name !== name || (existing.colors?.primaryColor ?? existing.color) !== tier.color) {
        await existing.edit({ name, colors: { primaryColor: tier.color }, reason: '5v5 rank rolleri güncellendi' });
        result.updated.push(tier.name);
      }
      next[tier.name] = existing.id;
      used.add(existing.id);
    } else {
      const role = await guild.roles.create({ name, colors: { primaryColor: tier.color }, mentionable: false, reason: '5v5 rank rolleri' });
      next[tier.name] = role.id;
      used.add(role.id);
      result.created.push(tier.name);
    }
  }
  for (const id of Object.values(stored)) {
    if (used.has(id)) continue;
    await guild.roles.cache.get(id)?.delete('Rank merdiveninde yok').catch(() => {});
    result.removed.push(id);
  }
  g.settings.rankRoles[game] = next;

  await arrangeRankRoles(guild, g);
  return result;
}

/**
 * Tüm rank rollerini rol listesinin en altında tek blok olarak dizer: altta Genel, sonra Valorant, en üstte LoL;
 * her oyunda en düşük kademe en altta. Başka rollerin birbirine göre sırası değişmez.
 */
async function arrangeRankRoles(guild, g) {
  if (typeof guild.roles.setPositions !== 'function') return;
  const block = ['genel', 'valorant', 'lol'].flatMap((game) =>
    (LADDERS[game] ?? []).map((t) => guild.roles.cache.get(g.settings.rankRoles?.[game]?.[t.name])).filter(Boolean),
  );
  // Discord konum listesini sürükle-bırak gibi uygular; çakışma çıkmasın diye botun altındaki TÜM roller tam sırayla gönderilir.
  const rankIds = new Set(block.map((r) => r.id));
  const botPosition = guild.members?.me?.roles?.highest?.position ?? Infinity;
  const others = [...guild.roles.cache.values()]
    .filter((r) => r.id !== guild.id && !rankIds.has(r.id) && r.position < botPosition)
    .sort((a, b) => a.position - b.position);
  const order = [...block, ...others];
  const wanted = order.map((role, i) => ({ role: role.id, position: i + 1 }));
  if (wanted.some((w, i) => order[i].position !== w.position)) {
    await guild.roles.setPositions(wanted).catch((err) => console.warn('[rank] roller dizilemedi:', err.message));
  }
}

/** Oyunun tüm kayıtlı oyuncularının rank rollerini güncel ELO'larına göre düzeltir. */
async function resyncRankRoles(guild, g, game) {
  const entries = Object.entries(g.players[game] ?? {});
  for (const [id, p] of entries) await syncRankRole(guild, g, game, id, p.elo);
  return entries.length;
}

function findActiveMatchOf(g, userId) {
  return Object.entries(g.matches).find(([, m]) => m.status !== 'finished' && m.players.includes(userId));
}

const stat = (g, m, id) => getPlayer(g, id, m.game);
const nameOf = (guild, id) => guild.members.cache.get(id)?.displayName ?? `Oyuncu ${id.slice(-4)}`;
const link = (guildId, m, msgId) => `https://discord.com/channels/${guildId}/${m.channelId}/${msgId}`;
const avgElo = (g, m, ids) => Math.round(ids.reduce((s, id) => s + stat(g, m, id).elo, 0) / ids.length);
const currentCaptain = (m) => m.captains[m.order[m.turn] === 'A' ? 0 : 1];
const vetoTeam = (m) => (m.banned.length % 2 === 0 ? 'A' : 'B');
const vetoCaptain = (m) => m.vetoCaptains[vetoTeam(m) === 'A' ? 0 : 1];
const gameTitle = (m) => `${GAMES[m.game].name} ${m.size}v${m.size}`;

function isStaff(interaction, g) {
  return (
    interaction.memberPermissions.has(P.ManageGuild) ||
    Boolean(g.settings.matchRole && interaction.member.roles.cache.has(g.settings.matchRole))
  );
}

function canReport(interaction, g, m) {
  const uid = interaction.user.id;
  return uid === m.hostId || m.captains?.includes(uid) || m.vetoCaptains?.includes(uid) || isStaff(interaction, g);
}

/* ------------------------------------------------------------------ */
/* Mesaj oluşturma                                                     */
/* ------------------------------------------------------------------ */

function playerLines(g, m, ids) {
  return ids.map((id, i) => `${i + 1}. <@${id}> \`${stat(g, m, id).elo}\``).join('\n') || '—';
}

/** "ELO Balanced · Captain Veto · random roles" gibi tek satırlık özet. */
function lobbyInfo(m) {
  const parts = [MODES[m.mode]];
  if (m.game === 'valorant') parts.push(MAP_MODES[m.mapMode]);
  if (m.useRoles) parts.push(`random ${m.game === 'lol' ? 'positions' : 'roles'}`);
  return parts.join(' · ');
}

function teamFields(g, m) {
  const fmt = (ids) =>
    ids.map((id) => `<@${id}> \`${stat(g, m, id).elo}\`${m.assign?.[id] ? ` · ${m.assign[id]}` : ''}`).join('\n') || '—';
  const cap = (t) => (m.captains ? ` · captain <@${m.captains[t === 'A' ? 0 : 1]}>` : '');
  const avg = (t) => (m.teams[t].length ? ` (avg ${avgElo(g, m, m.teams[t])})` : '');
  return [
    { name: `🔵 Team A${avg('A')}${cap('A')}`, value: fmt(m.teams.A), inline: true },
    { name: `🔴 Team B${avg('B')}${cap('B')}`, value: fmt(m.teams.B), inline: true },
  ];
}

/** "Ascent · attack 🔵 Team A · defense 🔴 Team B" (harita seçilmediyse boş). */
function mapLine(m) {
  if (!m.map) return '';
  const def = m.attackers === 'A' ? 'B' : 'A';
  const tag = (t) => (t === 'A' ? '🔵 Team A' : '🔴 Team B');
  return `${m.map} · attack ${tag(m.attackers)} · defense ${tag(def)}`;
}

const cancelButton = (style = ButtonStyle.Danger) =>
  new ButtonBuilder().setCustomId('m:cancel').setLabel('Cancel').setStyle(style);

function render(guild, g, m) {
  const game = GAMES[m.game];
  const tag = `#${m.number}`;
  const panel = (opts) => ui.panel({ footerText: tag, ...opts });

  if (m.status === 'lobby' && m.queue) {
    const role = (id) => m.prefs?.[id] ?? FILL;
    const riot = (id) => g.lolProfiles?.[id]?.riotId;
    const lines = m.players.map((id, i) => `${i + 1}. <@${id}> · ${role(id)} \`${stat(g, m, id).elo}\`${riot(id) ? ` · ${escapeMarkdown(riot(id))}` : ''}`);
    const counts = QUEUE_ROLES.map((r) => `${r} ${m.players.filter((id) => role(id) === r).length}`).join(' · ');
    return {
      content: '',
      embeds: [
        panel({
          title: `${gameTitle(m)} queue`,
          description: [
            '10 kişi olunca takımlar pozisyonlara ve sunucu ELO’suna göre otomatik kurulur.',
            '',
            lines.join('\n') || '—',
            '',
            ui.subtext(counts),
          ].join('\n'),
          footerText: `${tag} · ${m.players.length}/${m.size * 2} · katılmak için /register`,
        }),
      ],
      components: [
        new ActionRowBuilder().addComponents(
          new ButtonBuilder().setCustomId('m:qjoin').setLabel('Join').setStyle(ButtonStyle.Success),
          new ButtonBuilder().setCustomId('m:qrole').setLabel('Change Role').setStyle(ButtonStyle.Primary),
          new ButtonBuilder().setCustomId('m:leave').setLabel('Leave').setStyle(ButtonStyle.Secondary),
          cancelButton(ButtonStyle.Secondary),
        ),
      ],
    };
  }

  if (m.status === 'lobby') {
    return {
      content: '',
      embeds: [
        panel({
          title: `${gameTitle(m)} lobby`,
          description: `${lobbyInfo(m)}\n\n${playerLines(g, m, m.players)}`,
          footerText: `${tag} · ${m.players.length}/${m.size * 2} · host ${m.hostName}`,
        }),
      ],
      components: [
        new ActionRowBuilder().addComponents(
          new ButtonBuilder().setCustomId('m:join').setLabel('Join').setStyle(ButtonStyle.Success),
          new ButtonBuilder().setCustomId('m:leave').setLabel('Leave').setStyle(ButtonStyle.Secondary),
          new ButtonBuilder().setCustomId('m:kickmenu').setLabel('Kick Player').setStyle(ButtonStyle.Secondary).setDisabled(m.players.length < 2),
          cancelButton(),
        ),
      ],
    };
  }

  if (m.status === 'draft') {
    const team = m.order[m.turn];
    const select = new StringSelectMenuBuilder()
      .setCustomId('m:pick')
      .setPlaceholder('Pick a player')
      .addOptions(
        m.pool.map((id) => ({ label: nameOf(guild, id).slice(0, 100), value: id, description: `ELO ${stat(g, m, id).elo}` })),
      );
    return {
      content: `${team === 'A' ? '🔵' : '🔴'} Sıra <@${currentCaptain(m)}> kaptanında.`,
      embeds: [
        panel({
          title: 'Captain draft',
          description: `Pick order: ${m.order.slice(m.turn).join(' › ')}`,
          fields: [...teamFields(g, m), { name: 'Pool', value: playerLines(g, m, m.pool) }],
        }),
      ],
      components: [new ActionRowBuilder().addComponents(select), new ActionRowBuilder().addComponents(cancelButton())],
    };
  }

  if (m.status === 'veto') {
    const team = vetoTeam(m);
    const select = new StringSelectMenuBuilder()
      .setCustomId('m:ban')
      .setPlaceholder('Ban a map')
      .addOptions(m.maps.map((map) => ({ label: map, value: map })));
    const banned = m.banned.map((b) => `~~${b.map}~~ ${b.team === 'A' ? '🔵' : '🔴'}`).join('  ') || 'none yet';
    return {
      content: `${team === 'A' ? '🔵' : '🔴'} Harita banı sırası <@${vetoCaptain(m)}> kaptanında.`,
      embeds: [
        panel({
          title: 'Map veto',
          description: `Banned: ${banned}\nLeft: ${m.maps.join(' · ')}`,
          fields: teamFields(g, m),
          footerText: `${tag} · ban until one map is left`,
        }),
      ],
      components: [new ActionRowBuilder().addComponents(select), new ActionRowBuilder().addComponents(cancelButton())],
    };
  }

  if (m.status === 'playing') {
    const voice = m.voice?.A
      ? `Voice: <#${m.voice.A}> <#${m.voice.B}>`
      : 'Ses kanalları açılamadı. Botun Kanalları Yönet ve Üyeleri Taşı yetkilerini kontrol edin.';
    return {
      content: '',
      embeds: [
        panel({
          title: 'Match started',
          description: [MODES[m.mode], mapLine(m), voice].filter(Boolean).join('\n'),
          fields: teamFields(g, m),
          footerText: `${tag} · host or captains report the result`,
          timestamp: m.startedAt,
        }),
      ],
      components: [
        new ActionRowBuilder().addComponents(
          new ButtonBuilder().setCustomId('m:win:A').setLabel('Team A Won').setEmoji('🔵').setStyle(ButtonStyle.Primary),
          new ButtonBuilder().setCustomId('m:win:B').setLabel('Team B Won').setEmoji('🔴').setStyle(ButtonStyle.Danger),
          cancelButton(ButtonStyle.Secondary),
        ),
      ],
    };
  }

  // finished
  if (m.cancelled) {
    return {
      content: '',
      embeds: [panel({ title: 'Cancelled', description: m.cancelReason ?? 'Maç iptal, herkes dağılabilir.' })],
      components: [],
    };
  }
  const winner = m.result.winner;
  const lines = (team) =>
    m.result.changes
      .filter((c) => c.team === team)
      .map((c) => `<@${c.id}> \`${c.elo}\` ${c.delta >= 0 ? '+' : ''}${c.delta}`)
      .join('\n');
  return {
    content: '',
    embeds: [
      panel({
        title: `Team ${winner} won`,
        description: mapLine(m) || undefined,
        fields: [
          { name: `🔵 Team A${winner === 'A' ? ' · winner' : ''}`, value: lines('A'), inline: true },
          { name: `🔴 Team B${winner === 'B' ? ' · winner' : ''}`, value: lines('B'), inline: true },
        ],
        footerText: `${tag} · ${game.name} ELO updated`,
      }),
    ],
    components: [],
  };
}

async function updateMatchMessage(guild, g, messageId, m) {
  const channel = guild.channels.cache.get(m.channelId);
  const message = await channel?.messages?.fetch(messageId).catch(() => null);
  if (message) await message.edit(render(guild, g, m)).catch(() => {});
}

/* ------------------------------------------------------------------ */
/* Maç akışı                                                           */
/* ------------------------------------------------------------------ */

async function createLobby(interaction, { game, mode, size, mapMode, useRoles }) {
  const g = store.guild(interaction.guildId);
  const active = findActiveMatchOf(g, interaction.user.id);
  if (active) {
    return say(interaction, fail(`Zaten bir maçtasın aga: ${link(interaction.guildId, active[1], active[0])}`));
  }
  if (Object.keys(g.matches).length >= cfg.maxActiveMatches) {
    return say(interaction, fail(`Aynı anda en fazla ${cfg.maxActiveMatches} lobi açık olabiliyor. Açık lobilerden birine gir.`));
  }
  if (useRoles && (size !== 5 || !GAMES[game].roles)) {
    return say(interaction, fail('Rol/pozisyon dağıtımı sadece LoL ve Valorant için, 5v5 maçlarda kullanılabilir.'));
  }
  const m = {
    number: ++g.matchCounter,
    status: 'lobby',
    game,
    mode,
    size,
    mapMode: game === 'valorant' ? mapMode : 'none',
    useRoles: Boolean(useRoles),
    hostId: interaction.user.id,
    hostName: interaction.member.displayName,
    channelId: interaction.channelId,
    players: [interaction.user.id],
    teams: { A: [], B: [] },
    createdAt: Date.now(),
  };
  const payload = render(interaction.guild, g, m);
  const pingRole = g.settings.matchPingRole;
  if (pingRole && interaction.guild.roles.cache.has(pingRole)) {
    payload.content = `<@&${pingRole}> yeni bir ${gameTitle(m)} lobisi açıldı.`;
    payload.allowedMentions = { roles: [pingRole] };
  }
  await interaction.reply(payload);
  const message = await interaction.fetchReply();
  g.matches[message.id] = m;
  store.save();
}

async function beginMatch(interaction, g, m, messageId) {
  const guild = interaction.guild;
  await guild.members.fetch({ user: m.players }).catch(() => {});

  if (m.mode === 'captain') {
    const [capA, capB] = shuffle(m.players);
    m.captains = [capA, capB];
    m.teams = { A: [capA], B: [capB] };
    m.pool = m.players.filter((p) => p !== capA && p !== capB);
    m.order = buildPickOrder(m.pool.length);
    m.turn = 0;
    if (m.pool.length > 0) {
      m.status = 'draft';
      store.save();
      return updateMatchMessage(guild, g, messageId, m);
    }
  } else if (m.mode === 'elo' && m.prefs && GAMES[m.game].roles?.length === m.size) {
    const r = balanceWithRoles(
      m.players.map((id) => ({ id, elo: stat(g, m, id).elo, role: m.prefs[id] ?? FILL })),
      m.size,
      GAMES[m.game].roles,
    );
    m.teams = { A: r.A, B: r.B };
    m.assign = r.assign;
    // Sıra maçında host yoksa sonuç girilemez kalmasın: her takımın en yüksek ELO'lu oyuncusu kaptan olur.
    const top = (ids) => [...ids].sort((a, b) => stat(g, m, b).elo - stat(g, m, a).elo)[0];
    m.captains = [top(r.A), top(r.B)];
  } else if (m.mode === 'elo') {
    m.teams = balanceTeams(m.players.map((id) => ({ id, elo: stat(g, m, id).elo })), m.size);
  } else {
    const mixed = shuffle(m.players);
    m.teams = { A: mixed.slice(0, m.size), B: mixed.slice(m.size) };
  }
  return afterTeams(guild, g, m, messageId);
}

/** Takımlar belli: Valorant ise harita aşaması, değilse direkt maç. */
async function afterTeams(guild, g, m, messageId) {
  if (m.game === 'valorant' && m.mapMode === 'veto') {
    const best = (team) => [...m.teams[team]].sort((a, b) => stat(g, m, b).elo - stat(g, m, a).elo)[0];
    m.vetoCaptains = m.captains ?? [best('A'), best('B')];
    m.maps = [...cfg.valorantMaps];
    m.banned = [];
    m.status = 'veto';
    store.save();
    return updateMatchMessage(guild, g, messageId, m);
  }
  if (m.game === 'valorant' && m.mapMode === 'random') {
    m.map = shuffle(cfg.valorantMaps)[0];
    m.attackers = Math.random() < 0.5 ? 'A' : 'B';
  }
  return launchTeams(guild, g, m, messageId);
}

async function launchTeams(guild, g, m, messageId) {
  m.status = 'playing';
  m.startedAt = Date.now();
  if (m.useRoles && GAMES[m.game].roles && !m.assign) {
    m.assign = { ...assignRoles(m.teams.A, GAMES[m.game].roles), ...assignRoles(m.teams.B, GAMES[m.game].roles) };
  }
  store.save();

  const textChannel = guild.channels.cache.get(m.channelId);
  const parent = g.settings.matchCategory ?? textChannel?.parentId ?? null;
  const me = guild.members.me;

  const make = (team, emoji) => {
    const overwrites = [
      { id: guild.roles.everyone.id, deny: [P.Connect] },
      { id: me.id, allow: [P.ViewChannel, P.Connect, P.ManageChannels, P.MoveMembers] },
      ...m.teams[team].map((id) => ({ id, allow: [P.ViewChannel, P.Connect, P.Speak] })),
    ];
    if (g.settings.matchRole) overwrites.push({ id: g.settings.matchRole, allow: [P.ViewChannel, P.Connect, P.MoveMembers] });
    return guild.channels.create({
      name: `${emoji} ${GAMES[m.game].name} #${m.number} • Team ${team}`,
      type: ChannelType.GuildVoice,
      parent,
      permissionOverwrites: overwrites,
      reason: `5v5 #${m.number}`,
    });
  };

  try {
    const [a, b] = await Promise.all([make('A', '🔵'), make('B', '🔴')]);
    m.voice = { A: a.id, B: b.id };
    await Promise.allSettled(
      ['A', 'B'].flatMap((team) =>
        m.teams[team].map((id) => {
          const member = guild.members.cache.get(id);
          return member?.voice.channelId ? member.voice.setChannel(team === 'A' ? a : b) : null;
        }),
      ),
    );
  } catch (err) {
    console.error('[5v5] ses kanalları açılamadı:', err.message);
    m.voice = null;
  }
  store.save();

  await updateMatchMessage(guild, g, messageId, m);

  const side = (team) =>
    m.teams[team].map((id) => ({
      name: nameOf(guild, id),
      avatarUrl: guild.members.cache.get(id)?.displayAvatarURL?.({ extension: 'png', size: 128 }) ?? null,
      elo: stat(g, m, id).elo,
      role: m.assign?.[id],
    }));
  const startCard = await cards
    .matchResult({
      phase: 'start',
      category: 'Match Started',
      title: `${gameTitle(m)}  •  #${m.number}`,
      subtitle: m.map ? `${m.map}  •  Attack: Team ${m.attackers}   Defense: Team ${m.attackers === 'A' ? 'B' : 'A'}` : MODES[m.mode],
      teams: { A: side('A'), B: side('B') },
    })
    .catch(() => null);
  const riotLine = (team) => {
    const ids = m.teams[team].filter((id) => g.lolProfiles?.[id]?.riotId).map((id) => `<@${id}> ${escapeMarkdown(g.lolProfiles[id].riotId)}`);
    return ids.length ? ui.subtext(`Team ${team} Riot ID: ${ids.join(' · ')}`) : null;
  };
  const riotIds = m.game === 'lol' ? [...['A', 'B'].map(riotLine).filter(Boolean), 'LoL lobisini açmak için maç sahibi veya yönetici **/lollobi** kullanabilir. A mavi, B kırmızı takım.'] : [];
  await textChannel
    ?.send({
      content: [`**${gameTitle(m)}  #${m.number}** başladı. ${m.players.map((id) => `<@${id}>`).join(' ')}`, ...riotIds].join('\n'),
      files: startCard ? [new AttachmentBuilder(startCard, { name: 'mac-basladi.png', description: `${gameTitle(m)} #${m.number} takımları` })] : [],
      components:m.game==='lol'?[new ActionRowBuilder().addComponents(new ButtonBuilder().setCustomId(`m:plan:${messageId}`).setLabel('LoL lobi dosyasını al').setStyle(ButtonStyle.Primary))]:[],
      allowedMentions: { users: m.players },
    })
    .catch(() => {});
}

function applyElo(g, m, winner) {
  const avg = { A: avgElo(g, m, m.teams.A), B: avgElo(g, m, m.teams.B) };
  const changes = [];
  for (const team of ['A', 'B']) {
    const won = team === winner;
    const delta = eloDelta(avg[team], avg[team === 'A' ? 'B' : 'A'], won);
    for (const id of m.teams[team]) {
      const p = stat(g, m, id);
      p.elo = Math.max(0, p.elo + delta);
      if (won) {
        p.wins++;
        p.streak = p.streak > 0 ? p.streak + 1 : 1;
        p.bestStreak = Math.max(p.bestStreak ?? 0, p.streak);
      } else {
        p.losses++;
        p.streak = p.streak < 0 ? p.streak - 1 : -1;
      }
      changes.push({ id, team, delta, elo: p.elo });
    }
  }
  return changes;
}

async function cleanupVoice(guild, g, m) {
  if (!m.voice) return;
  const lobby = g.settings.matchLobbyVoice ? guild.channels.cache.get(g.settings.matchLobbyVoice) : null;
  for (const id of [m.voice.A, m.voice.B]) {
    const channel = guild.channels.cache.get(id);
    if (!channel) continue;
    if (lobby) await Promise.allSettled([...channel.members.values()].map((mem) => mem.voice.setChannel(lobby)));
    await channel.delete('5v5 maçı bitti').catch(() => {});
  }
  m.voice = null;
}

/* ------------------------------------------------------------------ */
/* Buton / menü işleyicileri                                           */
/* ------------------------------------------------------------------ */

async function onJoin(interaction) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[interaction.message.id];
  const uid = interaction.user.id;
  if (!m || m.status !== 'lobby') return say(interaction, fail('Bu lobi kapanmış.'));
  if (m.players.includes(uid)) return say(interaction, fail('Zaten lobidesin aga.'));
  const active = findActiveMatchOf(g, uid);
  if (active) return say(interaction, fail(`Başka maçtasın: ${link(interaction.guildId, active[1], active[0])}`));
  if (m.players.length >= m.size * 2) return say(interaction, fail('Lobi full, geç kaldın.'));

  m.players.push(uid);
  store.save();
  await interaction.deferUpdate();
  if (m.players.length === m.size * 2) return beginMatch(interaction, g, m, interaction.message.id);
  return interaction.editReply(render(interaction.guild, g, m));
}

async function onLeave(interaction) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[interaction.message.id];
  const uid = interaction.user.id;
  if (!m || m.status !== 'lobby') return say(interaction, fail('Bu lobi kapanmış.'));
  if (!m.players.includes(uid)) return say(interaction, fail('Lobide değilsin ki.'));

  m.players = m.players.filter((id) => id !== uid);
  if (m.prefs) delete m.prefs[uid];
  await interaction.deferUpdate();
  if (m.players.length === 0) {
    m.status = 'finished';
    m.cancelled = true;
    m.cancelReason = m.queue ? 'Sırada kimse kalmadı.' : 'Lobide kimse kalmadı.';
    delete g.matches[interaction.message.id];
    store.save();
    return interaction.editReply(render(interaction.guild, g, m));
  }
  if (m.hostId === uid) {
    m.hostId = m.players[0];
    m.hostName = nameOf(interaction.guild, m.hostId);
  }
  store.save();
  return interaction.editReply(render(interaction.guild, g, m));
}

async function onPick(interaction) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[interaction.message.id];
  if (!m || m.status !== 'draft') return say(interaction, fail('Kaptan seçimi aktif değil.'));
  if (interaction.user.id !== currentCaptain(m) && !isStaff(interaction, g)) {
    return say(interaction, fail('Sıra sende değil, bekle.'));
  }
  const picked = interaction.values[0];
  if (!m.pool.includes(picked)) return say(interaction, fail('O oyuncu kapıldı bile.'));

  m.teams[m.order[m.turn]].push(picked);
  m.pool = m.pool.filter((id) => id !== picked);
  m.turn++;
  if (m.pool.length === 1) {
    m.teams[m.order[m.turn]].push(m.pool[0]);
    m.pool = [];
    m.turn++;
  }
  store.save();
  await interaction.deferUpdate();
  if (m.pool.length === 0) return afterTeams(interaction.guild, g, m, interaction.message.id);
  return interaction.editReply(render(interaction.guild, g, m));
}

async function onBan(interaction) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[interaction.message.id];
  if (!m || m.status !== 'veto') return say(interaction, fail('Harita seçimi aktif değil.'));
  if (interaction.user.id !== vetoCaptain(m) && interaction.user.id !== m.hostId && !isStaff(interaction, g)) {
    return say(interaction, fail('Ban sırası sende değil, sabret.'));
  }
  const map = interaction.values[0];
  if (!m.maps.includes(map)) return say(interaction, fail('O map zaten banlı.'));

  m.banned.push({ map, team: vetoTeam(m) });
  m.maps = m.maps.filter((x) => x !== map);
  await interaction.deferUpdate();
  if (m.maps.length === 1) {
    m.map = m.maps[0];
    m.attackers = Math.random() < 0.5 ? 'A' : 'B';
    return launchTeams(interaction.guild, g, m, interaction.message.id);
  }
  store.save();
  return interaction.editReply(render(interaction.guild, g, m));
}

async function onPlan(interaction,messageId){
 const g=store.guild(interaction.guildId),m=g.matches[messageId];
 if(!m||m.game!=='lol'||m.status!=='playing')return say(interaction,fail('Bu LoL maçı aktif değil.'));
 if(interaction.user.id!==m.hostId&&!isStaff(interaction,g))return say(interaction,fail('Lobi dosyasını maç sahibi veya yetkili alabilir.'));
 let plan;try{plan=require('../commands/lol-lobby').makePlan(g,m,interaction.user.id);}catch(err){return say(interaction,fail(err.message));}
 return interaction.reply({flags:EPHEMERAL,content:'LoL Lobi yardımcısında aç. Davetleri oyuncular kabul eder. A mavi, B kırmızı. 2 saat geçerli.',
 files:[new AttachmentBuilder(Buffer.from(JSON.stringify(plan,null,2)),{name:`lol-lobi-${m.number}.json`})],allowedMentions:{parse:[]}});
}
async function onWin(interaction, team) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[interaction.message.id];
  if (!m || m.status !== 'playing') return say(interaction, fail('Bu maç kapanmış.'));
  if (!canReport(interaction, g, m)) return say(interaction, fail('Sonucu sadece host, kaptanlar ve yetkililer girebilir.'));
  return interaction.reply({
    content: `**${team === 'A' ? '🔵 Takım A' : '🔴 Takım B'}** kazandı olarak kaydedilsin mi? ELO değişir, geri alınamaz.`,
    components: [
      new ActionRowBuilder().addComponents(
        new ButtonBuilder().setCustomId(`m:final:${team}:${interaction.message.id}`).setLabel('Onayla').setStyle(ButtonStyle.Success),
      ),
    ],
    flags: EPHEMERAL,
  });
}

async function onFinal(interaction, team, messageId) {
  const guild = interaction.guild;
  const g = store.guild(guild.id);
  const m = g.matches[messageId];
  if (!m || m.status !== 'playing') return interaction.update({ content: 'Bu maç kapanmış.', components: [] });
  if (!canReport(interaction, g, m)) return interaction.update({ content: 'Buna yetkin yok.', components: [] });

  m.status = 'finished';
  m.result = { winner: team, changes: applyElo(g, m, team) };
  m.cleanupAt = Date.now() + cfg.channelDeleteDelayMs;
  g.history.push({
    number: m.number,
    game: m.game,
    size: m.size,
    mode: m.mode,
    mapMode: m.mapMode,
    useRoles: m.useRoles,
    map: m.map ?? null,
    winner: team,
    at: Date.now(),
    changes: m.result.changes,
  });
  if (g.history.length > 300) g.history.splice(0, g.history.length - 300);
  store.save();
  await interaction.update({ content: '', embeds: [ui.ok('Sonuç kaydedildi.')], components: [] });
  await updateMatchMessage(guild, g, messageId, m);

  const closing = m.voice
    ? `Takım ses kanalları <t:${unix(m.cleanupAt)}:R> kapanacak${g.settings.matchLobbyVoice ? ', oyuncular lobi ses kanalına taşınacak' : ''}.`
    : 'Maç sona erdi.';
  const againRow = new ActionRowBuilder().addComponents(
    m.queue
      ? new ButtonBuilder().setCustomId('m:qjoin').setLabel('Queue Again').setStyle(ButtonStyle.Primary)
      : new ButtonBuilder().setCustomId(`m:again:${m.number}`).setLabel('Rematch Lobby').setStyle(ButtonStyle.Secondary),
  );
  const teamRows = (t) =>
    m.result.changes
      .filter((c) => c.team === t)
      .map((c) => ({
        name: nameOf(guild, c.id),
        avatarUrl: guild.members.cache.get(c.id)?.displayAvatarURL?.({ extension: 'png', size: 128 }) ?? null,
        elo: c.elo,
        delta: c.delta,
      }));
  const defenders = m.attackers === 'A' ? 'B' : 'A';
  const card = await cards
    .matchResult({
      category: 'Match Result',
      title: `${gameTitle(m)}  •  #${m.number}`,
      subtitle: m.map ? `${m.map}  •  Attack: Team ${m.attackers}   Defense: Team ${defenders}` : MODES[m.mode],
      winner: team,
      teams: { A: teamRows('A'), B: teamRows('B') },
    })
    .catch(() => null);
  await guild.channels.cache
    .get(m.channelId)
    ?.send(
      card
        ? {
            content: ui.subtext(closing),
            files: [new AttachmentBuilder(card, { name: 'mac-sonucu.png', description: `${gameTitle(m)} #${m.number} result: Team ${team} won` })],
            components: [againRow],
          }
        : { embeds: [ui.info(`**${gameTitle(m)}  #${m.number}**  ${closing}`)], components: [againRow] },
    )
    .catch(() => {});
  await Promise.allSettled(m.result.changes.map((c) => syncRankRole(guild, g, m.game, c.id, c.elo)));
}

async function onAgain(interaction, number) {
  const g = store.guild(interaction.guildId);
  const entry = g.history.findLast((h) => h.number === Number(number));
  if (!entry) return say(interaction, fail('Bu maçın kaydı artık bulunmuyor.'));
  return createLobby(interaction, { game: entry.game, mode: entry.mode, size: entry.size, mapMode: entry.mapMode ?? 'veto', useRoles: entry.useRoles });
}

/* ------------------------------------------------------------------ */
/* LoL sırası (/register)                                              */
/* ------------------------------------------------------------------ */

const QUEUE_ROLES = [...GAMES.lol.roles, FILL];

/** Sunucudaki açık LoL sırası: [messageId, maç] ya da undefined. */
function findQueue(g) {
  return Object.entries(g.matches).find(([, m]) => m.queue && m.status === 'lobby');
}

// Aynı anda gelen kayıtlar iki ayrı sıra açmasın / 10 kişiyi aşmasın diye sunucu başına sıralı çalışır.
const queueLocks = new Map();
function withLock(key, fn) {
  const run = (queueLocks.get(key) ?? Promise.resolve()).then(fn, fn);
  const settled=run.catch(() => {});
  queueLocks.set(key, settled);
  settled.finally(()=>{if(queueLocks.get(key)===settled)queueLocks.delete(key);});
  return run;
}

/** Pozisyon seçici (ephemeral): bir kez seçilir, sonra tek tıkla sıraya girilir. */
function rolePicker(note = 'Hangi pozisyon? Bir kez seçilir, sonraki maçlarda hatırlanır.') {
  const btn = (r) =>
    new ButtonBuilder().setCustomId(`m:qpick:${r}`).setLabel(r).setStyle(r === FILL ? ButtonStyle.Secondary : ButtonStyle.Primary);
  return {
    embeds: [ui.info(note)],
    components: [new ActionRowBuilder().addComponents(...GAMES.lol.roles.map(btn)), new ActionRowBuilder().addComponents(btn(FILL))],
    flags: EPHEMERAL,
  };
}

/** Kayıtlı LoL profili (pozisyon, Riot ID). */
function lolProfile(g, userId) {
  return ((g.lolProfiles ??= {})[userId] ??= {});
}

/**
 * LoL sırasına girer; zaten sıradaysa pozisyonunu günceller. Sıra yoksa 5v5 kanalında (yoksa komutun yazıldığı kanalda) açar,
 * 10 kişi olunca maçı başlatır. Kullanıcıya gösterilecek embed'i döndürür.
 */
function joinQueue(interaction, role, { riotId } = {}) {
  return withLock(interaction.guildId, async () => {
    const { guild } = interaction;
    const g = store.guild(guild.id);
    const uid = interaction.user.id;
    if (!QUEUE_ROLES.includes(role)) return fail('Geçersiz pozisyon.');
    const profile = lolProfile(g, uid);
    profile.role = role;
    if (riotId) profile.riotId = riotId;

    const pendingReady=Object.entries(g.matches).find(([,m])=>m.queue&&m.status==='ready'&&m.players.includes(uid));
    if(pendingReady)return ui.info(`Maç başlatılıyor: ${link(guild.id,pendingReady[1],pendingReady[0])}`);
    const entry = findQueue(g);
    if (entry?.[1].players.includes(uid)) {
      const [messageId, m] = entry;
      m.prefs[uid] = role;
      store.save();
      await updateMatchMessage(guild, g, messageId, m);
      return ui.ok(`Pozisyonun ${role} oldu. Sıra: ${m.players.length}/${m.size * 2}`);
    }
    const active = findActiveMatchOf(g, uid);
    if (active) {
      store.save();
      return fail(`Zaten bir maçtasın aga: ${link(guild.id, active[1], active[0])}`);
    }

    if (!entry) {
      if (Object.keys(g.matches).length >= cfg.maxActiveMatches) return fail(`Aynı anda en fazla ${cfg.maxActiveMatches} aktif lobi/maç olabilir.`);
      const channel = (g.settings.matchChannel && guild.channels.cache.get(g.settings.matchChannel)) || interaction.channel;
      if (!channel?.send) return fail('Sıranın açılacağı kanal bulunamadı. /kurulum ile 5v5 kanalını kurun.');
      const m = {
        number: ++g.matchCounter,
        status: 'lobby',
        queue: true,
        game: 'lol',
        mode: 'elo',
        size: 5,
        mapMode: 'none',
        useRoles: true,
        prefs: { [uid]: role },
        hostId: uid,
        hostName: interaction.member?.displayName ?? interaction.user.username,
        channelId: channel.id,
        players: [uid],
        teams: { A: [], B: [] },
        createdAt: Date.now(),
        lastJoinAt: Date.now(),
      };
      const payload = render(guild, g, m);
      const pingRole = g.settings.matchPingRole;
      if (pingRole && guild.roles.cache.has(pingRole)) {
        payload.content = `<@&${pingRole}> LoL sırası açıldı, katılmak için /register yazın.`;
        payload.allowedMentions = { roles: [pingRole] };
      }
      const message = await channel.send(payload);
      g.matches[message.id] = m;
      store.save();
      return ui.ok(`Sıraya girdiniz: ${role} · 1/10\n${link(guild.id, m, message.id)}`);
    }

    const [messageId, m] = entry;
    m.players.push(uid);
    m.prefs[uid] = role;
    m.lastJoinAt = Date.now();
    store.save();
    if (m.players.length >= m.size * 2) {
      await beginMatch({ guild }, g, m, messageId);
      return ui.ok(`Sıra doldu, maç başladı. Pozisyonun: ${role}\n${link(guild.id, m, messageId)}`);
    }
    await updateMatchMessage(guild, g, messageId, m);
    if (!m.nudged && m.players.length === m.size * 2 - 2) await nudge(guild, g, m);
    return ui.ok(`Sıraya girdiniz: ${role} · ${m.players.length}/${m.size * 2}\n${link(guild.id, m, messageId)}`);
  });
}

/** Sıra dolmak üzereyken (2 yer kala) bir kez duyuru yapar; ping rolü ayarlıysa etiketler. */
async function nudge(guild, g, m) {
  m.nudged = true;
  store.save();
  const pingRole = g.settings.matchPingRole && guild.roles.cache.has(g.settings.matchPingRole) ? g.settings.matchPingRole : null;
  await guild.channels.cache
    .get(m.channelId)
    ?.send({
      content: `${pingRole ? `<@&${pingRole}> ` : ''}LoL sırasında 2 yer kaldı, gelen /register yazsın.`,
      allowedMentions: { roles: pingRole ? [pingRole] : [] },
    })
    .catch(() => {});
}

/** LoL sırasından çıkar. Kullanıcıya gösterilecek embed'i döndürür. */
function leaveQueue(interaction) {
  return withLock(interaction.guildId, async () => {
    const { guild } = interaction;
    const g = store.guild(guild.id);
    const uid = interaction.user.id;
    const entry = findQueue(g);
    if (!entry?.[1].players.includes(uid)) return fail('Sırada değilsin ki.');
    const [messageId, m] = entry;
    m.players = m.players.filter((id) => id !== uid);
    delete m.prefs[uid];
    if (!m.players.length) {
      m.status = 'finished';
      m.cancelled = true;
      m.cancelReason = 'Sırada kimse kalmadı.';
      await updateMatchMessage(guild, g, messageId, m);
      delete g.matches[messageId];
    } else {
      if (m.hostId === uid) {
        m.hostId = m.players[0];
        m.hostName = nameOf(guild, m.hostId);
      }
      await updateMatchMessage(guild, g, messageId, m);
    }
    store.save();
    return ui.ok('Sıradan çıktın.');
  });
}

/** Sıra mesajındaki Join ya da paneldeki LoL butonu: kayıtlı pozisyon varsa direkt sıraya alır, yoksa seçtirir. */
async function onQueueJoin(interaction) {
  const g = store.guild(interaction.guildId);
  const saved = g.lolProfiles?.[interaction.user.id]?.role;
  if (!saved) return interaction.reply(rolePicker());
  await interaction.deferReply({ flags: EPHEMERAL });
  return interaction.editReply({ embeds: [await joinQueue(interaction, saved)] });
}

/** Pozisyon seçicideki butonlar. */
async function onQueuePick(interaction, role) {
  await interaction.deferUpdate();
  return interaction.editReply({ embeds: [await joinQueue(interaction, role)], components: [] });
}

/** Panel butonu: varsayılan ayarlarla (ELO dengeli, 5v5) hızlı lobi. */
async function onQuickLobby(interaction, game) {
  if (!GAMES[game]) return undefined;
  if (game === 'lol') return onQueueJoin(interaction);
  return createLobby(interaction, { game, mode: 'elo', size: 5, mapMode: 'veto', useRoles: false });
}

/** Tek tıkla lobi açan kalıcı panel mesajı (banner görselli). */
async function panelPayload(guild) {
  const png = cards.banner({ category: '5v5', title: 'Match Center', subtitle: 'Valorant, LoL, General', split: true });
  const description =
    'LoL: /register veya LoL butonu. Pozisyon bir kez seçilir; 10 kişi olunca maç başlar.\nValorant ve General: butona bas. Lobi dolunca takımlar ELO\'ya göre kurulur.';
  return {
    embeds: [
      png
        ? ui.panel({ description, image: 'attachment://panel.png' })
        : ui.panel({ category: '5v5', title: 'Match Center', description, thumbnail: guild.iconURL() ?? undefined }),
    ],
    files: png ? [new AttachmentBuilder(png, { name: 'panel.png', description: '5v5 Match Center' })] : [],
    components: [
      new ActionRowBuilder().addComponents(
        new ButtonBuilder().setCustomId('m:new:valorant').setLabel('Valorant 5v5').setStyle(ButtonStyle.Primary),
        new ButtonBuilder().setCustomId('m:new:lol').setLabel('LoL 5v5').setStyle(ButtonStyle.Primary),
        new ButtonBuilder().setCustomId('m:new:genel').setLabel('General 5v5').setStyle(ButtonStyle.Secondary),
      ),
    ],
  };
}

async function onKickMenu(interaction) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[interaction.message.id];
  if (!m || m.status !== 'lobby') return say(interaction, fail('Bu lobi kapanmış.'));
  if (interaction.user.id !== m.hostId && !isStaff(interaction, g)) return say(interaction, fail('Adam atmak host ve yetkililerin işi.'));
  const candidates = m.players.filter((id) => id !== m.hostId);
  if (!candidates.length) return say(interaction, fail('Atacak kimse kalmadı.'));
  return interaction.reply({
    embeds: [ui.info('Çıkarılacak oyuncuyu seç.')],
    components: [
      new ActionRowBuilder().addComponents(
        new StringSelectMenuBuilder()
          .setCustomId(`m:kick:${interaction.message.id}`)
          .setPlaceholder('Oyuncu seçin')
          .addOptions(candidates.map((id) => ({ label: nameOf(interaction.guild, id).slice(0, 100), value: id }))),
      ),
    ],
    flags: EPHEMERAL,
  });
}

async function onKick(interaction, messageId) {
  const g = store.guild(interaction.guildId);
  const m = g.matches[messageId];
  if (!m || m.status !== 'lobby') return interaction.update({ embeds: [fail('Bu lobi kapanmış.')], components: [] });
  if (interaction.user.id !== m.hostId && !isStaff(interaction, g)) return interaction.update({ embeds: [fail('Buna yetkin yok.')], components: [] });
  const target = interaction.values[0];
  m.players = m.players.filter((id) => id !== target || id === m.hostId);
  store.save();
  await interaction.update({ embeds: [ui.ok(`<@${target}> lobiden çıkarıldı.`)], components: [] });
  await updateMatchMessage(interaction.guild, g, messageId, m);
}

async function onCancel(interaction) {
  const guild = interaction.guild;
  const g = store.guild(guild.id);
  const messageId = interaction.message.id;
  const m = g.matches[messageId];
  if (!m || m.status === 'finished') return say(interaction, fail('Bu maç bitti zaten, GG.'));
  const queueLobby = m.queue && m.status === 'lobby';
  if (queueLobby ? !isStaff(interaction, g) : !canReport(interaction, g, m)) {
    return say(interaction, fail(queueLobby ? 'Sırayı sadece yetkililer kapatır. Çıkacaksan Leave\'e bas.' : 'Sadece host, kaptanlar ve yetkililer iptal edebilir.'));
  }

  await interaction.deferUpdate();
  m.status = 'finished';
  m.cancelled = true;
  m.cancelReason = `${interaction.member.displayName} tarafından iptal edildi.`;
  await cleanupVoice(guild, g, m);
  delete g.matches[messageId];
  store.save();
  await interaction.editReply(render(guild, g, m));
}

/* ------------------------------------------------------------------ */
/* Arka plan temizliği                                                 */
/* ------------------------------------------------------------------ */

async function sweep(client) {
  const now = Date.now();
  for (const guild of client.guilds.cache.values()) {
    const g = store.guild(guild.id);
    for (const [messageId, m] of Object.entries(g.matches)) {
      try {
        if (m.status === 'finished') {
          if (!m.cleanupAt || m.cleanupAt <= now) {
            await cleanupVoice(guild, g, m);
            delete g.matches[messageId];
          }
          continue;
        }
        // Önceki sürümden kalan hazır kontrollerini oyuncu kaybetmeden devam ettir.
        if (m.status === 'ready' || (m.queue && m.status === 'lobby' && m.players.length === m.size * 2)) {
          await withLock(guild.id, async () => {
            if (!['ready', 'lobby'].includes(m.status)) return;
            if (m.players.length === m.size * 2) {
              m.status = 'starting';
              store.save();
              await beginMatch({ guild }, g, m, messageId);
            } else {
              m.status = 'lobby';
              m.lastJoinAt = now;
              store.save();
              await updateMatchMessage(guild, g, messageId, m);
            }
          });
          continue;
        }
        const expired =
          m.status === 'lobby'
            ? now - (m.queue ? m.lastJoinAt ?? m.createdAt : m.createdAt) > cfg.lobbyTimeoutMs
            : now - (m.startedAt ?? m.createdAt) > cfg.playingTimeoutMs;
        if (expired) {
          m.status = 'finished';
          m.cancelled = true;
          m.cancelReason = 'Süre dolduğu için otomatik kapatıldı.';
          await cleanupVoice(guild, g, m);
          await updateMatchMessage(guild, g, messageId, m);
          delete g.matches[messageId];
        }
      } catch (err) {
        console.error('[5v5] sweep hatası:', err.message);
      }
    }
  }
  store.save();
}

module.exports = {
  prefix: 'm',
  MODES,
  GAMES,
  MAP_MODES,
  // saf fonksiyonlar
  expectedScore,
  eloDelta,
  balanceTeams,
  buildPickOrder,
  assignRoles,
  balanceWithRoles,
  FILL,
  QUEUE_ROLES,
  // veri
  getPlayer,
  tierOf,
  TIERS,
  LADDERS,
  syncRankRole,
  ensureRankRoles,
  arrangeRankRoles,
  resyncRankRoles,
  findActiveMatchOf,
  isStaff,
  render,
  panelPayload,
  rolePicker,
  findQueue,
  // akış
  joinQueue,
  leaveQueue,
  createLobby,
  cleanupVoice,
  updateMatchMessage,
  sweep,
  async button(interaction, [action, a, b]) {
    switch (action) {
      case 'ready':
      case 'decline': return say(interaction, ui.info('Hazır kontrolü kaldırıldı. 10 kişi dolunca maç otomatik başlar.'));
      case 'plan': return onPlan(interaction,a);
      case 'join':
        return onJoin(interaction);
      case 'leave':
        return onLeave(interaction);
      case 'cancel':
        return onCancel(interaction);
      case 'win':
        return onWin(interaction, a);
      case 'final':
        return onFinal(interaction, a, b);
      case 'kickmenu':
        return onKickMenu(interaction);
      case 'again':
        return onAgain(interaction, a);
      case 'new':
        return onQuickLobby(interaction, a);
      case 'qjoin':
        return onQueueJoin(interaction);
      case 'qrole':
        return interaction.reply(rolePicker('Yeni pozisyonunuzu seçin.'));
      case 'qpick':
        return onQueuePick(interaction, a);
    }
  },
  async select(interaction, [action, arg]) {
    if (action === 'pick') return onPick(interaction);
    if (action === 'ban') return onBan(interaction);
    if (action === 'kick') return onKick(interaction, arg);
  },
};
