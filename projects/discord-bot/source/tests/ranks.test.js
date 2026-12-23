/**
 * Gerçek LoL ve Valorant rank merdivenleri: kademe + basamak hesabı, rol kurma/güncelleme/dizme, eski rollerin yeni adlara taşınması
 * ve rank rolü olan oyuncuların ELO'ya göre doğru role geçmesi. Sahte Discord rolleriyle çalışır.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const { Collection } = require('discord.js');

process.env.BOT_DB_FILE = path.join(os.tmpdir(), `bot-ranks-test-${process.pid}-${Date.now()}.json`);

const store = require('../src/utils/store');
const match = require('../src/features/match');
const { match: cfg } = require('../src/config');

const GID = 'gr';

test('merdivenler gerçek rank adlarını sırasıyla içerir', () => {
  assert.deepEqual(
    cfg.ladders.lol.map((t) => t.name),
    ['Iron', 'Bronze', 'Silver', 'Gold', 'Platinum', 'Emerald', 'Diamond', 'Master', 'Grandmaster', 'Challenger'],
  );
  assert.deepEqual(
    cfg.ladders.valorant.map((t) => t.name),
    ['Iron', 'Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Ascendant', 'Immortal', 'Radiant'],
  );
  for (const [game, ladder] of Object.entries(cfg.ladders)) {
    const mins = ladder.map((t) => t.min);
    assert.equal(mins[0], 0, `${game}: ilk kademe 0'dan başlamalı`);
    assert.deepEqual([...mins].sort((a, b) => a - b), mins, `${game}: ELO eşikleri artan olmalı`);
    assert.equal(new Set(mins).size, mins.length);
    assert.equal(new Set(ladder.map((t) => t.color)).size, ladder.length, `${game}: her kademenin rengi farklı olmalı`);
  }
  assert.ok(match.tierOf(cfg.defaultElo, 'lol').name === 'Silver' && match.tierOf(cfg.defaultElo, 'valorant').name === 'Silver', 'başlangıç ELO Silver olmalı');
});

test('LoL kademe ve basamak: IV en düşük, I en yüksek; Master ve üstü basamaksız', () => {
  const label = (elo) => match.tierOf(elo, 'lol').label;
  assert.equal(label(0), 'Iron IV');
  assert.equal(label(1050), 'Gold IV');
  assert.equal(label(1050 + 37), 'Gold IV');
  assert.equal(label(1050 + 38), 'Gold III');
  assert.equal(label(1050 + 75), 'Gold II');
  assert.equal(label(1050 + 113), 'Gold I');
  assert.equal(label(1199), 'Gold I');
  assert.equal(label(1200), 'Platinum IV');
  assert.equal(label(1700), 'Master');
  assert.equal(label(1950), 'Grandmaster');
  assert.equal(label(2500), 'Challenger');
  assert.equal(match.tierOf(1999, 'lol').division, '');
});

test('Valorant kademe ve basamak: 1 en düşük, 3 en yüksek; Radiant basamaksız', () => {
  const label = (elo) => match.tierOf(elo, 'valorant').label;
  assert.equal(label(0), 'Iron 1');
  assert.equal(label(850), 'Silver 1');
  assert.equal(label(850 + 67), 'Silver 2');
  assert.equal(label(850 + 134), 'Silver 3');
  assert.equal(label(1049), 'Silver 3');
  assert.equal(label(1699), 'Ascendant 3');
  assert.equal(label(1700), 'Immortal 1');
  assert.equal(label(1950), 'Radiant');
  assert.equal(match.tierOf(1500, 'valorant').name, 'Ascendant');
  assert.equal(match.tierOf(5000, 'valorant').name, 'Radiant');
});

test('genel oyun eski sade kademeleri kullanır ve her zaman geçerli kademe döner', () => {
  assert.equal(match.tierOf(1000).label, 'Gold');
  assert.equal(match.tierOf(1000, 'genel').name, 'Gold');
  assert.equal(match.tierOf(-50, 'lol').name, 'Iron');
  assert.equal(match.tierOf(1000, 'bilinmeyen-oyun').name, 'Gold');
  for (let elo = 0; elo <= 2600; elo += 13) {
    for (const game of ['lol', 'valorant', 'genel']) {
      const t = match.tierOf(elo, game);
      assert.ok(t.name && t.label.startsWith(t.name), `${game} ${elo}`);
    }
  }
});

/** Sahte sunucu: roles.create / edit / delete / setPositions gerçek gibi davranır (yeni rol en alta eklenir). */
function makeGuild() {
  const roles = new Collection();
  let counter = 0;
  const guild = {
    id: GID,
    roles: {
      cache: roles,
      fetch: async () => roles,
      create: async ({ name, color, colors }) => {
        for (const r of roles.values()) r.position++; // yeni rol en alta girer, diğerleri yukarı kayar
        const role = {
          id: `role${++counter}`,
          name,
          color: colors?.primaryColor ?? color,
          position: 1,
          edit: async ({ colors: c, ...data }) => void Object.assign(role, data, c ? { color: c.primaryColor } : {}),
          delete: async () => void roles.delete(role.id),
        };
        roles.set(role.id, role);
        return role;
      },
      setPositions: async (list) => void list.forEach(({ role, position }) => (roles.get(role).position = position)),
    },
    members: { cache: new Collection(), fetch: async () => null },
  };
  return { guild, roles };
}

