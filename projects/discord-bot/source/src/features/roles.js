/** Buton rol paneli (r:t:<rolId>) ve doğrulama butonu (r:v:<rolId>). */
const { EPHEMERAL, fail, ok, say } = require('../utils/helpers');
const { DANGEROUS } = require('./guard');

/** Panelde verilebilecek bir rol mü? Sorun varsa metin döner. */
function roleProblem(guild, role) {
  if (!role) return 'Rol bulunamadı (silinmiş olabilir).';
  if (role.managed || role.id === guild.id) return 'Bu rol bir bot/entegrasyon rolü ya da @everyone.';
  if (role.permissions.any(DANGEROUS)) return 'Yönetim yetkisi içeren roller panelden verilemez.';
  if (guild.members.me.roles.highest.position <= role.position) return 'Bu rol botun rolünden yüksek ya da eşit.';
  return null;
}

async function toggle(interaction, roleId) {
  const role = interaction.guild.roles.cache.get(roleId);
  const problem = roleProblem(interaction.guild, role);
  if (problem) return say(interaction, fail(problem));
  const has = interaction.member.roles.cache.has(roleId);
  await (has ? interaction.member.roles.remove(role, 'Rol paneli') : interaction.member.roles.add(role, 'Rol paneli'));
  return interaction.reply({ embeds: [ok(has ? `${role} rolü alındı.` : `${role} rolü verildi.`)], flags: EPHEMERAL });
}

async function verify(interaction, roleId) {
  const role = interaction.guild.roles.cache.get(roleId);
  const problem = roleProblem(interaction.guild, role);
  if (problem) return say(interaction, fail(problem));
  if (interaction.member.roles.cache.has(roleId)) return say(interaction, fail('Zaten doğrulanmışsınız.'));
  await interaction.member.roles.add(role, 'Doğrulama');
  return interaction.reply({ embeds: [ok('Doğrulama tamamlandı.')], flags: EPHEMERAL });
}

module.exports = {
  prefix: 'r',
  roleProblem,
  async button(interaction, [action, roleId]) {
    if (action === 't') return toggle(interaction, roleId);
    if (action === 'v') return verify(interaction, roleId);
  },
};
