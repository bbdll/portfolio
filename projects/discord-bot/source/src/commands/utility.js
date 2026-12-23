const os = require('node:os');
const {
  ActionRowBuilder,
  ChannelType,
  ModalBuilder,
  PermissionFlagsBits: P,
  SlashCommandBuilder,
  TextInputBuilder,
  TextInputStyle,
  version: djsVersion,
} = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors } = require('../config');
const { EPHEMERAL, fail, formatDuration, ok, parseDuration, say, unix } = require('../utils/helpers');
const help = require('../features/help');

const TEXT = [ChannelType.GuildText, ChannelType.GuildAnnouncement];
const KEYCAPS = ['1️⃣', '2️⃣', '3️⃣', '4️⃣', '5️⃣'];
const MAX_REMINDER_MS = 30 * 86_400_000;
const DECISIONS = { onay: ['Onaylandı', colors.success], red: ['Reddedildi', colors.error], inceleme: ['İnceleniyor', colors.warn] };

async function fetchJson(url) {
  const res = await fetch(url, { signal: AbortSignal.timeout(8000), headers: { 'User-Agent': 'discord-bot' } });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

const field = (name, value, inline = true) => ({ name, value: String(value), inline });

const commands = [];
const add = (category, cmd) => commands.push({ category, ...cmd });

add('Araçlar', {
  data: new SlashCommandBuilder().setName('yardim').setDescription('Komutları kategorilere göre listeler'),
  execute: (interaction) => interaction.reply({ ...help.homePayload(interaction.client), flags: EPHEMERAL }),
});

add('Araçlar', {
  data: new SlashCommandBuilder().setName('ping').setDescription('Botun gecikmesini gösterir'),
  async execute(interaction) {
    const sent = await interaction.reply({ embeds: [ui.info('Ölçülüyor…')], withResponse: true });
    const roundtrip = sent.resource.message.createdTimestamp - interaction.createdTimestamp;
    return interaction.editReply({
      embeds: [ui.panel({ description: `API ${roundtrip} ms · Gateway ${Math.round(interaction.client.ws.ping)} ms` })],
    });
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder().setName('bilgi').setDescription('Bot istatistiklerini gösterir'),
  async execute(interaction) {
    const { client } = interaction;
    const members = client.guilds.cache.reduce((sum, g) => sum + g.memberCount, 0);
    return interaction.reply({
      embeds: [
        ui.panel({
          category: 'Bot bilgisi',
          title: client.user.displayName,
          thumbnail: client.user.displayAvatarURL({ size: 256 }),
          fields: [
            field('Sunucu', ui.num(client.guilds.cache.size)),
            field('Üye', ui.num(members)),
            field('Komut', client.commands.size),
            field('Çalışma süresi', formatDuration(process.uptime() * 1000)),
            field('Gecikme', `${Math.round(client.ws.ping)} ms`),
            field('Bellek', `${(process.memoryUsage().rss / 1024 / 1024).toFixed(0)} MB`),
            field('Altyapı', `Node ${process.version}  •  discord.js ${djsVersion}`, false),
          ],
        }),
      ],
    });
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('avatar')
    .setDescription('Bir kullanıcının profil fotoğrafını gösterir')
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı (varsayılan: siz)')),
  async execute(interaction) {
    const user = interaction.options.getUser('kullanici') ?? interaction.user;
    const member = interaction.options.getMember('kullanici') ?? interaction.member;
    const url = member?.displayAvatarURL({ size: 1024 }) ?? user.displayAvatarURL({ size: 1024 });
    return interaction.reply({ embeds: [ui.panel({ category: 'Avatar', title: user.displayName, image: url, description: `[Orijinal boyutta aç](${url})` })] });
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('kullanici')
    .setDescription('Bir kullanıcı hakkında bilgi verir')
    .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı (varsayılan: siz)')),
  async execute(interaction) {
    const user = interaction.options.getUser('kullanici') ?? interaction.user;
    const member = interaction.options.getMember('kullanici') ?? (user.id === interaction.user.id ? interaction.member : null);
    const roles = member ? member.roles.cache.filter((r) => r.id !== interaction.guild.id).sort((a, b) => b.position - a.position).map((r) => `${r}`) : [];
    const fields = [field('Kullanıcı', `${user}\n${ui.subtext(user.id)}`), field('Hesap oluşturma', `<t:${unix(user.createdTimestamp)}:D>\n${ui.subtext(`<t:${unix(user.createdTimestamp)}:R>`)}`)];
    if (member?.joinedTimestamp) fields.push(field('Sunucuya katılma', `<t:${unix(member.joinedTimestamp)}:D>\n${ui.subtext(`<t:${unix(member.joinedTimestamp)}:R>`)}`));
    if (roles.length) fields.push(field(`Roller (${roles.length})`, roles.slice(0, 15).join(' ') + (roles.length > 15 ? ' …' : ''), false));
    return interaction.reply({
      embeds: [ui.panel({ category: 'Kullanıcı bilgisi', title: member?.displayName ?? user.displayName, thumbnail: user.displayAvatarURL({ size: 256 }), color: member?.displayColor || undefined, fields })],
      allowedMentions: { parse: [] },
    });
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder().setName('sunucu').setDescription('Sunucu hakkında bilgi verir'),
  async execute(interaction) {
    const guild = interaction.guild;
    const channels = guild.channels.cache;
    return interaction.reply({
      embeds: [
        ui.panel({
          category: 'Sunucu bilgisi',
          title: guild.name,
          description: guild.description ?? undefined,
          thumbnail: guild.iconURL({ size: 256 }) ?? undefined,
          fields: [
            field('Sahip', `<@${guild.ownerId}>`),
            field('Kuruluş', `<t:${unix(guild.createdTimestamp)}:D>`),
            field('Üye', ui.num(guild.memberCount)),
            field('Yazı kanalı', channels.filter((c) => c.isTextBased() && !c.isVoiceBased() && !c.isThread()).size),
            field('Ses kanalı', channels.filter((c) => c.isVoiceBased()).size),
            field('Rol', guild.roles.cache.size - 1),
            field('Takviye', `${guild.premiumSubscriptionCount ?? 0} (Seviye ${guild.premiumTier})`),
          ],
        }),
      ],
    });
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('afk')
    .setDescription('AFK moduna geçer; etiketlenince sebebiniz gösterilir')
    .addStringOption((o) => o.setName('sebep').setDescription('Sebep').setMaxLength(100)),
  async execute(interaction) {
    const reason = interaction.options.getString('sebep') ?? 'AFK';
    store.guild(interaction.guildId).afk[interaction.user.id] = { reason, since: Date.now() };
    store.save();
    return say(interaction, ok(`AFK: ${reason}\n${ui.subtext('Mesaj yazınca AFK kapanır.')}`));
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('duyuru')
    .setDescription('Kanala duyuru gönderir')
    .setDefaultMemberPermissions(P.ManageMessages)
    .addStringOption((o) => o.setName('baslik').setDescription('Başlık').setRequired(true).setMaxLength(200))
    .addStringOption((o) => o.setName('mesaj').setDescription('Duyuru metni').setRequired(true).setMaxLength(2000))
    .addChannelOption((o) => o.setName('kanal').setDescription('Kanal (varsayılan: bu kanal)').addChannelTypes(...TEXT))
    .addRoleOption((o) => o.setName('etiket').setDescription('Etiketlenecek rol (varsayılan: yok)')),
  async execute(interaction) {
    const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
    const role = interaction.options.getRole('etiket');
    if (!channel.permissionsFor(interaction.guild.members.me).has([P.SendMessages, P.EmbedLinks])) return say(interaction, fail(`${channel} kanalına mesaj gönderemiyorum.`));
    if (role && !role.mentionable && !interaction.member.permissions.has(P.MentionEveryone)) return say(interaction, fail('Bu rolü etiketleme yetkiniz yok.'));
    await channel.send({
      content: role ? `${role}` : undefined,
      embeds: [
        ui.panel({
          category: 'Duyuru',
          title: interaction.options.getString('baslik', true),
          description: interaction.options.getString('mesaj', true).replaceAll('\\n', '\n'),
          footerText: interaction.member.displayName,
          timestamp: true,
        }),
      ],
      allowedMentions: { roles: role ? [role.id] : [] },
    });
    return say(interaction, ok(`Duyuru ${channel} kanalına gönderildi.`));
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('embed')
    .setDescription('Biçimlendirilmiş özel bir mesaj (embed) gönderir')
    .setDefaultMemberPermissions(P.ManageMessages)
    .addChannelOption((o) => o.setName('kanal').setDescription('Kanal (varsayılan: bu kanal)').addChannelTypes(...TEXT)),
  async execute(interaction) {
    const channel = interaction.options.getChannel('kanal') ?? interaction.channel;
    const input = (id, label, style, required, max, placeholder) =>
      new ActionRowBuilder().addComponents(new TextInputBuilder().setCustomId(id).setLabel(label).setStyle(style).setRequired(required).setMaxLength(max).setPlaceholder(placeholder ?? ''));
    return interaction.showModal(
      new ModalBuilder()
        .setCustomId(`u:embed:${channel.id}`)
        .setTitle('Embed oluştur')
        .addComponents(
          input('title', 'Başlık', TextInputStyle.Short, false, 256),
          input('description', 'Metin', TextInputStyle.Paragraph, true, 4000),
          input('color', 'Renk (HEX)', TextInputStyle.Short, false, 7, '#2B2D31'),
          input('image', 'Görsel bağlantısı', TextInputStyle.Short, false, 500, 'https://…'),
        ),
    );
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('anket')
    .setDescription('Reaksiyonlu anket başlatır')
    .addStringOption((o) => o.setName('soru').setDescription('Anket sorusu').setRequired(true).setMaxLength(250))
    .addStringOption((o) => o.setName('secenek1').setDescription('1. seçenek').setRequired(true).setMaxLength(100))
    .addStringOption((o) => o.setName('secenek2').setDescription('2. seçenek').setRequired(true).setMaxLength(100))
    .addStringOption((o) => o.setName('secenek3').setDescription('3. seçenek').setMaxLength(100))
    .addStringOption((o) => o.setName('secenek4').setDescription('4. seçenek').setMaxLength(100))
    .addStringOption((o) => o.setName('secenek5').setDescription('5. seçenek').setMaxLength(100)),
  async execute(interaction) {
    const options = [1, 2, 3, 4, 5].map((n) => interaction.options.getString(`secenek${n}`)).filter(Boolean);
    const message = await interaction.reply({
      embeds: [
        ui.panel({
          category: 'Anket',
          title: interaction.options.getString('soru', true),
          description: options.map((text, i) => `${KEYCAPS[i]}  ${text}`).join('\n\n'),
          footerText: `${interaction.member.displayName} başlattı`,
        }),
      ],
      withResponse: true,
    });
    const sent = message.resource.message;
    for (let i = 0; i < options.length; i++) await sent.react(KEYCAPS[i]).catch(() => {});
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('oneri')
    .setDescription('Sunucu için bir öneri gönderir')
    .addStringOption((o) => o.setName('metin').setDescription('Öneriniz').setRequired(true).setMaxLength(1500)),
  async execute(interaction) {
    const s = store.guild(interaction.guildId).settings;
    const channel = s.suggestionChannel && interaction.guild.channels.cache.get(s.suggestionChannel);
    if (!channel) return say(interaction, fail('Öneri sistemi ayarlı değil. Yetkililer `/ayarlar oneri` ile bir kanal seçmeli.'));
    const message = await channel.send({
      embeds: [
        ui.panel({
          category: 'Öneri',
          description: interaction.options.getString('metin', true),
          thumbnail: interaction.user.displayAvatarURL(),
          fields: [field('Gönderen', `${interaction.user}`), field('Durum', 'Oylamada')],
          timestamp: true,
        }),
      ],
    });
    await message.react('👍').catch(() => {});
    await message.react('👎').catch(() => {});
    return say(interaction, ok(`Öneriniz iletildi: ${message.url}`));
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('oneri-karar')
    .setDescription('Bir öneriye karar verir')
    .setDefaultMemberPermissions(P.ManageMessages)
    .addStringOption((o) => o.setName('mesaj_id').setDescription('Öneri mesajının ID değeri').setRequired(true))
    .addStringOption((o) => o.setName('karar').setDescription('Karar').setRequired(true).addChoices(...Object.entries(DECISIONS).map(([value, [name]]) => ({ name, value }))))
    .addStringOption((o) => o.setName('aciklama').setDescription('Yetkili notu').setMaxLength(500)),
  async execute(interaction) {
    const s = store.guild(interaction.guildId).settings;
    const channel = s.suggestionChannel && interaction.guild.channels.cache.get(s.suggestionChannel);
    const message = await channel?.messages.fetch(interaction.options.getString('mesaj_id', true).trim()).catch(() => null);
    const original = message?.embeds[0];
    if (!message || message.author.id !== interaction.client.user.id || original?.author?.name !== 'Öneri') {
      return say(interaction, fail('Öneri kanalında bu ID ile bir öneri bulunamadı.'));
    }
    const [label, color] = DECISIONS[interaction.options.getString('karar', true)];
    const note = interaction.options.getString('aciklama');
    const sender = original.fields.find((f) => f.name === 'Gönderen');
    await message.edit({
      embeds: [
        ui.panel({
          category: 'Öneri',
          description: original.description,
          thumbnail: original.thumbnail?.url,
          color,
          fields: [
            field('Gönderen', sender?.value ?? '—'),
            field('Durum', label),
            ...(note ? [field(`Yetkili notu • ${interaction.member.displayName}`, note, false)] : []),
          ],
          timestamp: true,
        }),
      ],
    });
    return say(interaction, ok(`Öneri **${label.toLowerCase()}** olarak işaretlendi.`));
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('hatirlat')
    .setDescription('Belirlediğiniz süre sonunda sizi etiketleyerek hatırlatır')
    .addStringOption((o) => o.setName('sure').setDescription('Süre (örn. 30m, 2h, 1d)').setRequired(true))
    .addStringOption((o) => o.setName('mesaj').setDescription('Neyi hatırlatayım?').setRequired(true).setMaxLength(300)),
  async execute(interaction) {
    const duration = parseDuration(interaction.options.getString('sure', true));
    if (!duration) return say(interaction, fail('Süre biçimi geçersiz. Örnek: `30m`, `2h`, `1d`.'));
    if (duration < 10_000 || duration > MAX_REMINDER_MS) return say(interaction, fail('Süre 10 saniye ile 30 gün arasında olmalı.'));
    const g = store.guild(interaction.guildId);
    if (g.reminders.filter((r) => r.userId === interaction.user.id).length >= 10) return say(interaction, fail('Zaten 10 hatırlatıcın var, abartma. Biri çalsın, sonra yenisini kur.'));
    const at = Date.now() + duration;
    g.reminders.push({ id: Date.now().toString(36), userId: interaction.user.id, channelId: interaction.channelId, text: interaction.options.getString('mesaj', true), at });
    store.save();
    return say(interaction, ok(`Hatırlatıcı kuruldu: <t:${unix(at)}:R>`));
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder().setName('hatirlatmalar').setDescription('Aktif hatırlatıcılarınızı listeler'),
  async execute(interaction) {
    const list = store.guild(interaction.guildId).reminders.filter((r) => r.userId === interaction.user.id).sort((a, b) => a.at - b.at);
    const body = list.length ? list.map((r) => `<t:${unix(r.at)}:R>  ${r.text}`).join('\n') : 'Aktif hatırlatıcınız yok.';
    return say(interaction, ui.panel({ category: 'Hatırlatıcılar', description: body }));
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder()
    .setName('hava')
    .setDescription('Bir şehrin hava durumunu gösterir')
    .addStringOption((o) => o.setName('sehir').setDescription('Şehir (örn. İstanbul)').setRequired(true).setMaxLength(60)),
  async execute(interaction) {
    await interaction.deferReply();
    try {
      const city = interaction.options.getString('sehir', true);
      const data = await fetchJson(`https://wttr.in/${encodeURIComponent(city)}?format=j1&lang=tr`);
      const now = data.current_condition[0];
      const area = data.nearest_area?.[0];
      const place = [area?.areaName?.[0]?.value, area?.country?.[0]?.value].filter(Boolean).join(', ') || city;
      const desc = now.lang_tr?.[0]?.value ?? now.weatherDesc?.[0]?.value ?? '—';
      return interaction.editReply({
        embeds: [
          ui.panel({
            category: 'Hava durumu',
            title: place,
            description: `**${now.temp_C}°C**  ${desc}`,
            fields: [field('Hissedilen', `${now.FeelsLikeC}°C`), field('Nem', `%${now.humidity}`), field('Rüzgar', `${now.windspeedKmph} km/sa`)],
            footerText: 'Kaynak: wttr.in',
          }),
        ],
      });
    } catch {
      return interaction.editReply({ embeds: [fail('Hava durumu gelmedi. Şehri doğru yazdıysan cama bak kanka.')] });
    }
  },
});

add('Araçlar', {
  data: new SlashCommandBuilder().setName('doviz').setDescription('Güncel döviz kurlarını (TL karşılığı) gösterir'),
  async execute(interaction) {
    await interaction.deferReply();
    try {
      const data = await fetchJson('https://open.er-api.com/v6/latest/USD');
      const try_ = data.rates.TRY;
      const rate = (code) => (try_ / data.rates[code]).toLocaleString('tr-TR', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
      return interaction.editReply({
        embeds: [
          ui.panel({
            category: 'Döviz',
            title: 'Güncel kurlar',
            fields: [field('USD', `${rate('USD')} ₺`), field('EUR', `${rate('EUR')} ₺`), field('GBP', `${rate('GBP')} ₺`)],
            footerText: `Kaynak: open.er-api.com • ${new Date(data.time_last_update_unix * 1000).toLocaleDateString('tr-TR')}`,
          }),
        ],
      });
    } catch {
      return interaction.editReply({ embeds: [fail('Kurlar gelmedi, görmesen daha iyi zaten. Biraz sonra tekrar dene.')] });
    }
  },
});

module.exports = commands;
