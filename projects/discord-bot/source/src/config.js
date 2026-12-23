require('dotenv').config({ quiet: true });

const hexOf = (value) => (/^#[0-9a-f]{6}$/i.test(value ?? '') ? value.toLowerCase() : null);
const aiProvider = process.env.AI_PROVIDER || (process.env.OPENAI_API_KEY ? 'openai' : 'anthropic');

/**
 * Embed yan şeridi. Varsayılan: tam siyah (EMBED_COLOR=#rrggbb ile başka renk, EMBED_COLOR=auto ile durum renkleri).
 * Not: Discord rengi 0 ("#000000") "renk yok" sayıp gri şerit çizdiği için gerçek siyah 0x010101 olarak verilir.
 */
function embedColors() {
  const keys = ['main', 'accent', 'success', 'error', 'warn', 'blue', 'red', 'gold'];
  const raw = (process.env.EMBED_COLOR ?? '').trim();
  if (raw.toLowerCase() === 'auto') {
    return { main: 0x2b2d31, accent: 0x2b2d31, success: 0x3ba55d, error: 0xed4245, warn: 0xfaa61a, blue: 0x4f8cff, red: 0xff5a5f, gold: 0xd4af37 };
  }
  const chosen = hexOf(raw);
  const value = chosen ? parseInt(chosen.slice(1), 16) || 0x010101 : 0x010101;
  return Object.fromEntries(keys.map((k) => [k, value]));
}

module.exports = {
  token: process.env.DISCORD_TOKEN,
  guildId: process.env.GUILD_ID || null,

  colors: embedColors(),

  // Bot profil görselleri: profil fotoğrafı/banner'ı yoksa açılışta otomatik üretilip ayarlanır (AUTO_BRAND=false ile kapatılır).
  brand: {
    // Görsellerdeki tek vurgu rengi (#rrggbb). Varsayılan beyaz: tam siyah zemin üzerinde siyah-beyaz görünüm.
    // Tüm kartlar, bannerlar ve logo bu renkten türetilir.
    color: hexOf(process.env.BRAND_COLOR) ?? '#ffffff',
    // Görsel stili: 'ascii' (renkli ASCII; varsayılan), 'webcore' (2000'ler interneti), 'eboy', 'minimal', 'arcade', 'western', 'flat' ya da 'soft'.
    style: ['soft', 'flat', 'arcade', 'western', 'eboy', 'minimal', 'ascii', 'webcore'].includes(process.env.BRAND_STYLE) ? process.env.BRAND_STYLE : 'ascii',
    // Görsel zemin rengi (#rrggbb). Varsayılan tam siyah.
    background: hexOf(process.env.BRAND_BG) ?? '#000000',
    auto: process.env.AUTO_BRAND !== 'false',
    // Hoş geldin ve level up kartları animasyonlu GIF (ASCII portre belirir / parlar). BRAND_ANIMATED=false: statik PNG.
    animated: process.env.BRAND_ANIMATED !== 'false',
    tagline: process.env.BRAND_TAGLINE || '5v5  •  Özel Odalar  •  Koruma  •  Sohbet',
  },

  match: {
    defaultElo: 1000,
    kFactor: 32,
    lobbyTimeoutMs: 2 * 60 * 60 * 1000,
    playingTimeoutMs: 6 * 60 * 60 * 1000,
    channelDeleteDelayMs: 15 * 1000,
    maxActiveMatches: 10,
    // Oyun başına gerçek rank merdiveni. ELO'ya göre kademe belirlenir (başlangıç ELO'su 1000 = Silver).
    // divisions: kademe içi basamak sayısı (LoL: IV-I, Valorant: 1-3; 0 = basamaksız). aliases: eski rol eşlemesi anahtarları.
    ladders: {
      lol: [
        { name: 'Iron', min: 0, color: 0x6b625d, divisions: 4 },
        { name: 'Bronze', min: 600, color: 0x8c513a, divisions: 4, aliases: ['Bronz'] },
        { name: 'Silver', min: 800, color: 0x80989d, divisions: 4, aliases: ['Gümüş'] },
        { name: 'Gold', min: 1050, color: 0xcd8837, divisions: 4, aliases: ['Altın'] },
        { name: 'Platinum', min: 1200, color: 0x4e9996, divisions: 4, aliases: ['Platin'] },
        { name: 'Emerald', min: 1350, color: 0x0ace83, divisions: 4 },
        { name: 'Diamond', min: 1500, color: 0x576bce, divisions: 4, aliases: ['Elmas'] },
        { name: 'Master', min: 1700, color: 0x9d48e0, divisions: 0 },
        { name: 'Grandmaster', min: 1900, color: 0xef4f4f, divisions: 0 },
        { name: 'Challenger', min: 2100, color: 0xf4c874, divisions: 0, aliases: ['Legend', 'Efsane'] },
      ],
      valorant: [
        { name: 'Iron', min: 0, color: 0x4f4a49, divisions: 3 },
        { name: 'Bronze', min: 650, color: 0xa5855d, divisions: 3, aliases: ['Bronz'] },
        { name: 'Silver', min: 850, color: 0xc4c9cc, divisions: 3, aliases: ['Gümüş'] },
        { name: 'Gold', min: 1050, color: 0xecc34b, divisions: 3, aliases: ['Altın'] },
        { name: 'Platinum', min: 1200, color: 0x59bcc9, divisions: 3, aliases: ['Platin'] },
        { name: 'Diamond', min: 1350, color: 0xb489c4, divisions: 3, aliases: ['Elmas'] },
        { name: 'Ascendant', min: 1500, color: 0x1ba865, divisions: 3 },
        { name: 'Immortal', min: 1700, color: 0xbb3e57, divisions: 3 },
        { name: 'Radiant', min: 1950, color: 0xf6e5a0, divisions: 0, aliases: ['Legend', 'Efsane'] },
      ],
      // Genel (belirli bir oyuna bağlı olmayan) maçlar için sade kademeler
      genel: [
        { name: 'Bronze', min: 0, color: 0xcd7f32, aliases: ['Bronz'] },
        { name: 'Silver', min: 850, color: 0xc0c0c0, aliases: ['Gümüş'] },
        { name: 'Gold', min: 1000, color: 0xffd700, aliases: ['Altın'] },
        { name: 'Platinum', min: 1150, color: 0x4fd1c5, aliases: ['Platin'] },
        { name: 'Diamond', min: 1300, color: 0x4f8cff, aliases: ['Elmas'] },
        { name: 'Legend', min: 1450, color: 0xff5a5f, aliases: ['Efsane'] },
      ],
    },
    // Valorant harita havuzu (ban/pick bu listeden yapılır). Rotasyon değişince burayı güncelle.
    valorantMaps: ['Abyss', 'Ascent', 'Bind', 'Haven', 'Lotus', 'Split', 'Sunset'],
  },

  // Sohbet sağlayıcısı. Seçilen sağlayıcının anahtarı yoksa özellik kapalı kalır.
  ai: {
    provider: aiProvider,
    apiKey: (aiProvider === 'openai' ? process.env.OPENAI_API_KEY : aiProvider === 'anthropic' ? process.env.ANTHROPIC_API_KEY : null) || null,
    model: process.env.AI_MODEL || (aiProvider === 'openai' ? 'gpt-5.4-mini' : 'claude-opus-5-5'),
    reasoningEffort: process.env.AI_REASONING_EFFORT || 'none',
    dailyLimit: Number(process.env.AI_DAILY_LIMIT) || 40,
    cooldownMs: 2500,
    maxTokens: 2048,
    historyKeep: 20, // modele gönderilen son mesaj sayısı
    summarizeAt: 30, // geçmiş bu kadar olunca eskileri nota çevir
    summarizeChunk: 16,
    maxInputChars: 1500,
    // İnsan gibi yazma hissi: okuma gecikmesi ve mesaj baloncukları arası bekleme
    readDelayMs: [700, 1800],
    bubbleBaseMs: 500,
    bubblePerCharMs: 14,
    bubbleMaxMs: 1800,
    // Yakınlık puanı
    closenessPerMessage: 1,
    closenessDailyCap: 25,
    streakBonus: 3,
    // Kendiliğinden mesaj (kullanıcı açarsa): saat aralığı (Türkiye), en az/en çok sessizlik, üst üste cevapsız sınırı
    proactive: { startHour: 10, endHour: 22, minIdleMs: 5 * 3_600_000, maxIdleMs: 3 * 86_400_000, maxUnanswered: 2, tickChance: 1 / 6 },
  },

  economy: {
    currency: '🪙',
    dailyAmount: 500,
    dailyCooldownMs: 22 * 60 * 60 * 1000,
    workCooldownMs: 60 * 60 * 1000,
    startBalance: 100,
  },

  levels: {
    xpMin: 15,
    xpMax: 25,
    cooldownMs: 60 * 1000,
  },
};
