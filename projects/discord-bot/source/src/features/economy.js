const { economy: cfg } = require('../config');
const ui = require('../utils/ui');

const money = (n, g) => `${ui.num(n)} ${g?.settings?.sush?.active ? 'Wishlet' : cfg.currency}`;

function account(g, userId) {
  return (g.economy[userId] ??= { balance: cfg.startBalance, lastDaily: 0, lastWork: 0, streak: 0 });
}

/** Bahis miktarını doğrular; sorun varsa metin döner. */
function checkBet(acc, bet, g) {
  if (bet > acc.balance) return `Yetersiz bakiye. Cepte ${money(acc.balance, g)} var, o kadar.`;
  return null;
}

module.exports = { money, account, checkBet };
