const { AttachmentBuilder, PermissionFlagsBits: P, SlashCommandBuilder } = require('discord.js');
const store = require('../utils/store');
const ui = require('../utils/ui');
const { colors, economy: cfg } = require('../config');
const { fail, formatDuration, ok, randInt, say, shuffle, unix } = require('../utils/helpers');
const { account, checkBet, money } = require('../features/economy');
const roles = require('../features/roles');
const wishes = require('../features/stars');
const pager = require('../features/pager');
const cards = require('../utils/cards');

const MIN_BET = 10;
const MAX_BET = 100_000;
const betOption = (o) => o.setName('bahis').setDescription(`Bahis (${MIN_BET} - ${ui.num(MAX_BET)})`).setRequired(true).setMinValue(MIN_BET).setMaxValue(MAX_BET);

const WORK_LINES = [
  'Kafede garsonluk yaptın, iki bardak kırdın',
  'Logo yaptın, müşteri "biraz daha pop olsun" dedi',
  'Kargo dağıttın, yarısını komşuya bıraktın',
  'Turnuvada hakemlik yaptın, iki takım da sana sövdü',
  'Eski ekran kartını "az kullanılmış" diye okuttun',
  'Kuzenin bilgisayarına format attın',
  'Bütün gün staj yaptın, kimse adını öğrenmedi',
  'Bir sunucuda mod oldun, ilk defa maaş gördün',
];

/** Slot ve yazı tura sonuçlarının altındaki kısa yorumlar. */
const WIN_QUIPS = ['Ez.', 'Makine sana yattı.', 'Kral bırak artık, şansını zorlama.', 'W aldın.'];
const LOSE_QUIPS = ['L yedin.', 'Makine yine yedi parayı.', 'Bir dahakine kesin (değil).', 'Tilt olmadan kapat kanka.'];
const quip = (won) => ui.subtext(shuffle(won ? WIN_QUIPS : LOSE_QUIPS)[0]);

const SLOT = ['🍒', '🍋', '🔔', '⭐', '7️⃣', '💎'];
const SLOT_MULTIPLIER = { '💎': 10, '7️⃣': 7 };

