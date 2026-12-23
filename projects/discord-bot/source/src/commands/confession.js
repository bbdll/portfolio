const { ChannelType, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { say, fail, ok } = require('../utils/helpers');
const pending = new Set();
const COOLDOWN = 60_000;
const botPermissions = [P.ViewChannel, P.SendMessages, P.EmbedLinks];

module.exports = [
  {
    category: 'Araçlar',
    data: new SlashCommandBuilder().setName('itiraf').setDescription('İtiraf kanalına adın görünmeden bir mesaj gönderir')
      .addStringOption((o) => o.setName('mesaj').setDescription('Kanala anonim olarak yayınlanacak metin').setRequired(true).setMinLength(1).setMaxLength(2000)),
    async execute(i) {
      const text = i.options.getString('mesaj', true).trim();
      if (!text) return say(i, fail('İtiraf metni boş olamaz.'));
      const g = store.guild(i.guildId);
      const channelId = g.settings.confessionChannel;
      if (!channelId) return say(i, fail('İtiraf kanalı henüz ayarlanmamış. Yetkili /itiraf-kanal komutuyla ayarlayabilir.'));
      const key = `${i.guildId}:${i.user.id}`;
      const cooldowns = (g.confessionCooldowns ??= {});
      if (pending.has(key) || Date.now() - (cooldowns[i.user.id] ?? 0) < COOLDOWN) {
        return say(i, fail('Yeni itiraf için 1 dakika bekle.'));
      }
      pending.add(key);
      try {
        await i.deferReply({ flags: 64 });
        const channel = await i.guild.channels.fetch(channelId);
        if (channel?.type !== ChannelType.GuildText || !channel.permissionsFor(i.guild.members.me)?.has(botPermissions)) {
          return i.editReply({ embeds: [fail('İtiraf kanalına mesaj gönderemiyorum. Kanalı ve bot yetkilerini kontrol et.')] });
        }
        if (!channel.permissionsFor(i.member)?.has(P.ViewChannel)) {
          return i.editReply({ embeds: [fail('İtiraf kanalını görme yetkiniz yok.')] });
        }
        await channel.send({ embeds: [ui.panel({ title: 'İtiraf', description: text })], allowedMentions: { parse: [] } });
        cooldowns[i.user.id] = Date.now();
        for (const [id, at] of Object.entries(cooldowns)) if (Date.now() - at >= COOLDOWN) delete cooldowns[id];
        store.save();
        return i.editReply({ embeds: [ok(`İtiraf <#${channel.id}> kanalına adın görünmeden gitti.`)] });
      } catch {
        const payload = { embeds: [fail('İtiraf gönderilemedi. Kanal yetkilerini kontrol edip tekrar dene.')] };
        return i.deferred ? i.editReply(payload) : say(i, payload);
      } finally { pending.delete(key); }
    },
  },
  {
    category: 'Ayarlar',
    data: new SlashCommandBuilder().setName('itiraf-kanal').setDescription('Anonim itirafların yayınlanacağı kanalı ayarlar')
      .setDefaultMemberPermissions(P.ManageGuild)
      .addChannelOption((o) => o.setName('kanal').setDescription('İtiraf kanalı').addChannelTypes(ChannelType.GuildText).setRequired(true)),
    async execute(i) {
      if (!i.memberPermissions?.has(P.ManageGuild)) return say(i, fail('Sunucuyu Yönet yetkisi gerekiyor.'));
      const channel = i.options.getChannel('kanal', true);
      if (channel.guildId !== i.guildId || channel.type !== ChannelType.GuildText || !channel.permissionsFor(i.guild.members.me)?.has(botPermissions)) {
        return say(i, fail('Bu sunucuda, botun mesaj ve embed gönderebildiği bir metin kanalı seçin.'));
      }
      store.guild(i.guildId).settings.confessionChannel = channel.id;
      store.save();
      return say(i, ok(`İtiraf kanalı <#${channel.id}> olarak ayarlandı.`));
    },
  },
];
