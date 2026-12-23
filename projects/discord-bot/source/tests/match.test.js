const test = require('node:test');
const assert = require('node:assert/strict');
const { assignRoles, balanceTeams, buildPickOrder, eloDelta, GAMES } = require('../src/features/match');
const { formatDuration, parseDuration } = require('../src/utils/helpers');

const players = (elos) => elos.map((elo, i) => ({ id: `p${i}`, elo }));
const sum = (ids, list) => ids.reduce((s, id) => s + list.find((p) => p.id === id).elo, 0);

test('balanceTeams iki eşit takım üretir ve herkesi bir kez kullanır', () => {
  for (let run = 0; run < 25; run++) {
    const list = players([1500, 1400, 1300, 1200, 1100, 1000, 900, 800, 700, 600]);
    const { A, B } = balanceTeams(list, 5);
    assert.equal(A.length, 5);
    assert.equal(B.length, 5);
    assert.equal(new Set([...A, ...B]).size, 10);
  }
});

test('balanceTeams mükemmel bölünme varsa ELO farkını sıfırlar', () => {
  // 1500+1300+900+600+500 = 1200+1100+1000+800+700 = 4800
  const list = players([1500, 1300, 1200, 1100, 1000, 900, 800, 700, 600, 500]);
  for (let run = 0; run < 25; run++) {
    const { A, B } = balanceTeams(list, 5);
    assert.equal(sum(A, list), sum(B, list));
  }
});

test('balanceTeams çok eşitsiz havuzda bile en iyiye yakın kalır', () => {
  // En iyi bölünme 100 fark veriyor; algoritma en fazla +20 sapabilir.
  const list = players([2000, 1900, 1000, 1000, 1000, 1000, 1000, 1000, 100, 100]);
  for (let run = 0; run < 25; run++) {
    const { A, B } = balanceTeams(list, 5);
    assert.ok(Math.abs(sum(A, list) - sum(B, list)) <= 120);
  }
});

test('balanceTeams küçük takım boyutlarında da çalışır', () => {
  const { A, B } = balanceTeams(players([1200, 1000]), 1);
  assert.deepEqual([A.length, B.length], [1, 1]);
  assert.throws(() => balanceTeams(players([1, 2, 3]), 2));
});

test('kaptan draft sırası dengeli (A B B A A B B A)', () => {
  assert.deepEqual(buildPickOrder(8), ['A', 'B', 'B', 'A', 'A', 'B', 'B', 'A']);
  for (const size of [0, 2, 4, 6, 8]) {
    const order = buildPickOrder(size);
    assert.equal(order.filter((t) => t === 'A').length, order.filter((t) => t === 'B').length);
  }
});

test('ELO: eşit takımlarda ±16, favori kaybedince daha çok kaybeder', () => {
  assert.equal(eloDelta(1000, 1000, true), 16);
  assert.equal(eloDelta(1000, 1000, false), -16);
  assert.ok(eloDelta(1400, 1000, false) < -16);
  assert.ok(eloDelta(1000, 1400, true) > 16);
});

test('rol dağıtımı her oyuncuya farklı rol verir', () => {
  for (const game of ['lol', 'valorant']) {
    const ids = ['a', 'b', 'c', 'd', 'e'];
    const result = assignRoles(ids, GAMES[game].roles);
    assert.equal(new Set(Object.values(result)).size, 5);
    assert.deepEqual(Object.keys(result).sort(), ids);
  }
});

test('süre ayrıştırma', () => {
  assert.equal(parseDuration('10m'), 600_000);
  assert.equal(parseDuration('1h30m'), 5_400_000);
  assert.equal(parseDuration('2d'), 172_800_000);
  assert.equal(parseDuration('abc'), null);
  assert.equal(parseDuration('10'), null);
  assert.equal(parseDuration('10x'), null);
  assert.equal(formatDuration(5_400_000), '1 saat 30 dk');
});
