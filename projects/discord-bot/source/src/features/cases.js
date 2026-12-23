/** Moderasyon işlemlerinin kalıcı, numaralı kaydı (case). */
const store = require('../utils/store');

const MAX_CASES = 2000;

const TYPES = {
  ban: 'Yasaklama',
  tempban: 'Süreli yasaklama',
  unban: 'Yasak kaldırma',
  kick: 'Atma',
  timeout: 'Susturma',
  untimeout: 'Susturma kaldırma',
  warn: 'Uyarı',
};

/** Yeni case oluşturur ve numarasını döndürür. */
function record(guildId, { type, userId, modId, reason, extra }) {
  const g = store.guild(guildId);
  const id = ++g.caseCounter;
  g.cases.push({ id, type, userId, modId, reason, extra, at: Date.now() });
  if (g.cases.length > MAX_CASES) g.cases.splice(0, g.cases.length - MAX_CASES);
  store.save();
  return id;
}

const forUser = (guildId, userId) => store.guild(guildId).cases.filter((c) => c.userId === userId);

module.exports = { TYPES, record, forUser };
