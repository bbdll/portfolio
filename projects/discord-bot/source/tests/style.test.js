/**
 * Embed üslubu: sade ve doğal. Etiketli durum mesajı, bot imzalı alt bilgi, şablon gibi "**Etiket**  değer" listeleri yok.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const ui = require('../src/utils/ui');

const walk = (dir) =>
  fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(dir, e.name)) : e.name.endsWith('.js') ? [path.join(dir, e.name)] : []));
const SRC = path.join(__dirname, '..', 'src');
const sources = walk(SRC).map((file) => ({ file: path.relative(SRC, file), code: fs.readFileSync(file, 'utf8') }));

test('durum mesajları etiketsiz, tek cümlelik düz embed', () => {
  for (const make of [ui.ok, ui.fail, ui.warn, ui.info]) {
    const json = make('Ahmet susturuldu.').toJSON();
    assert.equal(json.description, 'Ahmet susturuldu.');
    assert.equal(json.author, undefined, 'üstte "Başarılı / Hata" gibi etiket olmamalı');
    assert.equal(json.footer, undefined);
    assert.equal(json.title, undefined);
  }
});

test('panel: alt bilgi yalnızca verilirse, kategori etiketi yalnızca başlık yoksa görünür', () => {
  const plain = ui.panel({ title: 'Başlık', description: 'metin', category: 'Kategori' }).toJSON();
  assert.equal(plain.footer, undefined, 'bot imzalı varsayılan alt bilgi olmamalı');
  assert.equal(plain.author, undefined, 'başlık varken kategori etiketi gösterilmemeli');

  const labelled = ui.panel({ category: 'Mesaj silindi', description: 'içerik' }).toJSON();
  assert.equal(labelled.author.name, 'Mesaj silindi', 'başlıksız embed\'de kategori başlık görevi görür');

  const meaningful = ui.panel({ title: 'T', description: 'd', footerText: 'Case #4' }).toJSON();
  assert.equal(meaningful.footer.text, 'Case #4');
});

test('kodda şablon üslubu kalıntısı yok', () => {
  for (const { file, code } of sources) {
    assert.doesNotMatch(code, /noFooter/, `${file}: eski noFooter parametresi kalmış`);
    assert.doesNotMatch(code, /['"`]Başarılı['"`]|İşlem yapılamadı/, `${file}: etiketli durum metni kalmış`);
    const labelList = code.match(/\*\*[A-Za-zÇĞİÖŞÜçğıöşü0-9 /]+\*\*  [^\s]/g);
    assert.equal(labelList, null, `${file}: "**Etiket**  değer" kalıbı kalmış: ${labelList?.[0]}`);
  }
});
