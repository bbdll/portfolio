const store = require('../utils/store');
const snapshots = new Map();
const queues = new Map();

function state(guildId) {
  const g = store.guild(guildId);
  return (g.inviteCounter ??= { startedAt: Date.now(), members: {} });
}

function enqueue(guildId, task) {
  const next = (queues.get(guildId) ?? Promise.resolve()).then(task);
  const settled = next.catch((err) => console.warn('[davet]', guildId, err.message));
  queues.set(guildId, settled);
  settled.finally(() => { if (queues.get(guildId) === settled) queues.delete(guildId); });
  return settled;
}

async function snapshot(guild) {
  const invites = await guild.invites.fetch();
  return new Map([...invites.values()].map((i) => [i.code, { uses: i.uses ?? 0, inviterId: i.inviterId ?? i.inviter?.id ?? null }]));
}

// Multiple increments cannot be matched to individual members reliably.
function identify(before, after) {
  if (!before) return null;
  const changed = [...after].filter(([code, invite]) => invite.uses > (before.get(code)?.uses ?? 0));
  if (changed.length !== 1) return null;
  const [code, invite] = changed[0];
  return invite.uses - (before.get(code)?.uses ?? 0) === 1 ? invite.inviterId : null;
}

async function initialize(guild) {
  try {
    snapshots.set(guild.id, await snapshot(guild));
    const data = state(guild.id);
    if (Object.keys(data.members).length) {
      const members = await guild.members.fetch();
      for (const [id, record] of Object.entries(data.members)) record.active = members.has(id);
    }
    store.save();
    console.log('[davet] takip hazır:', guild.id);
  } catch (err) {
    snapshots.delete(guild.id);
    console.warn('[davet] takip başlatılamadı (Sunucuyu Yönet yetkisini kontrol edin):', guild.id, err.message);
  }
}

function recordJoin(guildId, memberId, inviterId, now = Date.now()) {
  const data = state(guildId);
  const old = data.members[memberId];
  // Returning members never inflate the unique-member counter.
  data.members[memberId] = {
    inviterId: old?.inviterId ?? (inviterId !== memberId ? inviterId : null),
    joinedAt: old?.joinedAt ?? now,
    lastJoinedAt: now,
    active: true,
  };
  store.save();
}

async function joined(member) {
  const guild = member.guild;
  const before = snapshots.get(guild.id);
  let inviterId = null;
  try {
    const after = await snapshot(guild);
    snapshots.set(guild.id, after);
    inviterId = identify(before, after);
  } catch (err) {
    snapshots.delete(guild.id);
    console.warn('[davet] davetler okunamadı:', guild.id, err.message);
  }
  if (!member.user.bot) recordJoin(guild.id, member.id, inviterId);
}

function left(member) {
  const record = state(member.guild.id).members[member.id];
  if (record) { record.active = false; store.save(); }
}

function list(guildId, inviterId) {
  return Object.entries(state(guildId).members)
    .filter(([, record]) => record.inviterId === inviterId)
    .map(([id, record]) => ({ id, ...record }));
}

module.exports = { state, enqueue, initialize, joined, left, list, identify, recordJoin, snapshots };
