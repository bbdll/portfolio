const { Events } = require('discord.js');
const ui = require('../utils/ui');
const { EPHEMERAL } = require('../utils/helpers');
const access = require('../features/access-policy');

async function reportError(interaction, err, label) {
  console.error(`[etkileşim] ${label} hatası:`, err);
  const payload = { embeds: [ui.fail('Bir şeyler patladı, sorun bizde. Tekrar dene, düzelmezse yetkililere yaz.')], flags: EPHEMERAL };
  try {
    if (interaction.deferred || interaction.replied) await interaction.followUp(payload);
    else await interaction.reply(payload);
  } catch {}
}

module.exports = {
  name: Events.InteractionCreate,
  async execute(client, interaction) {
    const inGuild = interaction.inGuild();

    if (inGuild && access.requiresFounder(interaction) && !access.founderAllowed(interaction)) {
      if (interaction.isAutocomplete()) return interaction.respond([]);
      return interaction.reply({ embeds: [ui.fail('Bu işlem yalnızca kurucu rolüne açık.')], flags: EPHEMERAL });
    }

    if (interaction.isChatInputCommand()) {
      const command = client.commands.get(interaction.commandName);
      if (!command || (!inGuild && !command.dm)) return;
      try {
        await command.execute(interaction);
      } catch (err) {
        await reportError(interaction, err, `/${interaction.commandName}`);
      }
      return;
    }

    if (!inGuild && !interaction.isMessageComponent() && !interaction.isModalSubmit()) return;

    if (interaction.isAutocomplete()) {
      try {
        await client.commands.get(interaction.commandName)?.autocomplete?.(interaction);
      } catch (err) {
        console.error('[etkileşim] autocomplete hatası:', err);
      }
      return;
    }

    if (interaction.isMessageComponent() || interaction.isModalSubmit()) {
      const [prefix, ...args] = interaction.customId.split(':');
      const feature = client.features.get(prefix);
      if (!feature || (!inGuild && !feature.dm)) return;
      const handler = interaction.isButton()
        ? feature.button
        : interaction.isModalSubmit()
          ? feature.modal
          : interaction.isAnySelectMenu()
            ? feature.select
            : null;
      if (!handler) return;
      try {
        await handler(interaction, args);
      } catch (err) {
        await reportError(interaction, err, interaction.customId);
      }
    }
  },
};
