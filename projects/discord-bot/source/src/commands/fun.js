const { SlashCommandBuilder } = require('discord.js');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { fail, randInt, say, shuffle } = require('../utils/helpers');

const ANSWERS = [
  ['Kesin aga.', 'Bariz evet.', 'Yüzde yüz.', 'Olur olur.', 'Evet ama kimseye deme.', 'Evet, ss al sonra lazım olur.'],
  ['Bilmiyom ya.', 'Tekrar sor, AFK\'ydım.', 'Şimdi söylersem büyü bozulur.', 'Bunu annene sor.'],
  ['Yok artık.', 'Hayır kanka.', 'Hiç sanmam.', 'Rüyanda görürsün.', 'Hayır, bir daha da sorma.'],
];

/** Ship yüzdesine göre tek satırlık yorum (aynı çift her zaman aynı yorumu alır). */
const SHIP_LINES = [
  [20, 'Kimya sıfır, birbirlerini mutelasınlar.'],
  [45, 'Friendzone, net.'],
  [70, 'Önce bir duo atsınlar, sonra bakarız.'],
  [90, 'Bunlar gizliden DM\'leşiyor.'],
  [100, 'Evlenin artık, nikah şahidi bot.'],
];

const RPS_LINES = {
  Berabere: 'Aynı şeyi seçtik, beyinler senkron.',
  Kazandın: 'GG, bot rövanş istiyor.',
  Kaybettin: 'Ez. Bot hiç zorlanmadı.',
};

const RPS = { tas: 'Taş', kagit: 'Kağıt', makas: 'Makas' };
const BEATS = { tas: 'makas', kagit: 'tas', makas: 'kagit' };

const card = (category, title, description, color = colors.accent) => ui.panel({ category, title, description, color });

module.exports = [
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder()
      .setName('zar')
      .setDescription('Zar atar')
      .addIntegerOption((o) => o.setName('yuz').setDescription('Zarın yüz sayısı (varsayılan 6)').setMinValue(2).setMaxValue(1000))
      .addIntegerOption((o) => o.setName('adet').setDescription('Kaç zar? (varsayılan 1)').setMinValue(1).setMaxValue(10)),
    async execute(interaction) {
      const sides = interaction.options.getInteger('yuz') ?? 6;
      const count = interaction.options.getInteger('adet') ?? 1;
      const rolls = Array.from({ length: count }, () => randInt(1, sides));
      const total = rolls.reduce((a, b) => a + b, 0);
      return interaction.reply({
        embeds: [card('Zar', `${count}d${sides}`, count > 1 ? `**${total}**\n${ui.subtext(rolls.join(' + '))}` : `**${total}**`)],
      });
    },
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder().setName('yazi-tura').setDescription('Yazı tura atar'),
    async execute(interaction) {
      // Yüzde bir ihtimalle para dik düşer.
      const r = Math.random();
      if (r < 0.01) return interaction.reply({ embeds: [card('Yazı Tura', 'Dik geldi', 'Para dik durdu. Kimse görmedi, bir daha at.', colors.warn)] });
      return interaction.reply({ embeds: [card('Yazı Tura', r < 0.505 ? 'Yazı' : 'Tura')] });
    },
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder()
      .setName('sihirli-top')
      .setDescription('Sihirli topa bir soru sor')
      .addStringOption((o) => o.setName('soru').setDescription('Sorun').setRequired(true).setMaxLength(200)),
    async execute(interaction) {
      const group = ANSWERS[randInt(0, ANSWERS.length - 1)];
      return interaction.reply({
        embeds: [card('Sihirli Top', group[randInt(0, group.length - 1)], `> ${interaction.options.getString('soru', true)}`)],
      });
    },
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder()
      .setName('sec')
      .setDescription('Verdiğin seçenekler arasından birini seçer')
      .addStringOption((o) => o.setName('secenekler').setDescription('Virgülle ayırın: pizza, burger, lahmacun').setRequired(true).setMaxLength(500)),
    async execute(interaction) {
      const options = interaction.options.getString('secenekler', true).split(',').map((s) => s.trim()).filter(Boolean);
      if (options.length < 2) return say(interaction, fail('Tek seçenekle seçim olmaz kanka. Virgülle ayırıp en az iki şey yaz.'));
      return interaction.reply({ embeds: [card('Seçim', shuffle(options)[0], ui.subtext(`${options.length} seçenek arasından. Bot karar verdi, itiraz yok.`))] });
    },
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder()
      .setName('tkm')
      .setDescription('Bota karşı taş kağıt makas oynayın')
      .addStringOption((o) =>
        o.setName('secim').setDescription('Seçiminiz').setRequired(true).addChoices(...Object.entries(RPS).map(([value, name]) => ({ name, value }))),
      ),
    async execute(interaction) {
      const mine = interaction.options.getString('secim', true);
      const bot = shuffle(Object.keys(RPS))[0];
      const result = mine === bot ? 'Berabere' : BEATS[mine] === bot ? 'Kazandın' : 'Kaybettin';
      const color = result === 'Kazandın' ? colors.success : result === 'Kaybettin' ? colors.error : colors.warn;
      return interaction.reply({ embeds: [card('Taş Kağıt Makas', result, `Sen: **${RPS[mine]}**\nBot: **${RPS[bot]}**\n${ui.subtext(RPS_LINES[result])}`, color)] });
    },
  },
  {
    category: 'Eğlence',
    data: new SlashCommandBuilder()
      .setName('ship')
      .setDescription('İki kullanıcının uyumunu ölçer')
      .addUserOption((o) => o.setName('kisi1').setDescription('Birinci kişi').setRequired(true))
      .addUserOption((o) => o.setName('kisi2').setDescription('İkinci kişi (varsayılan: siz)')),
    async execute(interaction) {
      const a = interaction.options.getUser('kisi1', true);
      const b = interaction.options.getUser('kisi2') ?? interaction.user;
      // Aynı çift her zaman aynı sonucu alsın.
      const [x, y] = [a.id, b.id].sort();
      let hash = 0;
      for (const ch of `${x}:${y}`) hash = (hash * 31 + ch.charCodeAt(0)) % 101;
      return interaction.reply({
        embeds: [card('Ship', `${a.displayName}  ×  ${b.displayName}`, `**%${hash}**\n${ui.bar(hash / 100, 14)}\n${ui.subtext(a.id === b.id ? 'Kendini shipledin. Saygı duyduk.' : SHIP_LINES.find(([max]) => hash <= max)[1])}`)],
      });
    },
  },
];
