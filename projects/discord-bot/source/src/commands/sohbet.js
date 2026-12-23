const { ActionRowBuilder, AttachmentBuilder, ButtonBuilder, ButtonStyle, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { ai: cfg } = require('../config');
const { fail, ok, say } = require('../utils/helpers');
const companion = require('../features/companion');
const cards = require('../utils/cards');

const choices = (obj) => Object.entries(obj).map(([value, { label }]) => ({ name: label, value }));

const profile = (interaction) => store.user(interaction.user.id).ai;

const handlers = {
  async baslat(interaction) {
    if (!companion.configured()) {
      return say(interaction, fail('Sohbet özelliği bu botta henüz etkinleştirilmemiş. Bot yöneticisi sohbet API anahtarını ayarlamalı.'));
    }
    if (profile(interaction)?.enabled) {
      if (companion.needsConsent(profile(interaction))) {
        companion.startPending(interaction.user.id, { resume: true });
        return interaction.reply(companion.consentPayload());
      }
      return say(interaction, fail('Sohbet zaten aktif. Ayarlar: `/sohbet kisilik`.'));
    }
    companion.startPending(interaction.user.id, {
      name: companion.cleanName(interaction.options.getString('isim'), 'Luna'),
      call: companion.cleanName(interaction.options.getString('hitap'), interaction.user.displayName),
      gender: interaction.options.getString('cinsiyet') ?? 'kadin',
      style: interaction.options.getString('tarz') ?? 'mesafeli',
    });
    return interaction.reply(companion.consentPayload());
  },

  async kisilik(interaction) {
    const p = profile(interaction);
    if (!p?.enabled) return say(interaction, fail('Önce `/sohbet baslat` ile sohbeti başlatın.'));
    const name = interaction.options.getString('isim');
    const call = interaction.options.getString('hitap');
    const gender = interaction.options.getString('cinsiyet');
    const style = interaction.options.getString('tarz');
    if (!name && !call && !gender && !style) return say(interaction, fail('Değiştirmek istediğiniz en az bir ayarı seçin.'));
    if (name) p.name = companion.cleanName(name, p.name);
    if (call) p.call = companion.cleanName(call, p.call);
    if (gender) p.gender = gender;
    if (style) p.style = style;
    store.save();
    return say(interaction, ok(`Güncellendi: **${p.name}**  •  ${companion.STYLES[p.style].label}  •  Hitap: ${p.call}`));
  },

  async durum(interaction) {
    const p = profile(interaction);
    if (!p?.enabled) return say(interaction, fail('Sohbet aktif değil. Başlatmak için `/sohbet baslat`.'));
    const used = p.day === companion.today() ? p.count : 0;
    const info = companion.statusOf(p);
    const extra = `Bugünkü mesaj ${used}/${cfg.dailyLimit}  •  Kendiliğinden mesaj: ${p.proactive ? 'açık' : 'kapalı'}`;

    if (cards.available()) {
      await interaction.deferReply({ flags: 64 });
      const png = await cards.companionCard(info).catch(() => null);
      if (png) {
        return interaction.editReply({
          content: ui.subtext(extra),
          files: [new AttachmentBuilder(png, { name: 'sohbet.png', description: `${info.name}: ${info.stage}, ${info.closeness} puan` })],
        });
      }
    }
    const send = interaction.deferred ? (payload) => interaction.editReply(payload) : (payload) => say(interaction, payload);
    return send({
      embeds: [
        ui.panel({
          category: 'Sohbet',
          title: info.name,
          description: ui.subtext(extra),
          fields: [
            { name: 'Tarz', value: info.style, inline: true },
            { name: 'Yakınlık', value: `${info.stage} (${info.closeness} puan)`, inline: true },
            { name: 'Birlikte', value: `${info.days} gün`, inline: true },
            { name: 'Seri', value: `${info.streak} gün`, inline: true },
            { name: 'Mesaj', value: String(info.messages), inline: true },
            { name: 'Hafıza', value: info.hasNotes ? 'Var' : 'Henüz yok', inline: true },
          ],
        }),
      ],
    });
  },

  async bildirim(interaction) {
    const p = profile(interaction);
    if (!p?.enabled) return say(interaction, fail('Önce `/sohbet baslat` ile sohbeti başlatın.'));
    const on = interaction.options.getString('durum', true) === 'acik';
    p.proactive = on;
    p.unanswered = 0;
    store.save();
    return say(
      interaction,
      ok(
        on
          ? `**${p.name}** günde en fazla bir kez, ${cfg.proactive.startHour}:00-${cfg.proactive.endHour}:00 arasında kendiliğinden yazabilir. ${cfg.proactive.maxUnanswered} cevapsız mesajdan sonra susar.`
          : 'Kendiliğinden mesajlar kapalı. Yalnızca sen yazınca cevap verir.',
      ),
    );
  },

  async hafiza(interaction) {
    const p = profile(interaction);
    if (!p?.enabled) return say(interaction, fail('Sohbet aktif değil.'));
    return say(
      interaction,
      ui.panel({
        category: 'Sohbet',
        title: 'Hafıza',
        description: p.notes || 'Henüz not yok. Sohbet uzadıkça önemli şeyler buraya yazılır.',
        footerText: `${p.history.length} mesajlık son geçmiş saklanıyor`,
      }),
    );
  },

  async sifirla(interaction) {
    const p = profile(interaction);
    if (!p?.enabled) return say(interaction, fail('Sohbet aktif değil.'));
    p.history = [];
    p.notes = '';
    store.save();
    return say(interaction, ok('Sohbet geçmişi ve notlar sıfırlandı. Kişilik ayarların duruyor.'));
  },

  async sil(interaction) {
    if (!profile(interaction)) return say(interaction, fail('Silinecek bir sohbet verisi yok.'));
    return interaction.reply({
      embeds: [ui.warn('Sohbet geçmişin, notların ve ayarların silinecek. Emin misin?')],
      components: [
        new ActionRowBuilder().addComponents(
          new ButtonBuilder().setCustomId('a:del').setLabel('Evet, hepsini sil').setStyle(ButtonStyle.Danger),
          new ButtonBuilder().setCustomId('a:keep').setLabel('Vazgeç').setStyle(ButtonStyle.Secondary),
        ),
      ],
      flags: 64,
    });
  },
};

const personaOptions = (s, required = false) =>
  s
    .addStringOption((o) => o.setName('isim').setDescription('Karakterin adı (varsayılan: Luna)').setMaxLength(24).setRequired(false))
    .addStringOption((o) => o.setName('hitap').setDescription('Size nasıl hitap etsin?').setMaxLength(24))
    .addStringOption((o) => o.setName('cinsiyet').setDescription('Karakterin cinsiyeti (varsayılan: kadın)').addChoices(...choices(companion.GENDERS)))
    .addStringOption((o) => o.setName('tarz').setDescription('Konuşma tarzı (varsayılan: mesafeli ve flörtöz)').addChoices(...choices(companion.STYLES)));

module.exports = {
  category: 'Sohbet',
  dm: true,
  data: new SlashCommandBuilder()
    .setName('sohbet')
    .setDescription('Özel mesajlarda sohbet edebileceğiniz yapay zekâ arkadaşı')
    .addSubcommand((s) => personaOptions(s.setName('baslat').setDescription('Sohbet arkadaşınızı oluşturun (18+)')))
    .addSubcommand((s) => personaOptions(s.setName('kisilik').setDescription('Adını, tarzını ve hitabını değiştirin')))
    .addSubcommand((s) => s.setName('durum').setDescription('Ayarlarınızı ve günlük kullanımınızı gösterir'))
    .addSubcommand((s) =>
      s
        .setName('bildirim')
        .setDescription('Karakterin size kendiliğinden yazıp yazmayacağını ayarlayın')
        .addStringOption((o) => o.setName('durum').setDescription('Kendiliğinden mesaj').setRequired(true).addChoices({ name: 'Kapalı', value: 'kapali' }, { name: 'Günde en fazla bir kez', value: 'acik' })),
    )
    .addSubcommand((s) => s.setName('hafiza').setDescription('Sizin hakkınızda hatırladıklarını gösterir'))
    .addSubcommand((s) => s.setName('sifirla').setDescription('Sohbet geçmişini ve notları sıfırlar'))
    .addSubcommand((s) => s.setName('sil').setDescription('Tüm sohbet verilerinizi kalıcı olarak siler')),

  async execute(interaction) {
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
