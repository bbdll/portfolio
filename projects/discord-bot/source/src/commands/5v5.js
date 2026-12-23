const { ActionRowBuilder, AttachmentBuilder, ButtonBuilder, ButtonStyle, ChannelType, PermissionFlagsBits, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const match = require('../features/match');
const cards = require('../utils/cards');
const pager = require('../features/pager');
const { fail, ok, say, unix } = require('../utils/helpers');

const { GAMES, MODES, MAP_MODES, LADDERS, tierOf } = match;

const gameChoices = Object.entries(GAMES).map(([value, g]) => ({ name: g.full, value }));
const choices = (obj) => Object.entries(obj).map(([value, name]) => ({ name, value }));

const requireManager = (interaction) => {
  if (interaction.memberPermissions.has(PermissionFlagsBits.ManageGuild)) return true;
  say(interaction, fail('Bu komut için **Sunucuyu Yönet** yetkisi gerekiyor.'));
  return false;
};

const record = (p, game) => {
  const games = p.wins + p.losses;
  const rate = games ? Math.round((p.wins / games) * 100) : 0;
  const streak = p.streak > 0 ? `${p.streak} ${p.streak === 1 ? 'win' : 'wins'}` : p.streak < 0 ? `${-p.streak} ${p.streak === -1 ? 'loss' : 'losses'}` : '—';
  return `**${tierOf(p.elo, game).label}**  ${ui.num(p.elo)} ELO\n${p.wins}W  ${p.losses}L  •  ${rate}%\n${ui.subtext(`Streak: ${streak}  •  Best streak: ${p.bestStreak ?? 0}`)}`;
};

const handlers = {
  async kur(interaction) {
    const game = interaction.options.getString('oyun', true);
    return match.createLobby(interaction, {
      game,
      mode: interaction.options.getString('mod') ?? 'random',
      size: interaction.options.getInteger('takim_boyutu') ?? 5,
      mapMode: interaction.options.getString('harita') ?? 'veto',
      useRoles: interaction.options.getBoolean('roller') ?? false,
    });
  },

  async siralama(interaction) {
    return pager.reply(interaction, 'elo', interaction.options.getString('oyun', true));
  },

  async profil(interaction) {
    const user = interaction.options.getUser('kullanici') ?? interaction.user;
    const g = store.guild(interaction.guildId);
    const form = (key) =>
      g.history
        .filter((h) => h.game === key && h.changes.some((c) => c.id === user.id))
        .slice(-5)
        .map((h) => (h.changes.find((c) => c.id === user.id).team === h.winner ? 'W' : 'L'))
        .join(' ');
    const played = Object.entries(GAMES)
      .map(([key, game]) => [key, game, g.players[key]?.[user.id]])
      .filter(([, , p]) => p && p.wins + p.losses > 0);

    if (cards.available()) {
      await interaction.deferReply();
      const png = await cards.profile({
        name: user.displayName,
        avatarUrl: user.displayAvatarURL({ extension: 'png', size: 256 }),
        games: played.map(([key, game, p]) => {
          const tier = tierOf(p.elo, key);
          return {
            name: game.name,
            tier: { name: tier.name, color: tier.color, level: tier.level, label: tier.label },
            elo: p.elo,
            wins: p.wins,
            losses: p.losses,
            form: form(key).split(' ').filter(Boolean),
          };
        }),
      });
      if (png) {
        const file = new AttachmentBuilder(png, { name: 'profil.png', description: `${user.displayName} 5v5 profili` });
        return interaction.editReply({ files: [file] });
      }
    }
    const send = interaction.deferred ? (p) => interaction.editReply(p) : (p) => interaction.reply(p);
    const fields = played.map(([key, game, p]) => ({ name: game.full, value: `${record(p, key)}${form(key) ? `\nForm  \`${form(key)}\`` : ''}`, inline: true }));
    return send({
      embeds: [
        ui.panel({
          category: '5v5',
          title: user.displayName,
          thumbnail: user.displayAvatarURL({ size: 256 }),
          description: fields.length ? undefined : 'Henüz maç oynamamış.',
          fields,
        }),
      ],
      allowedMentions: { parse: [] },
    });
  },

  async ayarla(interaction) {
    if (!requireManager(interaction)) return;
    const g = store.guild(interaction.guildId);
    const category = interaction.options.getChannel('kategori');
    const lobby = interaction.options.getChannel('lobi_ses');
    const role = interaction.options.getRole('yetkili_rol');
    const ping = interaction.options.getRole('ping_rol');
    if (ping) g.settings.matchPingRole = ping.id;
    if (category) g.settings.matchCategory = category.id;
    if (lobby) g.settings.matchLobbyVoice = lobby.id;
    if (role) g.settings.matchRole = role.id;
    store.save();
    const s = g.settings;
    return say(
      interaction,
      ok(
        [
          '**5v5 ayarları**',
          `Takım kanalları kategorisi: ${s.matchCategory ? `<#${s.matchCategory}>` : 'lobi kanalıyla aynı kategori'}`,
          `Lobi ses kanalı (maç sonrası dönülecek): ${s.matchLobbyVoice ? `<#${s.matchLobbyVoice}>` : 'yok'}`,
          `Yetkili rolü: ${s.matchRole ? `<@&${s.matchRole}>` : 'yok (sadece Sunucuyu Yönet yetkisi)'}`,
          `Lobi ping rolü: ${s.matchPingRole ? `<@&${s.matchPingRole}>` : 'yok'}`,
        ].join('\n'),
      ),
    );
  },

  async sifirla(interaction) {
    if (!requireManager(interaction)) return;
    const user = interaction.options.getUser('kullanici', true);
    const game = interaction.options.getString('oyun');
    const g = store.guild(interaction.guildId);
    for (const key of game ? [game] : Object.keys(GAMES)) delete g.players[key]?.[user.id];
    store.save();
    return say(interaction, ok(`${user} için ${game ? GAMES[game].full : 'tüm oyunlardaki'} 5v5 istatistikleri sıfırlandı.`));
  },

  async 'elo-ayarla'(interaction) {
    if (!requireManager(interaction)) return;
    const user = interaction.options.getUser('kullanici', true);
    const game = interaction.options.getString('oyun', true);
    const elo = interaction.options.getInteger('deger', true);
    const g = store.guild(interaction.guildId);
    match.getPlayer(g, user.id, game).elo = elo;
    store.save();
    return say(interaction, ok(`${user} için ${GAMES[game].full} ELO değeri **${elo}** yapıldı.`));
  },

  async panel(interaction) {
    if (!requireManager(interaction)) return;
    const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
    await channel.send(await match.panelPayload(interaction.guild));
    return say(interaction, ok(`Maç paneli ${channel} kanalına gönderildi.`));
  },

  async gecmis(interaction) {
    const user = interaction.options.getUser('kullanici');
    const g = store.guild(interaction.guildId);
    const list = user ? g.history.filter((h) => h.changes.some((c) => c.id === user.id)) : g.history;
    if (!list.length) return say(interaction, fail(user ? `${user} daha hiç maç atmamış.` : 'Daha biten maç yok.'));
    const rows = list
      .slice(-10)
      .reverse()
      .map((h) => {
        const head = `**#${h.number}**  ${GAMES[h.game].name} ${h.size}v${h.size}${h.map ? `  •  ${h.map}` : ''}`;
        const when = ui.subtext(`<t:${unix(h.at)}:R>`);
        if (!user) return `${head}  Team ${h.winner} won  ${when}`;
        const c = h.changes.find((x) => x.id === user.id);
        return `${head}  ${c.team === h.winner ? 'Win' : 'Loss'}  \`${c.delta >= 0 ? '+' : ''}${c.delta}\`  ${when}`;
      });
    return interaction.reply({
      embeds: [ui.panel({ category: '5v5', title: user ? `${user.displayName} • Match history` : 'Recent matches', description: rows.join('\n'), footerText: `${list.length} matches` })],
      allowedMentions: { parse: [] },
    });
  },

  async 'rank-rolleri'(interaction) {
    if (!requireManager(interaction)) return;
    const game = interaction.options.getString('oyun', true);
    const enable = interaction.options.getString('durum', true) === 'olustur';
    const g = store.guild(interaction.guildId);
    g.settings.rankRoles ??= {};
    await interaction.deferReply({ flags: 64 });

    if (!enable) {
      const map = g.settings.rankRoles[game];
      if (!map) return interaction.editReply({ embeds: [fail('Bu oyun için rank rolü yok.')] });
      for (const id of Object.values(map)) await interaction.guild.roles.cache.get(id)?.delete('5v5 rank rolleri kaldırıldı').catch(() => {});
      delete g.settings.rankRoles[game];
      store.save();
      return interaction.editReply({ embeds: [ok(`${GAMES[game].full} rank rolleri silindi.`)] });
    }

    let result;
    try {
      result = await match.ensureRankRoles(interaction.guild, g, game);
    } catch (err) {
      return interaction.editReply({ embeds: [fail(`Roller oluşturulamadı: ${err.message}\nBotun **Rolleri Yönet** yetkisi olmalı.`)] });
    }
    store.save();
    const synced = await match.resyncRankRoles(interaction.guild, g, game);
    const ladder = LADDERS[game].map((t) => `\`${t.name}\``).join(', ');
    const changes = [
      result.created.length ? `${result.created.length} yeni rol` : null,
      result.updated.length ? `${result.updated.length} rol güncellendi` : null,
      result.removed.length ? `${result.removed.length} eski rol silindi` : null,
    ].filter(Boolean);
    return interaction.editReply({
      embeds: [ok(`${GAMES[game].full} rank rolleri hazır: ${ladder}${changes.length ? `\n${changes.join(', ')}.` : '\nTüm roller zaten güncel.'}\n${ui.subtext(`${synced} oyuncunun rolü ELO değerine göre ayarlandı. Roller her maç sonunda otomatik güncellenir.`)}`)],
    });
  },

  async temizle(interaction) {
    if (!requireManager(interaction)) return;
    await interaction.deferReply({ flags: 64 });
    const g = store.guild(interaction.guildId);
    const entries = Object.entries(g.matches);
    for (const [messageId, m] of entries) {
      await match.cleanupVoice(interaction.guild, g, m);
      m.status = 'finished';
      m.cancelled = true;
      m.cancelReason = `${interaction.member.displayName} tüm maçları kapattı.`;
      await match.updateMatchMessage(interaction.guild, g, messageId, m);
      delete g.matches[messageId];
    }
    store.save();
    return interaction.editReply({ embeds: [ok(`${entries.length} aktif lobi/maç kapatıldı.`)] });
  },
};

module.exports = {
  category: '5v5',
  data: new SlashCommandBuilder()
    .setName('5v5')
    .setDescription('5v5 maç sistemi (LoL, Valorant, Genel)')
    .addSubcommand((s) =>
      s
        .setName('kur')
        .setDescription('Yeni bir 5v5 lobisi aç')
        .addStringOption((o) => o.setName('oyun').setDescription('Hangi oyun?').setRequired(true).addChoices(...gameChoices))
        .addStringOption((o) => o.setName('mod').setDescription('Takımlar nasıl kurulsun? (varsayılan: rastgele)').addChoices(...choices(MODES)))
        .addIntegerOption((o) =>
          o.setName('takim_boyutu').setDescription('Takım başına oyuncu (varsayılan 5, test için 1-4 de olur)').setMinValue(1).setMaxValue(5),
        )
        .addStringOption((o) =>
          o.setName('harita').setDescription('Sadece Valorant: harita nasıl seçilsin? (varsayılan: ban/pick)').addChoices(...choices(MAP_MODES)),
        )
        .addBooleanOption((o) => o.setName('roller').setDescription('LoL pozisyonlarını / Valorant rollerini rastgele dağıt (sadece 5v5)')),
    )
    .addSubcommand((s) =>
      s
        .setName('siralama')
        .setDescription('ELO sıralaması (ilk 10)')
        .addStringOption((o) => o.setName('oyun').setDescription('Hangi oyun?').setRequired(true).addChoices(...gameChoices)),
    )
    .addSubcommand((s) =>
      s
        .setName('profil')
        .setDescription('5v5 istatistiklerini göster')
        .addUserOption((o) => o.setName('kullanici').setDescription('Kimin profili? (varsayılan: siz)')),
    )
    .addSubcommand((s) =>
      s
        .setName('ayarla')
        .setDescription('[Yetkili] 5v5 ayarları')
        .addChannelOption((o) =>
          o.setName('kategori').setDescription('Takım ses kanallarının açılacağı kategori').addChannelTypes(ChannelType.GuildCategory),
        )
        .addChannelOption((o) =>
          o.setName('lobi_ses').setDescription('Maç bitince oyuncuların taşınacağı ses kanalı').addChannelTypes(ChannelType.GuildVoice),
        )
        .addRoleOption((o) => o.setName('yetkili_rol').setDescription('Sonuç girebilen / maç iptal edebilen rol'))
        .addRoleOption((o) => o.setName('ping_rol').setDescription('Yeni lobi açılınca etiketlenecek rol')),
    )
    .addSubcommand((s) =>
      s
        .setName('panel')
        .setDescription('[Yetkili] Tek tıkla lobi açan maç panelini gönder')
        .addChannelOption((o) => o.setName('kanal').setDescription('Panelin gönderileceği kanal').addChannelTypes(ChannelType.GuildText, ChannelType.GuildAnnouncement)),
    )
    .addSubcommand((s) =>
      s
        .setName('gecmis')
        .setDescription('Son maçları göster')
        .addUserOption((o) => o.setName('kullanici').setDescription('Sadece bu oyuncunun maçları')),
    )
    .addSubcommand((s) =>
      s
        .setName('rank-rolleri')
        .setDescription('[Yetkili] ELO kademelerine göre otomatik rank rolleri oluştur / kaldır')
        .addStringOption((o) => o.setName('oyun').setDescription('Hangi oyun?').setRequired(true).addChoices(...gameChoices))
        .addStringOption((o) => o.setName('durum').setDescription('Ne yapılsın?').setRequired(true).addChoices({ name: 'Oluştur / güncelle', value: 'olustur' }, { name: 'Kaldır', value: 'kaldir' })),
    )
    .addSubcommand((s) =>
      s
        .setName('sifirla')
        .setDescription("[Yetkili] Bir oyuncunun 5v5 istatistiklerini sıfırla")
        .addUserOption((o) => o.setName('kullanici').setDescription('Oyuncu').setRequired(true))
        .addStringOption((o) => o.setName('oyun').setDescription('Boş bırakırsan hepsi sıfırlanır').addChoices(...gameChoices)),
    )
    .addSubcommand((s) =>
      s
        .setName('elo-ayarla')
        .setDescription('[Yetkili] Bir oyuncunun ELO değerini elle ayarla')
        .addUserOption((o) => o.setName('kullanici').setDescription('Oyuncu').setRequired(true))
        .addStringOption((o) => o.setName('oyun').setDescription('Hangi oyun?').setRequired(true).addChoices(...gameChoices))
        .addIntegerOption((o) => o.setName('deger').setDescription('Yeni ELO').setRequired(true).setMinValue(0).setMaxValue(5000)),
    )
    .addSubcommand((s) => s.setName('temizle').setDescription('[Yetkili] Tüm aktif lobi ve maçları kapat')),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
