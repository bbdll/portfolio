const { test } = require('node:test');
const assert = require('node:assert/strict');
const { pickWinners, render } = require('../src/features/giveaways');

test('booster receives exactly two of three ticket intervals', () => {
  const gw = { entries: ['regular', 'booster'], winners: 1 };
  const counts = { regular: 0, booster: 0 };
  for (let i = 0; i < 300; i++) counts[pickWinners(gw, [], new Set(['booster']), () => (i + 0.5) / 300)[0]]++;
  assert.deepEqual(counts, { regular: 100, booster: 200 });
});
test('multiple winners are unique; reroll exclusions and small pools work', () => {
  const gw = { entries: ['a', 'b', 'b', 'c'], winners: 3 };
  assert.equal(new Set(pickWinners(gw, [], new Set(['b']), () => 0.5)).size, 3);
  assert.deepEqual(pickWinners({ ...gw, winners: 1 }, ['b'], new Set(['b']), () => 0), ['a']);
  assert.equal(pickWinners({ ...gw, winners: 5 }).length, 3);
  assert.deepEqual(pickWinners({ entries: [], winners: 1 }), []);
});
test('giveaway message states booster weighting', () => {
  const payload = render({ prize: 'Test', entries: [], winners: 1, endsAt: Date.now(), hostId: '1' });
  assert.match(payload.embeds[0].data.description, /2 bilet/);
});
