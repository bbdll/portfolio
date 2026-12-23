/**
 * Discord'un yerel AutoMod altyapısı üzerinden çalışır: mesaj içeriği izni gerektirmez,
 * Discord tarafında anında engeller. Botun "Sunucuyu Yönet" yetkisi olmalı.
 */
const {
  AutoModerationActionType: Action,
  AutoModerationRuleEventType,
  AutoModerationRuleKeywordPresetType: Preset,
  AutoModerationRuleTriggerType: Trigger,
  PermissionFlagsBits: P,
  SlashCommandBuilder,
} = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { fail, ok, say } = require('../utils/helpers');

const PREFIX = 'Koruma • ';
const BLOCK_MESSAGE = 'Bu mesaj sunucu kuralları gereği engellendi.';
const INVITE_REGEX = '(?:discord(?:app)?\\.com/invite|discord\\.gg|dsc\\.gg)/[A-Za-z0-9-]+';

const RULES = {
  kufur: { name: 'Küfür Filtresi', triggerType: Trigger.KeywordPreset, triggerMetadata: { presets: [Preset.Profanity, Preset.Slurs] } },
  spam: { name: 'Spam Filtresi', triggerType: Trigger.Spam, triggerMetadata: {} },
  baglanti: { name: 'Davet Bağlantısı Engeli', triggerType: Trigger.Keyword, triggerMetadata: { regexPatterns: [INVITE_REGEX] } },
};
const WORDS_RULE = 'Özel Kelimeler';
const MENTION_RULE = 'Toplu Etiket Engeli';

async function ruleByName(guild, name) {
  const rules = await guild.autoModerationRules.fetch();
  return rules.find((r) => r.name === PREFIX + name) ?? null;
}

function actions(guild, extra = []) {
  const list = [{ type: Action.BlockMessage, metadata: { customMessage: BLOCK_MESSAGE } }, ...extra];
  const logChannel = store.guild(guild.id).settings.logChannel;
  if (logChannel && guild.channels.cache.has(logChannel)) {
    list.push({ type: Action.SendAlertMessage, metadata: { channel: logChannel } });
  }
  return list;
}

async function upsert(guild, name, spec, reason) {
  const existing = await ruleByName(guild, name);
  const payload = { ...spec, enabled: true, actions: spec.actions ?? actions(guild), reason };
  if (existing) return existing.edit(payload);
  return guild.autoModerationRules.create({ name: PREFIX + name, eventType: AutoModerationRuleEventType.MessageSend, ...payload });
}

async function toggle(interaction, key, state) {
  const spec = RULES[key];
  await interaction.deferReply({ flags: 64 });
  if (state) {
    await upsert(interaction.guild, spec.name, { triggerType: spec.triggerType, triggerMetadata: spec.triggerMetadata }, `${interaction.user.tag} etkinleştirdi`);
    return interaction.editReply({ embeds: [ok(`**${spec.name}** etkinleştirildi.`)] });
  }
  const rule = await ruleByName(interaction.guild, spec.name);
  if (!rule) return interaction.editReply({ embeds: [fail(`**${spec.name}** zaten kapalı.`)] });
  await rule.delete(`${interaction.user.tag} kapattı`);
  return interaction.editReply({ embeds: [ok(`**${spec.name}** kapatıldı.`)] });
}

const stateOption = (o) =>
  o
    .setName('durum')
    .setDescription('Açık mı, kapalı mı?')
    .setRequired(true)
    .addChoices({ name: 'Açık', value: 'on' }, { name: 'Kapalı', value: 'off' });

