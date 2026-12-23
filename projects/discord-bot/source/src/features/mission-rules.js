const { randomUUID } = require('node:crypto');
const TASKS = require('./mission-tasks');
const key = text => text.normalize('NFKC').toLocaleLowerCase('tr-TR').replace(/[^\p{L}\p{N}]/gu, '');
const version = p => p.version ?? 0;
function change(r, id, text) {
 const p = r.players[id];
 if (!p) return 'Bu oyuncu turda yok.';
 const used = new Set(Object.values(r.players).map(x => key(x.task)));
 let task = text?.trim();
 if (task && (task.length < 10 || task.length > 140)) return 'Görev 10–140 karakter olmalı.';
 if (task && used.has(key(task))) return 'Bu görev turda zaten var. Farklı bir görev seç.';
 if (!task) {
  const history = new Set((r.usedTasks ?? []).map(key));
  const choices = TASKS.filter(t => !used.has(key(t)) && !history.has(key(t)));
  if (!choices.length) return 'Bu tur için kullanılmamış görev kalmadı. Yeni tur başlat.';
  task = choices[Math.floor(Math.random() * choices.length)];
 }
 (r.usedTasks ??= Object.values(r.players).map(x => x.task)).push(task);
 p.task = task;p.status = 'active';p.version = version(p) + 1;delete p.claimId;
 return null;
}
function accuse(r, accuserId, targetId, guess) {
 const player = r.players[accuserId], target = r.players[targetId];
 if (!player || !target) return { error: 'Yalnızca kendi turundaki bir oyuncuyu ifşa edebilirsin.' };
 if (accuserId === targetId) return { error: 'Kendini ifşa edemezsin.' };
 if (!['active', 'pending'].includes(target.status)) return { error: 'Bu oyuncunun görevi artık aktif değil.' };
 if ((player.guesses ?? 0) >= 2) return { error: 'Bu turdaki 2 ifşa hakkını kullandın.' };
 if (!guess || guess.trim().length < 10 || guess.length > 200) return { error: 'Tahminini 10–200 karakterle anlat.' };
 const accusations = (r.accusations ??= []);
 if (accusations.some(a => a.accuserId === accuserId && a.targetId === targetId && a.status === 'pending' && a.version === version(target))) return { error: 'Bu kişi için zaten değerlendirilmesi beklenen bir tahminin var.' };
 player.guesses = (player.guesses ?? 0) + 1;
 const accusation = { id: randomUUID().slice(0, 8), accuserId, targetId, guess: guess.trim(), task: target.task, version: version(target), status: 'pending', at: Date.now() };
 accusations.push(accusation);return { accusation };
}
function resolve(r, id, correct) {
 const a = r.accusations?.find(x => x.id === id);
 if (!a || a.status !== 'pending') return 'Bu tahmin zaten değerlendirildi.';
 const p = r.players[a.targetId];
 if (!p || version(p) !== a.version || !['active', 'pending'].includes(p.status)) {a.status = 'stale';return 'Görev değişmiş veya sona ermiş; bu tahmin artık geçerli değil.';}
 a.status = correct ? 'correct' : 'wrong';
 if (correct) {p.status = 'exposed';delete p.claimId;}
 return null;
}
module.exports = { key, version, change, accuse, resolve };
