const { SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const { say } = require('../utils/helpers');
const stars = require('../features/stars');
const commands = {
  koleksiyon: 'Aradığın ruhları seç, takas bul ve ödüllerini al',
  trade: 'Bir arkadaşına yıldız ruhu takası teklif et',
  roll: 'Sohbete bir ruh çağır. İlk yakalayan sahiplenir.',
  hug: 'Birine sarılmayı teklif et', gift: 'Albümünden bir yıldız ruhunu hediye et', stargaze: 'Birini yıldızları izlemeye çağır',
  dream: 'Birlikte rüya gör', pat: 'Birinin saçını okşamak için izin iste', makeawish: 'Renk oranlarına bak ve dilek tut',
  adopt: 'Altı saatte bir ücretsiz yıldız ruhu sahiplen', profile: 'Kendi albümüne veya bir arkadaşının albümüne bak',
};
module.exports = Object.entries(commands).map(([name, description]) => {
  const data = new SlashCommandBuilder().setName(name).setDescription(description);
  const user = option => option.setName('user').setDescription('Kimi seçiyorsun?').setRequired(name !== 'profile');
  if (name === 'dream') data.addSubcommand(s => s.setName('together').setDescription(description).addUserOption(user));
  else if (!['adopt', 'makeawish', 'roll', 'koleksiyon'].includes(name)) data.addUserOption(user);
  const spirit = (key, label) => data.addIntegerOption(o => o.setName(key).setDescription(label).setRequired(true)
    .addChoices(...stars.choices));
  if (name === 'gift') spirit('ruh', 'Hediye edeceğin ruh');
  if (name === 'trade') {
    spirit('ver', 'Senin vereceğin ruh');
    spirit('al', 'Karşılığında istediğin ruh');
  }
  return { category: 'Dilekler', data, async execute(i) {
    const g = store.guild(i.guildId);
    if (!g.settings.sush?.active) return say(i, 'Dilek dükkânı henüz açılmadı.');
    if (name === 'koleksiyon') return require('../features/collection').home(i, g);
    if (name === 'roll') return stars.summon(i);
    if (name === 'adopt') return stars.adopt(i);
    if (name === 'makeawish') return stars.offer(i);
    if (name === 'profile') return i.reply(stars.profile(g, i.options.getUser('user') ?? i.user));
    return stars.friend(i);
  }};
});