const handlers = {
  async bakiye(interaction) {
    const user = interaction.options.getUser('kullanici') ?? interaction.user;
    if (user.bot) return say(interaction, fail('Botun cüzdanı yok kanka.'));
    const g = store.guild(interaction.guildId);
    const acc = account(g, user.id);
    if (g.settings.sush?.active) return interaction.reply({ embeds: [ui.panel({ title: user.displayName, description: `${ui.num(acc.balance)} Wishlet · ${acc.streak ?? 0} günlük seri`, color: 0xff9fbb })] });
    const richer = Object.values(g.economy).filter((a) => a.balance > acc.balance).length + 1;
    if (cards.available()) {
      await interaction.deferReply();
      const png = await cards.wallet({ name: user.displayName, avatarUrl: user.displayAvatarURL({ extension: 'png', size: 256 }), balance: acc.balance, position: richer, streak: acc.streak ?? 0 }).catch(() => null);
      if (png) return interaction.editReply({ files: [new AttachmentBuilder(png, { name: 'cuzdan.png', description: `${user.displayName} bakiyesi: ${acc.balance}` })] });
    }
    const send = interaction.deferred ? (p) => interaction.editReply(p) : (p) => interaction.reply(p);
    return send({
      embeds: [
        ui.panel({
          category: 'Ekonomi',
          title: user.displayName,
          thumbnail: user.displayAvatarURL(),
          color: colors.gold,
          description: `**${money(acc.balance, g)}**\n${ui.subtext(`Sunucu sıralaması #${richer}`)}`,
        }),
      ],
      allowedMentions: { parse: [] },
    });
  },

  async gunluk(interaction) {
    const g = store.guild(interaction.guildId);
    const acc = account(g, interaction.user.id);
    const wait = acc.lastDaily + cfg.dailyCooldownMs - Date.now();
    if (wait > 0) return say(interaction, fail(`Günlük ödülü aldın zaten. Kasa <t:${unix(Date.now() + wait)}:R> açılıyor, sabret.`));
    acc.streak = Date.now() - acc.lastDaily < 48 * 3_600_000 ? Math.min(acc.streak + 1, 10) : 1;
    const amount = cfg.dailyAmount + (acc.streak - 1) * 50;
    acc.balance += amount;
    acc.lastDaily = Date.now();
    store.save();
    return interaction.reply({
      embeds: [
        ui.panel({
          category: 'Ekonomi',
          title: 'Günlük ödül',
          color: colors.success,
          description: `**+${money(amount, g)}**\nBakiye: ${money(acc.balance, g)}\n${ui.subtext(`Seri: ${acc.streak} gün (her gün +50, en fazla 10 gün)`)}`,
        }),
      ],
    });
  },

  async calis(interaction) {
    const g = store.guild(interaction.guildId);
    const acc = account(g, interaction.user.id);
    const wait = acc.lastWork + cfg.workCooldownMs - Date.now();
    if (wait > 0) return say(interaction, fail(`Mesai bitti aga, ${formatDuration(wait)} sonra gel.`));
    const amount = randInt(80, 260);
    acc.balance += amount;
    acc.lastWork = Date.now();
    store.save();
    return interaction.reply({
      embeds: [ui.panel({ category: 'Ekonomi', title: 'Çalışma', color: colors.success, description: `${g.settings.sush?.active ? shuffle(['Pencereden düşen yıldızları topladın', 'Kaybolan bir mektubu sahibine ulaştırdın', 'Gece vardiyasında teleskobu tamir ettin'])[0] : shuffle(WORK_LINES)[0]} ve **${money(amount, g)}** kazandın.\nBakiye: ${money(acc.balance, g)}` })],
    });
  },

  async gonder(interaction) {
    const target = interaction.options.getUser('kullanici', true);
    const amount = interaction.options.getInteger('miktar', true);
    if (target.id === interaction.user.id) return say(interaction, fail('Kendine para atamazsın kanka, öyle zengin olunmuyor.'));
    if (target.bot) return say(interaction, fail('Bota para atma, harcayamıyor.'));
    const g = store.guild(interaction.guildId);
    const from = account(g, interaction.user.id);
    const problem = checkBet(from, amount, g);
    if (problem) return say(interaction, fail(problem));
    from.balance -= amount;
    account(g, target.id).balance += amount;
    store.save();
    return interaction.reply({ embeds: [ok(`${target} kişisine **${money(amount, g)}** gönderdin, hayırlı olsun.\nKalan: ${money(from.balance, g)}`)] });
  },

  async zenginler(interaction) {
    return pager.reply(interaction, 'eco');
  },

  async slot(interaction) {
    const bet = interaction.options.getInteger('bahis', true);
    const g = store.guild(interaction.guildId);
    const acc = account(g, interaction.user.id);
    const problem = checkBet(acc, bet, g);
    if (problem) return say(interaction, fail(problem));

    const reels = [0, 1, 2].map(() => SLOT[randInt(0, SLOT.length - 1)]);
    const counts = reels.reduce((m, s) => m.set(s, (m.get(s) ?? 0) + 1), new Map());
    const best = Math.max(...counts.values());
    let payout = 0;
    if (best === 3) payout = bet * (SLOT_MULTIPLIER[reels[0]] ?? 4);
    else if (best === 2) payout = Math.floor(bet * 1.5);
    acc.balance += payout - bet;
    store.save();

    const net = payout - bet;
    return interaction.reply({
      embeds: [
        ui.panel({
          category: 'Slot',
          color: net > 0 ? colors.success : colors.error,
          title: reels.join('   '),
          description: `${net > 0 ? `**+${money(net, g)}** kazandın.` : `**${money(bet, g)}** gitti.`}\n${quip(net > 0)}`,
          fields: [{ name: 'Bakiye', value: money(acc.balance, g) }],
        }),
      ],
    });
  },

  async yazitura(interaction) {
    const bet = interaction.options.getInteger('bahis', true);
    const pick = interaction.options.getString('secim', true);
    const g = store.guild(interaction.guildId);
    const acc = account(g, interaction.user.id);
    const problem = checkBet(acc, bet, g);
    if (problem) return say(interaction, fail(problem));

    const result = Math.random() < 0.5 ? 'yazi' : 'tura';
    const won = result === pick;
    const payout = won ? Math.floor(bet * 0.9) : -bet;
    acc.balance += payout;
    store.save();
    return interaction.reply({
      embeds: [
        ui.panel({
          category: 'Yazı Tura',
          color: won ? colors.success : colors.error,
          title: result === 'yazi' ? 'Yazı' : 'Tura',
          description: `${won ? `Bildin. **+${money(payout, g)}**` : `Bilemedin. **-${money(bet, g)}**`}\n${quip(won)}`,
          fields: [{ name: 'Bakiye', value: money(acc.balance, g) }],
        }),
      ],
    });
  },
};

