const { SlashCommandBuilder } = require('discord.js');
const invites = require('../features/invites');
const ui = require('../utils/ui');
const { say } = require('../utils/helpers');
const userOption = (o) => o.setName('kullanici').setDescription('Davetleri gösterilecek kişi (boşsa sen)');
const note = 'Takip başladıktan sonraki benzersiz üyeler sayılır. Tekrar giriş sayıyı artırmaz. Belirsiz davetler kimseye yazılmaz.';
const target = (i) => i.options.getUser('kullanici') ?? i.user;
module.exports = [
  {
    category: 'Araçlar',
    data: new SlashCommandBuilder().setName('davetler').setDescription('Bir kişinin davet sayısını gösterir').addUserOption(userOption),
    async execute(i) {
      const user = target(i);
      const entries = invites.list(i.guildId, user.id);
      const active = entries.filter((r) => r.active).length;
      return say(i, ui.panel({ title: 'Davet sayacı', description: `<@${user.id}>`, fields: [
        { name: 'Toplam', value: String(entries.length), inline: true },
        { name: 'Sunucuda', value: String(active), inline: true },
        { name: 'Ayrılan', value: String(entries.length - active), inline: true },
      ], footerText: note }));
    },
  },
  {
    category: 'Araçlar',
    data: new SlashCommandBuilder().setName('davet-edilenler').setDescription('Bir kişinin davet ettiği üyeleri gösterir').addUserOption(userOption)
      .addIntegerOption((o) => o.setName('sayfa').setDescription('Sayfa numarası').setMinValue(1)),
    async execute(i) {
      const user = target(i);
      const entries = invites.list(i.guildId, user.id).sort((a, b) => b.joinedAt - a.joinedAt);
      const pages = Math.max(1, Math.ceil(entries.length / 15));
      const page = Math.min(i.options.getInteger('sayfa') ?? 1, pages);
      const rows = entries.slice((page - 1) * 15, page * 15).map((r) => `<@${r.id}> · ${r.active ? 'Sunucuda' : 'Ayrıldı'} · <t:${Math.floor(r.joinedAt / 1000)}:d>`);
      return say(i, ui.panel({ title: 'Davet edilen üyeler', description: `<@${user.id}> tarafından davet edilenler:\n\n${rows.join('\n') || 'Henüz kaydedilmiş bir davet yok.'}`, footerText: `Sayfa ${page}/${pages} · ${entries.length} kişi · Diğer sayfalar: /davet-edilenler sayfa` }));
    },
  },
  {
    category: 'Araçlar',
    data: new SlashCommandBuilder().setName('davet-siralamasi').setDescription('Sunucuda kalan davetli sayısına göre ilk 10 kişiyi gösterir'),
    async execute(i) {
      const counts = new Map();
      for (const record of Object.values(invites.state(i.guildId).members)) {
        if (record.inviterId && record.active) counts.set(record.inviterId, (counts.get(record.inviterId) ?? 0) + 1);
      }
      const rows = [...counts].sort((a, b) => b[1] - a[1]).slice(0, 10).map(([id, count], index) => `**${index + 1}.** <@${id}> · **${count}** kişi`);
      return say(i, ui.panel({ title: 'Davet sıralaması', description: rows.join('\n') || 'Henüz kaydedilmiş bir davet yok.', footerText: note }));
    },
  },
];
