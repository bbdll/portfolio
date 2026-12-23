const { ActionRowBuilder, ButtonBuilder, ButtonStyle, ChannelType, PermissionFlagsBits: P, RESTJSONErrorCodes } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { EPHEMERAL, fail, ok, say } = require('../utils/helpers');
const access = require('./access-policy');

const PREFIX = 'k';
const INVITE = /^(?:https?:\/\/)?(?:discord\.gg\/|discord(?:app)?\.com\/invite\/)([a-z0-9_-]{2,64})\/?(?:\?[^\s#]*)?$/i;
const BOT_PERMS = [P.ViewChannel, P.SendMessages, P.EmbedLinks, P.ReadMessageHistory];
const quiet = { allowedMentions: { parse: [] } };
const reviewing = new Set();

const canPost = (guild, channel) => channel?.guildId === guild.id && channel.type === ChannelType.GuildText
  && channel.permissionsFor(guild.members.me)?.has(BOT_PERMS);
const isPrivate = (guild, channel) => !channel.permissionsFor(guild.roles.everyone)?.has(P.ViewChannel);
const editReply = (i, embed) => i.editReply({ embeds: [embed], ...quiet });
const footer = (app) => `Partnerlik #${app.id}`;
const inviteLink = (app) => `https://discord.gg/${app.code}`;
const postLink = (guildId, app) => `https://discord.com/channels/${guildId}/${app.publication.channelId}/${app.publication.messageId}`;
const applications = (g) => (g.partnerApplications ??= {});

async function fetchInvite(i, code) {
  try {
    const invite = await i.client.fetchInvite(code);
    return invite.guild && (!invite.expiresTimestamp || invite.expiresTimestamp > Date.now()) ? invite : null;
  } catch (err) {
    if (err.code === RESTJSONErrorCodes.UnknownInvite) return null;
    throw err;
  }
}

function configure(i) {
  if (!access.founderAllowed(i) || !i.memberPermissions?.has(P.ManageGuild)) {
    return say(i, fail('Partnerlik ayarlarını değiştirmek için sunucu yönetim yetkisi gerekiyor.'));
  }
  const review = i.options.getChannel('inceleme', true);
  const publish = i.options.getChannel('yayin', true);
  const role = i.options.getRole('yetkili');
  if (review.id === publish.id || !canPost(i.guild, review) || !canPost(i.guild, publish)) {
    return say(i, fail('Botun okuyabildiği ve mesaj gönderebildiği iki ayrı metin kanalı seçin.'));
  }
  if (!isPrivate(i.guild, review)) return say(i, fail('İnceleme kanalı @everyone rolüne kapalı olmalı.'));
  if (role && (role.id === i.guildId || !review.permissionsFor(role)?.has(P.ViewChannel))) {
    return say(i, fail('İnceleme kanalını görebilen bir yetkili rolü seçin.'));
  }
  store.guild(i.guildId).settings.partners = { reviewId: review.id, publishId: publish.id, reviewerId: role?.id };
  store.flush();
  return say(i, ok(`Başvurular <#${review.id}> kanalına, onaylanan ilanlar <#${publish.id}> kanalına gidecek.`));
}

function card(app, invite, status) {
  const fields = [{ name: 'Discord daveti', value: inviteLink(app) }];
  if (status) fields.push({ name: 'Başvuran', value: `<@${app.authorId}>` }, { name: 'Durum', value: status });
  if (Number.isInteger(invite?.memberCount)) fields.push({ name: 'Yaklaşık üye sayısı', value: ui.num(invite.memberCount) });
  return ui.panel({ title: invite?.guild.name ?? app.name, description: app.description, fields, footerText: footer(app) });
}

async function submit(i) {
  const code = i.options.getString('davet', true).trim().match(INVITE)?.[1];
  const description = i.options.getString('tanitim', true).trim();
  if (!code || !description) return say(i, fail('Bir Discord davet linki ve sunucu tanıtımı girin.'));
  const g = store.guild(i.guildId);
  if (!g.settings.partners) return say(i, fail('Partnerlik sistemi henüz kurulmamış.'));

  await i.deferReply({ flags: EPHEMERAL });
  let invite;
  try {
    invite = await fetchInvite(i, code);
  } catch (err) {
    console.warn('[partner] Davet doğrulanamadı:', err.message);
    return editReply(i, fail('Discord daveti doğrulanamadı. Tekrar dene.'));
  }
  if (!invite || invite.guild.id === i.guildId) return editReply(i, fail('Başka bir sunucuya ait geçerli bir davet linki girin.'));
  const { reviewId, publishId } = g.settings.partners;
  const review = i.guild.channels.cache.get(reviewId);
  if (!canPost(i.guild, review) || !isPrivate(i.guild, review) || !canPost(i.guild, i.guild.channels.cache.get(publishId))) {
    return editReply(i, fail('Partnerlik kanalları hazır değil. Bir yetkiliye bildir.'));
  }

  const records = applications(g);
  const existing = Object.values(records);
  if (existing.some((app) => app.serverId === invite.guild.id && app.status !== 'rejected')) {
    return editReply(i, fail('Bu sunucu için bekleyen veya onaylanmış bir başvuru var.'));
  }
  if (existing.some((app) => app.authorId === i.user.id && app.status === 'pending')) {
    return editReply(i, fail('Bekleyen başvurun bitmeden yenisini açamazsın.'));
  }
  const app = { id: i.id, authorId: i.user.id, serverId: invite.guild.id, name: invite.guild.name, code, description, reviewId, status: 'pending' };
  const buttons = new ActionRowBuilder().addComponents(
    new ButtonBuilder().setCustomId(`${PREFIX}:approve:${app.id}`).setLabel('Onayla ve yayımla').setStyle(ButtonStyle.Success),
    new ButtonBuilder().setCustomId(`${PREFIX}:reject:${app.id}`).setLabel('Reddet').setStyle(ButtonStyle.Danger),
  );
  records[app.id] = app;
  try {
    store.flush();
    await review.send({ embeds: [card(app, invite, 'İnceleme bekliyor')], components: [buttons], nonce: `r${app.id}`, enforceNonce: true, ...quiet });
  } catch (err) {
    delete records[app.id];
    store.flush();
    console.warn('[partner] Başvuru inceleme kanalına gönderilemedi:', err.message);
    return editReply(i, fail('Başvuru incelemeye gitmedi. Tekrar dene.'));
  }
  return editReply(i, ok('Başvurunuz incelemeye gitti. Sonucu `/partner durum` ile görebilirsiniz.'));
}

function status(i) {
  const records = Object.values(applications(store.guild(i.guildId)));
  const app = records.findLast((entry) => entry.authorId === i.user.id);
  if (!app) return say(i, fail('Henüz partnerlik başvurunuz yok.'));
  if (app.status === 'approved') return say(i, ok(`Başvurunuz onaylandı. [Partner ilanı](${postLink(i.guildId, app)})`));
  return say(i, ok(app.status === 'rejected' ? 'Son partnerlik başvurunuz reddedildi.' : 'Başvurunuz inceleme bekliyor.'));
}

// Yayımdan hemen sonra bağlantı kesilirse, yeniden onaylamadan önce ilanı bul.
async function findPost(channel, app, botId) {
  let before;
  while (true) {
    const messages = await channel.messages.fetch({ limit: 100, before, cache: false });
    const post = messages.find((m) => m.author.id === botId && m.embeds.some((e) => e.footer?.text === footer(app)));
    if (post) return post;
    before = messages.lastKey();
    if (messages.size < 100 || BigInt(before) <= BigInt(app.publication.after)) return null;
  }
}

async function button(i, [action, id]) {
  if (action !== 'approve' && action !== 'reject') return;
  const g = store.guild(i.guildId);
  const settings = g.settings.partners;
  const app = applications(g)[id];
  const canReview = i.memberPermissions?.has(P.ManageGuild) || i.member?.roles?.cache?.has(settings?.reviewerId);
  if (!canReview) return say(i, fail('Bu başvuruyu yalnızca partnerlik yetkilileri inceleyebilir.'));
  if (!app || i.channelId !== app.reviewId || i.message.author.id !== i.client.user.id || app.status !== 'pending') {
    return say(i, fail('Bu başvuru artık inceleme beklemiyor.'));
  }
  if (reviewing.has(id)) return say(i, fail('Bu başvuru şu anda işleniyor.'));

  reviewing.add(id);
  try {
    await i.deferReply({ flags: EPHEMERAL });
    const channel = i.guild.channels.cache.get(app.publication?.channelId ?? settings?.publishId);
    let post;
    if (app.publication) {
      if (!canPost(i.guild, channel)) return editReply(i, fail('Önceki yayımı kontrol etmek için botun yayın kanalına erişmesi gerekiyor.'));
      post = await findPost(channel, app, i.client.user.id);
    }
    if (action === 'approve' && !post) {
      if (!canPost(i.guild, channel) || channel.id === app.reviewId) return editReply(i, fail('Partner yayın kanalını ve bot izinlerini kontrol edin.'));
      const invite = await fetchInvite(i, app.code);
      if (!invite || invite.guild.id !== app.serverId) return editReply(i, fail('Davet artık geçerli değil. Başvuruyu reddedip yeni davet isteyin.'));
      app.publication ??= { channelId: channel.id, after: i.id };
      store.flush();
      post = await channel.send({ embeds: [card(app, invite)], nonce: `p${app.id}`, enforceNonce: true, ...quiet });
    }
    app.status = post ? 'approved' : 'rejected';
    if (post) app.publication.messageId = post.id;
    store.flush();
    const result = post ? `[Yayımlandı](${postLink(i.guildId, app)})` : 'Reddedildi';
    await i.message.edit({ embeds: [card(app, null, result)], components: [], ...quiet }).catch((err) => {
      console.warn('[partner] İnceleme kartı güncellenemedi:', err.message);
    });
    return editReply(i, ok(post ? `Partner ilanı [yayımlandı](${postLink(i.guildId, app)}).` : 'Başvuru reddedildi.'));
  } catch (err) {
    if (!i.deferred) throw err;
    console.warn('[partner] Başvuru işlenemedi:', err.message);
    return editReply(i, fail('İşlem doğrulanamadı. Aynı inceleme kartından tekrar dene.'));
  } finally {
    reviewing.delete(id);
  }
}

module.exports = { prefix: PREFIX, configure, submit, status, button };
