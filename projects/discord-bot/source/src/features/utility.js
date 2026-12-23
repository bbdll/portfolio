/** Embed oluşturucu modalı (u:embed:<kanalId>) ve öneri kararı için yardımcılar. */
const { PermissionFlagsBits: P } = require('discord.js');
const ui = require('../utils/ui');
const { fail, ok, say } = require('../utils/helpers');

const HEX = /^#?([0-9a-f]{6})$/i;

async function onEmbedModal(interaction, [channelId]) {
  if (!interaction.memberPermissions.has(P.ManageMessages)) return say(interaction, fail('Bu işlem için **Mesajları Yönet** yetkisi gerekiyor.'));
  const channel = interaction.guild.channels.cache.get(channelId);
  if (!channel?.isTextBased()) return say(interaction, fail('Hedef kanal bulunamadı.'));
  if (!channel.permissionsFor(interaction.guild.members.me).has([P.SendMessages, P.EmbedLinks])) return say(interaction, fail(`${channel} kanalına mesaj gönderemiyorum.`));

  const field = (id) => interaction.fields.getTextInputValue(id).trim();
  const colorText = field('color');
  const image = field('image');
  if (colorText && !HEX.test(colorText)) return say(interaction, fail('Renk geçersiz. Örnek: `#5865F2`'));
  if (image && !/^https:\/\/\S+$/i.test(image)) return say(interaction, fail('Görsel bağlantısı `https://` ile başlamalı.'));

  await channel.send({
    embeds: [
      ui.panel({
        title: field('title') || undefined,
        description: field('description') || undefined,
        color: colorText ? parseInt(colorText.replace('#', ''), 16) : undefined,
        image: image || undefined,
      }),
    ],
  });
  return say(interaction, ok(`Mesaj ${channel} kanalına gönderildi.`));
}

module.exports = {
  prefix: 'u',
  async modal(interaction, [action, ...args]) {
    if (action === 'embed') return onEmbedModal(interaction, args);
  },
};
