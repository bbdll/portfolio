const { Events } = require('discord.js');
const store = require('../utils/store');

// Mesaj önbellekten düşmüş olsa bile sergi bağlantısı silinebilsin.
module.exports = {
  name: Events.Raw,
  execute(_client, { t, d }) {
    if (!['MESSAGE_DELETE', 'MESSAGE_DELETE_BULK', 'MESSAGE_UPDATE', 'CHANNEL_DELETE'].includes(t) || !d?.guild_id) return;
    const g = store.guild(d.guild_id);
    const s = g.settings.sush;
    if (!s?.channels?.studio) return;
    if (t === 'CHANNEL_DELETE') {
      if (s.channels.studio !== d.id) return;
      delete s.channels.studio;
      delete s.studioPanel;
      delete g.studio;
      store.save();
      return;
    }
    if (s.channels.studio !== d.channel_id || !g.studio) return;
    if (t === 'MESSAGE_UPDATE' && (!d.attachments || d.attachments.some(a => !a.filename?.startsWith('SPOILER_') && a.content_type?.startsWith('image/')))) return;
    for (const id of d.ids ?? [d.id]) {
      if (!g.studio[id]) continue;
      delete g.studio[id];
      store.save();
    }
  },
};
