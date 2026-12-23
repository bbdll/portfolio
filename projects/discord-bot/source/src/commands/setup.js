const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { fail, say } = require('../utils/helpers');
const match = require('../features/match');
const tickets = require('../features/tickets');

const MODULES = ['gunlukler', 'ses_odalari', 'maclar', 'seviye', 'ticket', 'karsilama'];

/**
 * Sunucu kurulumu: gerekli kategori/kanalları oluşturur, ayarları kaydeder, panelleri gönderir.
 * Tekrar çalıştırılabilir: zaten kurulu olan bölümleri atlar. /kurulum ve `npm run setup` aynı işi yapar.
 * modules boşsa hepsi (ticket yalnızca yetkili rol verilmişse) kurulur.
 */
async function run(guild, { modules: requested = [], staffRole = null } = {}) {
  const g = store.guild(guild.id);
  const s = g.settings;
  const me = guild.members.me;
  const everyone = guild.roles.everyone.id;
  const botAllow = { id: me.id, allow: [P.ViewChannel, P.SendMessages, P.EmbedLinks, P.AttachFiles, P.ReadMessageHistory, P.ManageChannels] };

  // Kapatılan bölümler (settings.setupSkip) varsayılan kurulumda atlanır; açıkça istenirse kurulur ve listeden çıkar.
  const skip = new Set(g.settings.setupSkip ?? []);
  const modules = requested.length ? requested : MODULES.filter((m) => !skip.has(m) && (m !== 'ticket' || staffRole));
  if (requested.length && g.settings.setupSkip) g.settings.setupSkip = g.settings.setupSkip.filter((m) => !requested.includes(m));
  const exists = (id) => Boolean(id && guild.channels.cache.has(id));
  const result = [];

  const category = (name, overwrites) => guild.channels.create({ name, type: ChannelType.GuildCategory, permissionOverwrites: overwrites });
  const text = (name, parent, overwrites, topic) => guild.channels.create({ name, type: ChannelType.GuildText, parent: parent.id, permissionOverwrites: overwrites, topic });
  const voice = (name, parent, overwrites) => guild.channels.create({ name, type: ChannelType.GuildVoice, parent: parent.id, permissionOverwrites: overwrites });
  const readOnly = [{ id: everyone, deny: [P.SendMessages, P.AddReactions, P.CreatePublicThreads] }, botAllow];

  for (const module of modules) {
    try {
      if (module === 'gunlukler') {
        if (exists(s.logChannel)) {
          result.push(['Günlükler', `Zaten kurulu: <#${s.logChannel}>`]);
          continue;
        }
        const priv = [{ id: everyone, deny: [P.ViewChannel] }, botAllow];
        const cat = await category('Bot Günlükleri', priv);
        const [log, voiceLog, guardLog] = await Promise.all([
          text('sunucu-gunlugu', cat, priv, 'Ban, giriş/çıkış, silinen mesajlar ve moderasyon kayıtları'),
          text('ses-gunlugu', cat, priv, 'Ses kanalı giriş/çıkış kayıtları'),
          text('guard-gunlugu', cat, priv, 'Guard bildirimleri'),
        ]);
        Object.assign(s, { logChannel: log.id, voiceLogChannel: voiceLog.id, guardLogChannel: guardLog.id });
        result.push(['Günlükler', `Oluşturuldu: ${log}, ${voiceLog}, ${guardLog}\n${ui.subtext('Yalnızca yöneticiler görebilir.')}`]);
      }

      if (module === 'ses_odalari') {
        if (Object.keys(g.j2cCreators).some(exists)) {
          result.push(['Özel odalar', 'Zaten kurulu']);
          continue;
        }
        const cat = await category('Özel Odalar', []);
        const creator = await voice('➕ Oda Oluştur', cat, [{ id: everyone, deny: [P.Speak] }]);
        g.j2cCreators[creator.id] = { categoryId: cat.id, limit: 0 };
        result.push(['Özel odalar', `Oluşturuldu: ${creator}\n${ui.subtext('Bu kanala giren herkese kendi odası açılır.')}`]);
      }

      if (module === 'maclar') {
        if (exists(s.matchCategory)) {
          result.push(['5v5', `Zaten kurulu: <#${s.matchCategory}>`]);
          continue;
        }
        const cat = await category('5v5', []);
        const lobby = await text('5v5-lobi', cat, readOnly, 'LoL: /register. Valorant ve General: butonlar.');
        const waiting = await voice('5v5 Bekleme', cat, []);
        s.matchCategory = cat.id;
        s.matchChannel = lobby.id;
        s.matchLobbyVoice = waiting.id;
        await lobby.send(await match.panelPayload(guild));
        result.push(['5v5', `Oluşturuldu: ${lobby}, ${waiting}\n${ui.subtext('LoL sırası ve maç kartları lobi kanalına düşer, takım ses kanalları bu kategoride açılır.')}`]);
      }

      if (module === 'seviye') {
        if (exists(s.levelChannel)) {
          result.push(['Seviye', `Zaten kurulu: <#${s.levelChannel}>`]);
          continue;
        }
        const channel = await guild.channels.create({ name: 'level', type: ChannelType.GuildText, permissionOverwrites: readOnly, topic: 'Seviye atlayanlar burada duyurulur' });
        s.levelChannel = channel.id;
        result.push(['Seviye', `Oluşturuldu: ${channel}\n${ui.subtext('Level up bildirimleri artık bu kanala gider.')}`]);
      }

      if (module === 'ticket') {
        if (!staffRole) {
          result.push(['Ticket', 'Atlandı: `yetkili_rol` seçeneğini belirtin.']);
          continue;
        }
        if (exists(s.ticketCategory)) {
          result.push(['Ticket', `Zaten kurulu: <#${s.ticketCategory}>`]);
          continue;
        }
        const cat = await category('Destek', []);
        const panel = await text('destek', cat, readOnly, 'Talep için butona bas.');
        const logs = await text('ticket-kayitlari', cat, [{ id: everyone, deny: [P.ViewChannel] }, { id: staffRole.id, allow: [P.ViewChannel, P.ReadMessageHistory] }, botAllow]);
        Object.assign(s, { ticketCategory: cat.id, ticketRole: staffRole.id, ticketLog: logs.id });
        await panel.send(await tickets.panelPayload(guild));
        result.push(['Ticket', `Oluşturuldu: ${panel}, ${logs}\n${ui.subtext(`Yetkili rol: ${staffRole}`)}`]);
      }

      if (module === 'karsilama') {
        if (exists(s.welcomeChannel)) {
          result.push(['Karşılama', `Zaten kurulu: <#${s.welcomeChannel}>`]);
          continue;
        }
        const channel = await guild.channels.create({ name: 'hos-geldiniz', type: ChannelType.GuildText, permissionOverwrites: readOnly });
        s.welcomeChannel = channel.id;
        result.push(['Karşılama', `Oluşturuldu: ${channel}\n${ui.subtext('Yeni üyeler burada kartla karşılanır. Metin: /ayarlar hosgeldin.')}`]);
      }
    } catch (err) {
      console.error(`[kurulum] ${module} hatası:`, err.message);
      result.push([module, `Hata: ${err.message}\n${ui.subtext('Botun Kanalları Yönet yetkisi olduğundan emin olun.')}`]);
    }
  }
  store.save();
  return result;
}

