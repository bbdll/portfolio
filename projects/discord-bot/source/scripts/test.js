/**
 * `npm test`: testleri kullanıcının .env dosyasından bağımsız çalıştırır. .env'deki BRAND_STYLE, BRAND_COLOR gibi ayarlar
 * varsayılan değerleri deneyen testleri bozmasın diye dotenv var olmayan bir dosyaya yönlendirilir. Komut satırında
 * `VAR=değer` yazmak Windows'ta çalışmadığı için bu iş Node içinde yapılır.
 */
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const root = path.join(__dirname, '..');
const result = spawnSync(process.execPath, ['--test', 'tests/*.test.js'], {
  cwd: root,
  stdio: 'inherit',
  env: { ...process.env, DOTENV_CONFIG_PATH: path.join(root, 'tests', '.env.yok') },
});
process.exit(result.status ?? 1);