const ladderOrder = (roles, map, game) => cfg.ladders[game].map((t) => roles.get(map[t.name]).position);

test('rank rolleri: sıfırdan kurulur, adlar oyuna göre, renkler gerçek, en düşük kademe en altta', async () => {
  const { guild, roles } = makeGuild();
  const g = store.guild(GID);
  g.settings.rankRoles = {};
  const result = await match.ensureRankRoles(guild, g, 'valorant');
  assert.equal(result.created.length, 9);
  const map = g.settings.rankRoles.valorant;
  assert.deepEqual(Object.keys(map).sort(), cfg.ladders.valorant.map((t) => t.name).sort());
  assert.equal(roles.get(map.Radiant).name, 'Valorant • Radiant');
  assert.equal(roles.get(map.Radiant).color, 0xf6e5a0);
  assert.equal(roles.get(map.Iron).name, 'Valorant • Iron');
  const positions = ladderOrder(roles, map, 'valorant');
  assert.deepEqual([...positions].sort((a, b) => a - b), positions, 'Iron en altta, Radiant en üstte olmalı');

  // ikinci çalıştırma: değişiklik yok, yeni rol yok
  const again = await match.ensureRankRoles(guild, g, 'valorant');
  assert.deepEqual(again, { created: [], updated: [], removed: [] });
  assert.equal(roles.size, 9);
});

test('rank rolleri: eski 6 kademeli LoL rolleri yeniden kullanılır (Legend -> Challenger), eksikler eklenir, sıra düzelir', async () => {
  const { guild, roles } = makeGuild();
  const g = store.guild(GID);
  // Eski kurulum: Bronze ... Legend sırayla oluşturulmuş (eski sistemde Legend en altta kalıyordu)
  const old = {};
  for (const [name, color] of [['Bronze', 1], ['Silver', 2], ['Gold', 3], ['Platinum', 4], ['Diamond', 5], ['Legend', 6]]) {
    old[name] = (await guild.roles.create({ name: `LoL • ${name}`, color })).id;
  }
  g.settings.rankRoles = { lol: { ...old } };
  const legendId = old.Legend;
  const goldId = old.Gold;

  const result = await match.ensureRankRoles(guild, g, 'lol');
  const map = g.settings.rankRoles.lol;
  assert.equal(map.Challenger, legendId, 'eski Legend rolü Challenger olarak yeniden kullanılmalı');
  assert.equal(roles.get(legendId).name, 'LoL • Challenger');
  assert.equal(map.Gold, goldId, 'var olan roller yeniden oluşturulmamalı');
  assert.equal(roles.get(goldId).color, 0xcd8837, 'rol rengi gerçek rank rengine güncellenmeli');
  assert.deepEqual(result.created.sort(), ['Emerald', 'Grandmaster', 'Iron', 'Master']);
  assert.equal(result.removed.length, 0);
  assert.equal(roles.size, 10);
  const positions = ladderOrder(roles, map, 'lol');
  assert.deepEqual(positions, Array.from({ length: 10 }, (_, i) => i + 1), 'Iron en altta, Challenger en üstte, bitişik olmalı');
});