module.exports = {
  run,
  MODULES,
  category: 'Kurulum',
  data: new SlashCommandBuilder()
    .setName('kurulum')
    .setDescription('Tek komutla sunucu kurulumu: günlükler, özel odalar, 5v5, level, ticket, karşılama')
    .setDefaultMemberPermissions(P.Administrator)
    .addBooleanOption((o) => o.setName('gunlukler').setDescription('Günlük (log) kategorisi ve kanalları'))
    .addBooleanOption((o) => o.setName('ses_odalari').setDescription('Özel oda (J2C) sistemi'))
    .addBooleanOption((o) => o.setName('maclar').setDescription('5v5 kategorisi, lobi, bekleme odası ve maç paneli'))
    .addBooleanOption((o) => o.setName('seviye').setDescription('Level up bildirimleri için level kanalı'))
    .addBooleanOption((o) => o.setName('ticket').setDescription('Destek talebi sistemi (yetkili_rol gerekir)'))
    .addBooleanOption((o) => o.setName('karsilama').setDescription('Hoş geldin kanalı'))
    .addRoleOption((o) => o.setName('yetkili_rol').setDescription('Ticketlara bakacak yetkili rolü')),

  async execute(interaction) {
    if (!interaction.guild.members.me.permissions.has(P.ManageChannels)) return say(interaction, fail('Botun **Kanalları Yönet** yetkisi olmalı.'));
    await interaction.deferReply({ flags: 64 });
    const result = await run(interaction.guild, {
      modules: MODULES.filter((m) => interaction.options.getBoolean(m)),
      staffRole: interaction.options.getRole('yetkili_rol'),
    });
    return interaction.editReply({
      embeds: [
        ui.panel({
          category: 'Kurulum',
          title: 'Kurulum tamamlandı',
          color: colors.success,
          fields: result.map(([name, value]) => ({ name, value })),
          description: ui.subtext('Korumayı /guard sistem ile aç. Ayarlar: /ayarlar goster.'),
        }),
      ],
    });
  },
};
