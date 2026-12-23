/** `npm run preview`: tüm görselleri örnek verilerle preview/ klasörüne çizer (görünümü hızlıca kontrol etmek için). */
const fs = require('node:fs');
const path = require('node:path');
const cards = require('../src/utils/cards');

if (!cards.available()) {
  console.error('Görsel motor (canvas) yüklenemedi.');
  process.exit(1);
}

const { createCanvas } = require('@napi-rs/canvas');

/** Örnek "profil fotoğrafı": gradyanlı arka plan, omuz ve baş silüeti (noktalama/dithering'in nasıl göründüğünü görmek için). */
function sampleAvatar(seed = 0) {
  const c = createCanvas(128, 128);
  const x = c.getContext('2d');
  const bg = x.createLinearGradient(0, 0, 128, 128);
  bg.addColorStop(0, `hsl(${seed * 70}, 50%, 78%)`);
  bg.addColorStop(1, `hsl(${seed * 70 + 40}, 60%, 30%)`);
  x.fillStyle = bg;
  x.fillRect(0, 0, 128, 128);
  x.fillStyle = `hsl(${seed * 70 + 200}, 30%, 22%)`;
  x.beginPath();
  x.ellipse(64, 132, 52, 38, 0, 0, Math.PI * 2);
  x.fill();
  x.fillStyle = `hsl(25, 45%, ${58 + seed * 3}%)`;
  x.beginPath();
  x.ellipse(64, 58, 24, 29, 0, 0, Math.PI * 2);
  x.fill();
  x.fillStyle = `hsl(${seed * 40}, 30%, 14%)`;
  x.beginPath();
  x.ellipse(64, 40, 28, 20, 0, Math.PI, Math.PI * 2);
  x.fill();
  return `data:image/png;base64,${c.toBuffer('image/png').toString('base64')}`;
}
const AV = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(sampleAvatar);

const dir = path.join(__dirname, '..', 'preview', process.env.PREVIEW_DIR ?? ''); // PREVIEW_DIR=webcore: preview/webcore/
fs.mkdirSync(dir, { recursive: true });
const save = (name, buf) => {
  const file = cards.fileName(name, buf);
  for (const ext of ['png', 'gif']) fs.rmSync(path.join(dir, `${name}.${ext}`), { force: true }); // eski uzantılı kopya kalmasın
  fs.writeFileSync(path.join(dir, file), buf);
  console.log(`${path.relative(path.join(__dirname, '..'), path.join(dir, file))} (${Math.round(buf.length / 1024)} KB)`);
};

const side = (names, delta) =>
  names.map((name, i) => ({ name, avatarUrl: AV[(i + (delta < 0 ? 5 : 0)) % 10], elo: 1000 + i * 24, delta, role: ['Top', 'Jungle', 'Mid', 'ADC', 'Support'][i] }));
const A = ['Yiğit', 'Çağrı', 'Berkay', 'Zeynep', 'Ömer'];
const B = ['Ayşe', 'İlker', 'Mehmet Ali', 'Selin', 'Doruk'];

(async () => {
  save('01-rank', await cards.rank({ name: 'Yiğit Şahin', avatarUrl: AV[0], level: 12, xp: 1240, need: 2300, position: 3, totalXp: 18420, messages: 1834, voiceMin: 922 }));
  save(
    '02-profile',
    await cards.profile({
      name: 'Yiğit Şahin',
      avatarUrl: AV[0],
      games: [
        { name: 'Valorant', tier: { name: 'Diamond', level: 5 }, elo: 1342, wins: 31, losses: 18, form: ['W', 'W', 'L', 'W', 'L'] },
        { name: 'LoL', tier: { name: 'Gold', level: 3 }, elo: 1048, wins: 9, losses: 8, form: ['L', 'W', 'L'] },
        { name: 'General', tier: { name: 'Legend', level: 6 }, elo: 1512, wins: 12, losses: 2, form: [] },
      ],
    }),
  );
  const rows = ['Yiğit Şahin', 'Çağrı Öztürk', 'Berkay', 'Zeynep Ak', 'Ömer Faruk Kaya', 'Ayşe', 'İlker', 'Mehmet Ali Çelik'].map((name, i) => ({
    rank: i + 1,
    name,
    avatarUrl: AV[i % 10],
    main: (1500 - i * 37).toLocaleString('tr-TR'),
    unit: 'ELO',
    sub: `Diamond • ${20 - i}W ${i + 3}L`,
  }));
  save('03-leaderboard', await cards.leaderboard({ category: '5v5', title: 'Valorant Leaderboard', rows, page: 1, pages: 3 }));
  save('04-match-started', await cards.matchResult({ phase: 'start', category: 'Match Started', title: 'LoL 5v5  •  #14', subtitle: 'ELO Balanced', teams: { A: side(A, 0), B: side(B, 0) } }));
  save('05-match-result', await cards.matchResult({ category: 'Match Result', title: 'Valorant 5v5  •  #12', subtitle: 'Ascent  •  Attack: Team A   Defense: Team B', winner: 'A', teams: { A: side(A, 16), B: side(B, -16) } }));
  save('06-level-up', await cards.levelUp({ name: 'Çağrı Öztürk', avatarUrl: AV[1], level: 13, reward: 'Aktif Üye' }));
  save('07-wallet', await cards.wallet({ name: 'Yiğit Şahin', avatarUrl: AV[0], balance: 24850, position: 2, streak: 6 }));
  save('08-welcome', await cards.welcome({ name: 'Çağrı Öztürk', avatarUrl: AV[1], server: 'Gece Lobisi', count: 1284 }));
  save('09-companion', await cards.companionCard({ name: 'Luna', style: 'Mesafeli ve flörtöz', stage: 'Tanıdık', closeness: 64, from: 25, to: 100, streak: 4, days: 9, messages: 212, hasNotes: true }));
  save('10-banner-5v5', cards.banner({ category: '5v5', title: 'Match Center', subtitle: 'Valorant, LoL and general lobbies. One click to start.', split: true }));
  save('11-banner-ticket', cards.banner({ category: 'Destek', title: 'Destek Talebi', subtitle: 'Yetkililerle özel olarak görüşün.', locale: 'tr-TR' }));
  save('12-bot-avatar', cards.logo(512));
  save('13-bot-banner', cards.brandBanner({ name: 'Lobi', tagline: '5v5  •  Özel Odalar  •  Koruma  •  Sohbet' }));
})();
