const { SlashCommandBuilder, ChannelType, PermissionFlagsBits: P } = require('discord.js');
const access = require('../features/access-policy');
const store = require('../utils/store');
const { EPHEMERAL } = require('../utils/helpers');
const active = new Set();

// Yalnızca canlı kanal başvuruları taşınır; geçmiş kayıt ve mesaj kimlikleri değişmez.
function moveReferences(g, from, to) {
  const changes = [];
  const visit = (object) => {
    for (const [key, value] of Object.entries(object ?? {})) {
      if (value === from) {
        changes.push([object, key]);
        object[key] = to;
      } else if (value && typeof value === 'object') visit(value);
    }
  };
  visit(g.settings);
  for (const record of [...(g.reminders ?? []), ...Object.values(g.missionRounds ?? {})]) {
    if (record.channelId === from) {
      changes.push([record, 'channelId']);
      record.channelId = to;
    }
  }
  return () => {
    for (const [object, key] of changes) if (object[key] === to) object[key] = from;
  };
}

function protectedChannel(g, id) {
  return Boolean(g.tickets?.[id] || g.poro?.channelId === id ||
    Object.values(g.matches ?? {}).some(m => m.channelId === id && m.status !== 'finished') ||
    Object.values(g.giveaways ?? {}).some(gw => gw.channelId === id && !gw.ended));
}

module.exports = {
  category: 'Moderasyon',
  data: new SlashCommandBuilder().setName('nuke')
    .setDescription('Kanalı silip aynı ad, kategori ve izinlerle yeniden oluşturur')
    .setDefaultMemberPermissions(P.Administrator)
    .addStringOption(o => o.setName('onay').setDescription('Eski kanal ve içeriği geri alınamaz. Onaylamak için SİL yaz.').setRequired(true)),
  async execute(i) {
    await i.deferReply({ flags: EPHEMERAL });
    const member = await i.guild.members.fetch(i.user.id);
    if (!access.isFounder(member)) return i.editReply('Bu işlem yalnızca kurucu rolüne açık.');
    if (!['SİL', 'SIL'].includes(i.options.getString('onay').trim())) {
      return i.editReply('Eski kanal ve içeriği kalıcı silinir; aynı ayarlarla boş kanal açılır. Kanal kimliği değişir, paneller ve webhook’lar taşınmaz. Onaylamak için `/nuke onay:SİL` kullan.');
    }
    const channel = await i.guild.channels.fetch(i.channelId, { force: true });
    if (channel?.type !== ChannelType.GuildText) return i.editReply('Bu komut yalnızca normal metin kanallarında kullanılabilir.');
    const g = store.guild(i.guildId);
    if (protectedChannel(g, channel.id)) {
      return i.editReply('Bu kanalda aktif maç, çekiliş, ticket veya Poro kaydı var. Önce ilgili işlemi bitir veya paneli başka kanala taşı.');
    }
    const me = await i.guild.members.fetchMe();
    if (!channel.deletable || !channel.permissionsFor(me)?.has([P.ViewChannel, P.ManageChannels, P.ManageRoles])) {
      return i.editReply('Kanalı görme, kanal yönetme ve izinleri kopyalamak için rol yönetme yetkilerim gerekiyor.');
    }
    if (active.has(channel.id)) return i.editReply('Bu kanal zaten yeniden oluşturuluyor.');
    active.add(channel.id);
    let replacement;
    let undo;
    let deleting = false;
    let deleted = false;
    const position = channel.rawPosition;
    const reason = `/nuke • kurucu ${i.user.id} • eski kanal ${channel.id}`;
    try {
      store.flush(); // Disk yazılamıyorsa yıkıcı işleme başlama.
      await i.editReply('Kanal aynı ayarlarla yeniden oluşturuluyor. Eski kanalın içeriği kalıcı silinecek.');
      replacement = await channel.clone({
        reason,
        defaultAutoArchiveDuration: channel.defaultAutoArchiveDuration,
        defaultThreadRateLimitPerUser: channel.defaultThreadRateLimitPerUser,
      });
      active.add(replacement.id);
      await replacement.setPosition(position, { reason });
      if (protectedChannel(g, channel.id)) throw Error('channel_in_use');
      undo = moveReferences(g, channel.id, replacement.id);
      store.flush();
      deleting = true;
      await channel.delete(reason);
      deleted = true;
    } catch (err) {
      // Ağ hatası, silmenin Discord tarafında başarısız olduğu anlamına gelmez.
      if (deleting) {
        try {
          const original = await i.guild.channels.fetch(channel.id, { force: true });
          deleted = original === null;
        } catch (checkError) {
          if (checkError.code === 10003) deleted = true;
          else {
            console.error('[nuke] kanal silme durumu doğrulanamadı:', channel.id, replacement.id);
            await i.editReply(`Silme sonucu doğrulanamadı. Yeni kanal: <#${replacement.id}>. Kanal ayarları yeni kanala yönlendirildi; tekrar denemeden önce eski kanalın durumunu kontrol et.`).catch(() => {});
            return;
          }
        }
      }
      if (!deleted) {
        if (undo) {
          undo();
          try { store.flush(); } catch { store.save(); }
        }
        console.error('[nuke] yeniden oluşturulamadı:', channel.id, err.code ?? err.name);
        await i.editReply(replacement
          ? `Eski kanal silinmedi. Oluşturulan kopya <#${replacement.id}> duruyor; işlem tamamlanamadı.`
          : 'Yeni kanal oluşturulamadı. Eski kanal silinmedi.').catch(() => {});
        return;
      }
    } finally {
      active.delete(channel.id);
      if (replacement) active.delete(replacement.id);
    }
    await replacement.send({ content: 'Kanal yeniden oluşturuldu.', allowedMentions: { parse: [] } }).catch(() => {});
    // Eski kanal silindiği için etkileşim yanıtı artık erişilebilir olmayabilir.
    await i.editReply(`Kanal yeniden oluşturuldu: <#${replacement.id}>`).catch(() => {});
  },
};
