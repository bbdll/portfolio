const { SlashCommandBuilder, PermissionFlagsBits: P } = require('discord.js');
const store = require('../utils/store');
const { say, fail, ok, shuffle } = require('../utils/helpers');

const readable = [P.ViewChannel, P.ReadMessageHistory];
const media = (a) => /^(image|video)\//.test(a.contentType ?? '');

module.exports = [
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder().setName('arsiv').setDescription('Fotoğraf veya klip kaydeder; dosya seçmezsen bu kanalın arşivinden getirir')
      .addAttachmentOption((o) => o.setName('dosya').setDescription('Arşive eklenecek fotoğraf, GIF veya video'))
      .addStringOption((o) => o.setName('aciklama').setDescription('Bu anın hikâyesi').setMaxLength(300)),
    async execute(i) {
      const file = i.options.getAttachment('dosya');
      const description = i.options.getString('aciklama');
      if (!i.channel?.permissionsFor(i.guild.members.me)?.has([...readable, P.SendMessages, P.AttachFiles])) {
        return say(i, fail('Bu kanalda mesaj geçmişini okuma, mesaj gönderme ve dosya ekleme yetkilerine ihtiyacım var.'));
      }
      if (!i.channel.permissionsFor(i.member)?.has(readable)) return say(i, fail('Bu kanalın geçmişini görme yetkiniz yok.'));
      if (file && !media(file)) return say(i, fail('Bir fotoğraf, GIF veya video seçin.'));
      if (file && file.size > Math.min(i.attachmentSizeLimit ?? 10 * 1024 * 1024, 20 * 1024 * 1024)) {
        return say(i, fail('Bu dosya çok büyük. En fazla 20 MB ve bu kanalın yükleme sınırı kadar dosya ekleyebilirsiniz.'));
      }
      if (!file && description) return say(i, fail('Açıklama eklemek için bir dosya da seçin.'));
      const g = store.guild(i.guildId);
      const entries = (g.archive ??= []);
      await i.deferReply();
      if (file) {
        // Dosyayı kalıcı bir kanal mesajına yükle; geçici etkileşim URL'sini saklama.
        const message = await i.editReply({
          content: `Arşive eklendi · <@${i.user.id}>${description ? `\n${description}` : ''}`,
          files: [{ attachment: file.url, name: file.name }], allowedMentions: { parse: [] },
        });
        entries.push({ id: message.id, channelId: i.channelId, userId: i.user.id, description: description ?? '', at: Date.now() });
        store.save();
        return;
      }
      const candidates = shuffle(entries.filter((e) => e.channelId === i.channelId));
      for (const entry of candidates) {
        let message;
        try { message = await i.channel.messages.fetch({ message: entry.id, force: true }); }
        catch (err) {
          if (err.code !== 10008) throw err;
          g.archive = g.archive.filter((e) => e.id !== entry.id);
          store.save();
          continue;
        }
        const attachment = message.attachments.find(media);
        if (!attachment) continue;
        return i.editReply({
          content: `${entry.description || 'Arşivden bir an'}\nEkleyen: <@${entry.userId}> · <t:${Math.floor(entry.at / 1000)}:d>\n${message.url}\n${attachment.url}`,
          allowedMentions: { parse: [] },
        });
      }
      return i.editReply({ embeds: [fail('Bu kanalın arşivi boş. İlk an için /arsiv ile dosya seç.')] });
    },
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder().setName('arsiv-sil').setDescription('Eklediğin arşiv kaydını siler; moderatörler tüm kayıtları silebilir')
      .addStringOption((o) => o.setName('mesaj').setDescription('Arşive eklendi mesajının bağlantısı veya mesaj ID’si').setRequired(true)),
    async execute(i) {
      const input = i.options.getString('mesaj', true).trim();
      const match = input.match(/^https:\/\/(?:www\.)?discord\.com\/channels\/(\d+)\/(\d+)\/(\d+)$/);
      const id = /^\d+$/.test(input) ? input : match?.[1] === i.guildId && match?.[2] === i.channelId ? match[3] : null;
      const g = store.guild(i.guildId);
      const entry = g.archive?.find((e) => e.id === id && e.channelId === i.channelId);
      if (!entry) return say(i, fail('Bu kanalda böyle bir arşiv kaydı yok.'));
      if (entry.userId !== i.user.id && !i.memberPermissions?.has(P.ManageMessages)) {
        return say(i, fail('Yalnızca kendi kayıtlarını silebilirsin. Diğer kayıtlar için Mesajları Yönet yetkisi gerekiyor.'));
      }
      await i.deferReply({ flags: 64 });
      try { await i.channel.messages.delete(entry.id); }
      catch (err) { if (err.code !== 10008) throw err; }
      g.archive = g.archive.filter((e) => e.id !== entry.id);
      store.save();
      return i.editReply({ embeds: [ok('Arşiv kaydı silindi.')] });
    },
  },
];
