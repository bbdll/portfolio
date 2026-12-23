const { ChannelType, Events, PermissionFlagsBits: P, RESTJSONErrorCodes, Routes } = require('discord.js');
const store = require('../utils/store');

const CATALOGUE = '100000000000000010';
const CODE = 'hope';
const INTERVAL = 30_000;
const DM_RECIPIENTS = { memberB: '100000000000000012', memberA: '100000000000000011' };
const DM_INTERVAL = 5 * 60_000;
const DM_LIMIT = 5;

function alertChannel(guild, settings) {
  for (const id of new Set([settings.guardLogChannel, settings.logChannel])) {
    const channel = guild.channels.cache.get(id);
    if (channel?.type !== ChannelType.GuildText) continue;
    if (channel.permissionsFor(guild.roles.everyone)?.has(P.ViewChannel) !== false) continue;
    if (channel.permissionsFor(guild.members.me)?.has([P.ViewChannel, P.SendMessages])) return channel;
  }
  return null;
}

async function alertByDm(client, watch, content) {
  const progress = (watch.dm ??= {});
  for (const [name, id] of Object.entries(DM_RECIPIENTS)) {
    const delivery = (progress[id] ??= { attempts: 0, nextAt: 0 });
    const now = Date.now();
    if (delivery.closed || delivery.attempts >= DM_LIMIT || now < delivery.nextAt) continue;

    delivery.attempts++;
    delivery.nextAt = now + DM_INTERVAL;
    store.flush();
    try {
      await client.users.send(id, {
        content: `${content}\n-# Uyarı ${delivery.attempts}/${DM_LIMIT}`,
        allowedMentions: { parse: [] },
        nonce: `hope-${now.toString(36)}-${name}`,
        enforceNonce: true,
      });
      console.log(`[hope-watch] dm sent to ${name} (${delivery.attempts}/${DM_LIMIT})`);
    } catch (err) {
      if (err.code === RESTJSONErrorCodes.CannotSendMessagesToThisUser) {
        delivery.closed = true;
        store.flush();
      }
      console.warn(`[hope-watch] dm to ${name} failed (${err.status ?? err.code ?? err.name})`);
    }
  }
}

module.exports = {
  name: Events.ClientReady,
  once: true,
  async execute(client) {
    const guild = client.guilds.cache.get(CATALOGUE);
    if (!guild) return;
    const data = store.guild(guild.id);
    const watch = (data.hopeWatch ??= { alerted: false });
    let misses = 0;
    let running = false;
    let status;

    function report(next) {
      if (next === status) return;
      status = next;
      console.log(`[hope-watch] ${status}`);
    }

    async function check() {
      if (running) return;
      running = true;
      try {
        const invite = await client.rest.get(Routes.invite(CODE));
        misses = 0;
        if (watch.alerted || watch.dm) {
          watch.alerted = false;
          delete watch.dm;
          store.flush();
        }
        report(`active guild=${invite.guild?.id ?? 'unknown'}`);
      } catch (err) {
        if (err.status !== 404 || err.code !== RESTJSONErrorCodes.UnknownInvite) {
          misses = 0;
          report(`check failed (${err.status ?? err.code ?? err.name})`);
          return;
        }
        if (++misses === 1) {
          report('missing, checking again');
          return;
        }
        const eligible = guild.features.includes('VANITY_URL');
        const next = eligible
          ? 'Catalogue’da **Sunucu Ayarları → Takviye Avantajları → Özel Davet Bağlantısı** bölümünde `hope` kodunu dene.'
          : 'Catalogue’da özel davet özelliği açıldığında **Sunucu Ayarları → Takviye Avantajları** bölümünde `hope` kodunu dene.';
        const alert = `Discord, \`discord.gg/${CODE}\` davetini art arda iki kontrolde bulamadı. Kod hâlâ ayrılmış olabilir.\n${next}`;
        await alertByDm(client, watch, alert);
        if (watch.alerted) return;
        const channel = alertChannel(guild, data.settings);
        if (!channel) {
          report('missing, no private log channel available');
          return;
        }
        await channel.send({
          content: `<@${guild.ownerId}> ${alert}`,
          allowedMentions: { parse: [], users: [guild.ownerId] },
        });
        watch.alerted = true;
        store.flush();
        report(`alert sent channel=${channel.id}`);
      } finally {
        running = false;
      }
    }

    const poll = () => check().catch(err => report(`alert failed (${err.status ?? err.code ?? err.name})`));
    console.log(`[hope-watch] ready channel=${alertChannel(guild, data.settings)?.id ?? 'none'} interval=${INTERVAL} dm=${Object.keys(DM_RECIPIENTS).join(',')} every=${DM_INTERVAL} limit=${DM_LIMIT}`);
    await poll();
    setInterval(poll, INTERVAL).unref();
  },
};
