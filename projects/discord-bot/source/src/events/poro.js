const { Events } = require('discord.js');
const store = require('../utils/store');
const poro = require('../features/poro');
module.exports = { name: Events.ClientReady, once: true, async execute(client) {
  let running = false;
  const last = new Map();
  const tick = async () => {
    if (running) return;
    running = true;
    try {
      for (const guild of client.guilds.cache.values()) {
        const p=store.guild(guild.id).poro;
        if (!p?.channelId) continue;
        const now=Date.now();
        const due=(p.combat?.battle && p.combat.battle.expiresAt<=now)||(p.reaction && p.reaction.until<=now)||(p.trip && p.trip.endsAt<=now)||(p.sleepUntil && p.sleepUntil<=now);
        if(!due && now-(last.get(guild.id)??0)<5*60_000) continue;
        if(p.reaction?.until<=now){delete p.reaction;store.save();}
        last.set(guild.id,now);
        try { await poro.refresh(guild); } catch (err) { console.warn('[poro] panel yenilenemedi:', err.message); }
      }
    } finally { running = false; }
  };
  await tick();
  setInterval(tick, 10_000).unref();
} };