test('rank rolleri: merdivende olmayan eski rol silinir', async () => {
  const { guild, roles } = makeGuild();
  const g = store.guild(GID);
  const stray = await guild.roles.create({ name: 'Valorant • Efsane?', color: 9 });
  g.settings.rankRoles = { valorant: { Garip: stray.id } };
  const result = await match.ensureRankRoles(guild, g, 'valorant');
  assert.deepEqual(result.removed, [stray.id]);
  assert.equal(roles.has(stray.id), false);
  assert.equal(roles.size, 9);
});

test('rank rolleri: iki oyun tek blokta dizilir (LoL üstte, Valorant altta), blok en alttan başlar, diğer roller üstte kalır', async () => {
  const { guild, roles } = makeGuild();
  const g = store.guild(GID);
  g.settings.rankRoles = {};
  const other = await guild.roles.create({ name: 'Başka rol', color: 0 });
  await match.ensureRankRoles(guild, g, 'lol');
  await match.ensureRankRoles(guild, g, 'valorant');
  const ids = [...cfg.ladders.valorant.map((t) => g.settings.rankRoles.valorant[t.name]), ...cfg.ladders.lol.map((t) => g.settings.rankRoles.lol[t.name])];
  assert.deepEqual(ids.map((id) => roles.get(id).position), Array.from({ length: 19 }, (_, i) => i + 1), 'önce Valorant (Iron..Radiant), sonra LoL (Iron..Challenger), bire bir bitişik');
  assert.ok(roles.get(other.id).position > 19, 'rank dışı roller rank bloğunun üstünde kalmalı');
});

test('rank rolleri: oyuncular ELO değerine göre tek doğru role geçer (resyncRankRoles)', async () => {
  const { guild } = makeGuild();
  const g = store.guild(GID);
  g.settings.rankRoles = {};
  await match.ensureRankRoles(guild, g, 'lol');
  const map = g.settings.rankRoles.lol;

  const member = (id) => {
    const m = { id, roles: { cache: new Collection() } };
    m.roles.add = async (ids) => void [].concat(ids).forEach((r) => m.roles.cache.set(r, r));
    m.roles.remove = async (ids) => void [].concat(ids).forEach((r) => m.roles.cache.delete(r));
    guild.members.cache.set(id, m);
    return m;
  };
  const a = member('a');
  const b = member('b');
  g.players.lol = { a: { elo: 1000 }, b: { elo: 1720 } };
  assert.equal(await match.resyncRankRoles(guild, g, 'lol'), 2);
  assert.deepEqual([...a.roles.cache.keys()], [map.Silver]);
  assert.deepEqual([...b.roles.cache.keys()], [map.Master]);

  g.players.lol.a.elo = 1260; // Platinum
  await match.resyncRankRoles(guild, g, 'lol');
  assert.deepEqual([...a.roles.cache.keys()], [map.Platinum], 'eski rol kalkıp yenisi verilmeli');
  delete g.players.lol;
});

test.after(() => {
  try {
    store.flush();
    require('node:fs').rmSync(process.env.BOT_DB_FILE, { force: true });
  } catch {}
  setImmediate(() => process.exit(0));
});
