const path = require('node:path');
const { AttachmentBuilder, SlashCommandBuilder } = require('discord.js');
const { GlobalFonts } = require('@napi-rs/canvas');
const ui = require('../utils/ui');
const { brand } = require('../config');

GlobalFonts.registerFromPath(path.join(__dirname, '..', '..', 'assets', 'fonts', 'Inter-ExtraBold.ttf'), 'Inter ExtraBold');

let cached;

function scene() {
  if (cached) return cached;
  const canvasLib = require('@napi-rs/canvas');
  const term = require('../utils/term')({ canvasLib, ACCENT: brand.color, BG: brand.background });
  const S = term.screen(72, 34, { seed: 11 });
  S.sphere(24, 2, 24, 14);
  S.sphere(4, 7, 14, 9, { hueShift: 1.7 });
  S.sphere(54, 8, 14, 9, { hueShift: 2.4 });
  S.big(6, 22, 60, 8, 'GECE', { align: 'center', minPx: 36, maxPx: 100 });
  cached = S.gif();
  return cached;
}

module.exports = {
  category: 'Eğlence',
  data: new SlashCommandBuilder().setName('gece').setDescription('Üç ışıklı animasyonlu ASCII sahne'),
  async execute(interaction) {
    return interaction.reply({
      embeds: [ui.panel({ title: 'GECE', description: 'Üç ışık dönüyor.', image: 'attachment://gece.gif' })],
      files: [new AttachmentBuilder(scene(), { name: 'gece.gif', description: 'GECE' })],
    });
  },
};