const buying = new Set();
const market = {
  async liste(interaction) {
    const g = store.guild(interaction.guildId);
    if (g.settings.sush?.active) {
      const panel = wishes.shop(g);
      if (g.shop.length) panel.embeds.push(ui.panel({ title: 'Diğer roller · /market al', description: g.shop.map(item => `${item.name} · ${money(item.price, g)}`).join('\n') }));
      return interaction.reply(panel);
    }
    const body = g.shop.length
      ? g.shop.map((item) => `**${item.name}**  <@&${item.roleId}>\n${ui.subtext(`${money(item.price, g)}`)}`).join('\n\n')
      : 'Market bomboş, yetkililer daha bir şey koymamış.';
    return interaction.reply({ embeds: [ui.panel({ category: 'Market', title: 'Rol marketi', description: body, color: colors.gold, footerText: 'Satın almak için /market al' })] });
  },

  async al(interaction) {
    const g = store.guild(interaction.guildId);
    const name = interaction.options.getString('urun', true);
    const item = g.shop.find((i) => i.name.toLowerCase() === name.toLowerCase());
    if (!item && g.settings.sush?.active) {
      const id = wishes.stars.findIndex(star => star.name.toLocaleLowerCase('tr') === name.trim().toLocaleLowerCase('tr'));
      if (id >= 0) return wishes.preview(interaction, id);
    }
    if (!item) return say(interaction, fail('Bu isimde bir ürün bulunamadı.'));
    const role = interaction.guild.roles.cache.get(item.roleId);
    const problem = roles.roleProblem(interaction.guild, role);
    if (problem) return say(interaction, fail(`Bu ürün şu an satın alınamıyor: ${problem}`));
    if (interaction.member.roles.cache.has(role.id)) return say(interaction, fail('Bu rol zaten sende, ikinciyi alıp ne yapacan.'));
    const acc = account(g, interaction.user.id);
    const bal = checkBet(acc, item.price, g);
    if (bal) return say(interaction, fail(bal));
    const key = `${interaction.guildId}:${interaction.user.id}:${role.id}`;
    if (buying.has(key)) return say(interaction, fail('Önceki siparişin sürüyor.'));
    buying.add(key);
    acc.balance -= item.price;
    try {
      await interaction.member.roles.add(role, 'Market satın alımı');
    } catch (err) {
      acc.balance += item.price;
      throw err;
    } finally {
      buying.delete(key);
      store.save();
    }
    return interaction.reply({ embeds: [ok(`**${item.name}** senin oldu, ${role} rolü verildi.\nKalan bakiye: ${money(acc.balance, g)}`)] });
  },

  async ekle(interaction) {
    if (!interaction.memberPermissions.has(P.ManageGuild)) return say(interaction, fail('Bu komut için **Sunucuyu Yönet** yetkisi gerekiyor.'));
    const g = store.guild(interaction.guildId);
    const name = interaction.options.getString('isim', true).trim();
    const role = interaction.options.getRole('rol', true);
    const problem = roles.roleProblem(interaction.guild, role);
    if (problem) return say(interaction, fail(`${role}: ${problem}`));
    if (g.shop.some((i) => i.name.toLowerCase() === name.toLowerCase())) return say(interaction, fail('Bu isimde bir ürün zaten var.'));
    if (g.shop.length >= 25) return say(interaction, fail('Markete en fazla 25 ürün eklenebilir.'));
    g.shop.push({ id: Date.now().toString(36), name, roleId: role.id, price: interaction.options.getInteger('fiyat', true) });
    store.save();
    return say(interaction, ok(`**${name}** markete eklendi.`));
  },

  async sil(interaction) {
    if (!interaction.memberPermissions.has(P.ManageGuild)) return say(interaction, fail('Bu komut için **Sunucuyu Yönet** yetkisi gerekiyor.'));
    const g = store.guild(interaction.guildId);
    const name = interaction.options.getString('urun', true).toLowerCase();
    const before = g.shop.length;
    g.shop = g.shop.filter((i) => i.name.toLowerCase() !== name);
    if (g.shop.length === before) return say(interaction, fail('Bu isimde bir ürün bulunamadı.'));
    store.save();
    return say(interaction, ok('Ürün marketten kaldırıldı.'));
  },
};

const admin = {
  async ver(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    const amount = interaction.options.getInteger('miktar', true);
    const g = store.guild(interaction.guildId);
    const acc = account(g, user.id);
    acc.balance += amount;
    store.save();
    return say(interaction, ok(`${user} kullanıcısına **${money(amount, g)}** eklendi. Yeni bakiye: ${money(acc.balance, g)}`));
  },
  async al(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    const amount = interaction.options.getInteger('miktar', true);
    const g = store.guild(interaction.guildId);
    const acc = account(g, user.id);
    acc.balance = Math.max(0, acc.balance - amount);
    store.save();
    return say(interaction, ok(`${user} kullanıcısından **${money(amount, g)}** alındı. Yeni bakiye: ${money(acc.balance, g)}`));
  },
  async sifirla(interaction) {
    const user = interaction.options.getUser('kullanici', true);
    delete store.guild(interaction.guildId).economy[user.id];
    store.save();
    return say(interaction, ok(`${user} kullanıcısının ekonomi verisi sıfırlandı.`));
  },
};