const handlers = {
  kufur: (i) => toggle(i, 'kufur', i.options.getString('durum', true) === 'on'),
  spam: (i) => toggle(i, 'spam', i.options.getString('durum', true) === 'on'),
  baglanti: (i) => toggle(i, 'baglanti', i.options.getString('durum', true) === 'on'),

  async 'etiket-limiti'(interaction) {
    const limit = interaction.options.getInteger('limit', true);
    await interaction.deferReply({ flags: 64 });
    if (limit === 0) {
      const rule = await ruleByName(interaction.guild, MENTION_RULE);
      if (!rule) return interaction.editReply({ embeds: [fail('Etiket limiti zaten kapalı.')] });
      await rule.delete(`${interaction.user.tag} kapattı`);
      return interaction.editReply({ embeds: [ok('Etiket limiti kapatıldı.')] });
    }
    await upsert(
      interaction.guild,
      MENTION_RULE,
      {
        triggerType: Trigger.MentionSpam,
        triggerMetadata: { mentionTotalLimit: limit },
        actions: actions(interaction.guild, [{ type: Action.Timeout, metadata: { durationSeconds: 300 } }]),
      },
      `${interaction.user.tag} ayarladı`,
    );
    return interaction.editReply({ embeds: [ok(`Tek mesajda **${limit}** üzeri etiket engellenecek ve kullanıcı 5 dakika susturulacak.`)] });
  },

  async 'kelime-ekle'(interaction) {
    const word = interaction.options.getString('kelime', true).trim().toLowerCase();
    const exact = interaction.options.getBoolean('tam_eslesme') ?? false;
    const entry = exact ? word : `*${word}*`;
    await interaction.deferReply({ flags: 64 });
    const existing = await ruleByName(interaction.guild, WORDS_RULE);
    const current = existing?.triggerMetadata.keywordFilter ?? [];
    if (current.includes(entry)) return interaction.editReply({ embeds: [fail('Bu kelime zaten listede.')] });
    if (current.length >= 1000) return interaction.editReply({ embeds: [fail('Liste dolu (en fazla 1000 kelime).')] });
    await upsert(interaction.guild, WORDS_RULE, { triggerType: Trigger.Keyword, triggerMetadata: { keywordFilter: [...current, entry] } }, `${interaction.user.tag} kelime ekledi`);
    return interaction.editReply({ embeds: [ok(`Yasaklı kelime listesine eklendi. ${ui.subtext(exact ? 'Tam eşleşme' : 'Kelimenin içinde geçmesi yeterli')}`)] });
  },

  async 'kelime-sil'(interaction) {
    const word = interaction.options.getString('kelime', true).trim().toLowerCase();
    await interaction.deferReply({ flags: 64 });
    const existing = await ruleByName(interaction.guild, WORDS_RULE);
    const current = existing?.triggerMetadata.keywordFilter ?? [];
    const next = current.filter((w) => w.replaceAll('*', '') !== word);
    if (next.length === current.length) return interaction.editReply({ embeds: [fail('Bu kelime listede yok.')] });
    if (next.length === 0) await existing.delete(`${interaction.user.tag} listeyi boşalttı`);
    else await existing.edit({ triggerMetadata: { keywordFilter: next }, reason: `${interaction.user.tag} kelime sildi` });
    return interaction.editReply({ embeds: [ok('Kelime listeden çıkarıldı.')] });
  },

  async durum(interaction) {
    await interaction.deferReply({ flags: 64 });
    const rules = (await interaction.guild.autoModerationRules.fetch()).filter((r) => r.name.startsWith(PREFIX));
    const find = (name) => rules.find((r) => r.name === PREFIX + name);
    const flag = (rule) => (rule?.enabled ? 'açık' : 'kapalı');
    const words = find(WORDS_RULE)?.triggerMetadata.keywordFilter ?? [];
    const mention = find(MENTION_RULE)?.triggerMetadata.mentionTotalLimit;
    return interaction.editReply({
      embeds: [
        ui.panel({
          category: 'Otomod',
          title: 'Koruma durumu',
          description: [
            `Küfür filtresi: ${flag(find(RULES.kufur.name))}`,
            `Spam filtresi: ${flag(find(RULES.spam.name))}`,
            `Davet bağlantısı engeli: ${flag(find(RULES.baglanti.name))}`,
            `Toplu etiket engeli: ${mention ? `${mention} etiket` : 'kapalı'}`,
            `Özel kelimeler: ${words.length ? `${words.length} kelime` : 'boş'}`,
          ].join('\n'),
        }),
      ],
    });
  },
};

module.exports = {
  category: 'Otomod',
  data: new SlashCommandBuilder()
    .setName('otomod')
    .setDescription('Otomatik koruma ve filtre ayarları')
    .setDefaultMemberPermissions(P.ManageGuild)
    .addSubcommand((s) => s.setName('kufur').setDescription('Küfür ve hakaret filtresi').addStringOption(stateOption))
    .addSubcommand((s) => s.setName('spam').setDescription('Spam mesaj filtresi').addStringOption(stateOption))
    .addSubcommand((s) => s.setName('baglanti').setDescription('Discord davet bağlantısı engeli').addStringOption(stateOption))
    .addSubcommand((s) =>
      s
        .setName('etiket-limiti')
        .setDescription('Tek mesajdaki etiket sayısını sınırla')
        .addIntegerOption((o) => o.setName('limit').setDescription('En fazla etiket sayısı (0 = kapat)').setRequired(true).setMinValue(0).setMaxValue(50)),
    )
    .addSubcommand((s) =>
      s
        .setName('kelime-ekle')
        .setDescription('Yasaklı kelime listesine ekle')
        .addStringOption((o) => o.setName('kelime').setDescription('Kelime').setRequired(true).setMaxLength(60))
        .addBooleanOption((o) => o.setName('tam_eslesme').setDescription('Sadece tam kelime eşleşsin (varsayılan: kelime içinde geçse de engelle)')),
    )
    .addSubcommand((s) =>
      s
        .setName('kelime-sil')
        .setDescription('Yasaklı kelime listesinden çıkar')
        .addStringOption((o) => o.setName('kelime').setDescription('Kelime').setRequired(true).setMaxLength(60)),
    )
    .addSubcommand((s) => s.setName('durum').setDescription('Tüm koruma ayarlarını göster')),

  async execute(interaction) {
    if (!interaction.guild.members.me.permissions.has(P.ManageGuild)) {
      return say(interaction, fail('Botun **Sunucuyu Yönet** yetkisi olmalı.'));
    }
    return handlers[interaction.options.getSubcommand()](interaction);
  },
};
