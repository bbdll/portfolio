const { SlashCommandBuilder, AttachmentBuilder, PermissionFlagsBits: P } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { say, fail } = require('../utils/helpers');
const RIOT_ID = /^[^#\r\n]{3,16}#[A-Za-z0-9]{2,5}$/;
function makePlan(g, m, hostId) {
  if (!RIOT_ID.test(g.lolProfiles?.[hostId]?.riotId ?? '')) throw Error('Önce /lolprofil ile kendi Riot ID’ni kaydet.');
  const players = ['A', 'B'].flatMap(team => m.teams[team].map(id => ({
    discordId: id, riotId: g.lolProfiles?.[id]?.riotId ?? '', team, role: m.assign?.[id] ?? '',
  })));
  if (players.length !== 10 || new Set(players.map(p => p.discordId)).size !== 10) throw Error('Lobi için iki takımda toplam 10 farklı oyuncu olmalı.');
  if (players.some(p => !RIOT_ID.test(p.riotId))) throw Error('Bazı oyuncuların Riot ID’si eksik. Herkes /lolprofil ile Ad#TAG bilgisini kaydetsin.');
  if (new Set(players.map(p => p.riotId.normalize('NFKC').toLowerCase())).size !== 10) throw Error('İki oyuncu aynı Riot ID ile kayıtlı. /lolprofil ile düzeltin.');
  return { format: 'priv-lol-lobby', version: 1, match: m.number, hostRiotId: g.lolProfiles[hostId].riotId, expiresAt: Date.now() + 2 * 60 * 60_000, players };
}
module.exports = [
  {
    category: '5v5',
    data: new SlashCommandBuilder().setName('lolprofil').setDescription('Sıraya girmeden LoL hesabını kaydet veya düzelt')
      .addStringOption(o => o.setName('riot_id').setDescription('LoL’de görünen Ad#TAG').setRequired(true).setMaxLength(24)),
    async execute(i) {
      const riotId = i.options.getString('riot_id', true).trim();
      if (!RIOT_ID.test(riotId)) return say(i, fail('Riot ID Ad#TAG biçiminde olmalı.'));
      const g = store.guild(i.guildId);
      if (Object.entries(g.lolProfiles).some(([id, p]) => id !== i.user.id && p.riotId?.normalize('NFKC').toLowerCase() === riotId.normalize('NFKC').toLowerCase())) return say(i, fail('Bu Riot ID başka bir oyuncuda kayıtlı. Yanlış kaydı sunucu sahibiyle düzeltin.'));
      (g.lolProfiles[i.user.id] ??= {}).riotId = riotId;
      store.save();
      return say(i, ui.ok('Riot ID kaydedildi. Davetler bu hesaba gider.'));
    },
  },
  {
    category: '5v5',
    data: new SlashCommandBuilder().setName('lollobi').setDescription('Kurulan 5v5 takımlarını bilgisayarındaki LoL lobi yardımcısına aktar')
      .addIntegerOption(o => o.setName('mac').setDescription('Birden fazla maç varsa maç numarası').setMinValue(1)),
    async execute(i) {
      const g = store.guild(i.guildId);
      const admin = i.user.id === i.guild.ownerId || i.memberPermissions?.has(P.ManageGuild);
      const number = i.options.getInteger('mac');
      const matches = Object.values(g.matches).filter(m => m.game === 'lol' && m.status === 'playing' && (!number || m.number === number) && (admin || m.hostId === i.user.id));
      if (matches.length !== 1) return say(i, fail(matches.length ? 'Birden fazla maç var. /lollobi mac: ile maç numarasını seç.' : 'Takımları kurulmuş bir LoL maçı bulunamadı. Bu komutu maç sahibi veya sunucu yöneticisi kullanabilir.'));
      let plan;
      try { plan = makePlan(g, matches[0], i.user.id); } catch (err) { return say(i, fail(err.message)); }
      await i.reply({ flags: 64, embeds: [ui.panel({ title: `LoL lobisi · Maç #${plan.match}`, description: 'Dosyayı indirip **LoL Lobi** panelinde aç. Panel lobiyi kurar ve Riot ID ile davet dener.\n\nDaveti LoL’den kabul et. **A: mavi**, **B: kırmızı**.\n\nDosya 2 saat geçerli. Takımlar değişirse yeni dosya al.' })], files: [new AttachmentBuilder(Buffer.from(JSON.stringify(plan, null, 2)), { name: `lol-lobi-${plan.match}.json` })], allowedMentions: { parse: [] } });
    },
  },
];
module.exports.makePlan = makePlan;