const simple = (name, description) => new SlashCommandBuilder().setName(name).setDescription(description);

const productAutocomplete = async (interaction) => {
  const focused = interaction.options.getFocused().toLocaleLowerCase('tr');
  const g = store.guild(interaction.guildId);
  const colors = g.settings.sush?.active && interaction.options.getSubcommand() === 'al'
    ? wishes.choices.map(c => wishes.stars[c.value]).filter(star => !g.shop.some(item => item.name.toLowerCase() === star.name.toLowerCase())) : [];
  const items = [...g.shop, ...colors].filter(i => i.name.toLocaleLowerCase('tr').includes(focused)).slice(0, 25);
  await interaction.respond(items.map((i) => ({ name: `${i.name} (${ui.num(i.price)})`.slice(0, 100), value: i.name })));
};

module.exports = [
  {
    category: 'Ekonomi',
    data: simple('bakiye', 'Bakiyenizi gösterir').addUserOption((o) => o.setName('kullanici').setDescription('Kimin bakiyesi? (varsayılan: siz)')),
    execute: handlers.bakiye,
  },
  { category: 'Ekonomi', data: simple('gunluk', 'Günlük ödülünüzü alın'), execute: handlers.gunluk },
  { category: 'Ekonomi', data: simple('calis', 'Çalışarak para kazanın'), execute: handlers.calis },
  {
    category: 'Ekonomi',
    data: simple('gonder', 'Başka bir kullanıcıya para gönderin')
      .addUserOption((o) => o.setName('kullanici').setDescription('Alıcı').setRequired(true))
      .addIntegerOption((o) => o.setName('miktar').setDescription('Miktar').setRequired(true).setMinValue(1)),
    execute: handlers.gonder,
  },
  { category: 'Ekonomi', data: simple('zenginler', 'En zengin 10 kullanıcı'), execute: handlers.zenginler },
  { category: 'Ekonomi', data: simple('slot', 'Slot makinesi').addIntegerOption(betOption), execute: handlers.slot },
  {
    category: 'Ekonomi',
    data: simple('yazitura', 'Yazı tura bahsi')
      .addIntegerOption(betOption)
      .addStringOption((o) => o.setName('secim').setDescription('Tahmininiz').setRequired(true).addChoices({ name: 'Yazı', value: 'yazi' }, { name: 'Tura', value: 'tura' })),
    execute: handlers.yazitura,
  },
  {
    category: 'Ekonomi',
    data: simple('market', 'Rol marketi')
      .addSubcommand((s) => s.setName('liste').setDescription('Marketteki ürünleri göster'))
      .addSubcommand((s) => s.setName('al').setDescription('Ürün satın al').addStringOption((o) => o.setName('urun').setDescription('Ürün adı').setRequired(true).setAutocomplete(true)))
      .addSubcommand((s) =>
        s
          .setName('ekle')
          .setDescription('[Yetkili] Markete rol ekle')
          .addStringOption((o) => o.setName('isim').setDescription('Ürün adı').setRequired(true).setMaxLength(50))
          .addRoleOption((o) => o.setName('rol').setDescription('Satılacak rol').setRequired(true))
          .addIntegerOption((o) => o.setName('fiyat').setDescription('Fiyat').setRequired(true).setMinValue(1)),
      )
      .addSubcommand((s) => s.setName('sil').setDescription('[Yetkili] Marketten ürün kaldır').addStringOption((o) => o.setName('urun').setDescription('Ürün adı').setRequired(true).setAutocomplete(true))),
    execute: (interaction) => market[interaction.options.getSubcommand()](interaction),
    autocomplete: productAutocomplete,
  },
  {
    category: 'Ekonomi',
    data: simple('ekonomi', 'Ekonomi yönetimi')
      .setDefaultMemberPermissions(P.ManageGuild)
      .addSubcommand((s) =>
        s
          .setName('ver')
          .setDescription('Kullanıcıya para ekle')
          .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))
          .addIntegerOption((o) => o.setName('miktar').setDescription('Miktar').setRequired(true).setMinValue(1)),
      )
      .addSubcommand((s) =>
        s
          .setName('al')
          .setDescription('Kullanıcıdan para al')
          .addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))
          .addIntegerOption((o) => o.setName('miktar').setDescription('Miktar').setRequired(true).setMinValue(1)),
      )
      .addSubcommand((s) => s.setName('sifirla').setDescription('Kullanıcının ekonomi verisini sıfırla').addUserOption((o) => o.setName('kullanici').setDescription('Kullanıcı').setRequired(true))),
    execute: (interaction) => admin[interaction.options.getSubcommand()](interaction),
  },
];
