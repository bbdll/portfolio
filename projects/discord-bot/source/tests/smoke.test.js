const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { AuditLogEvent, AutoModerationActionType, AutoModerationRuleKeywordPresetType, AutoModerationRuleTriggerType, Collection, Events } = require('discord.js');

const { commandBody, loadCommands } = require('../src/handler');

const SRC = path.join(__dirname, '..', 'src');

test('tüm komutlar yükleniyor ve geçerli JSON üretiyor', () => {
  const commands = loadCommands(new Collection());
  assert.ok(commands.size > 0);
  assert.ok(commands.size <= 100, 'global komut limiti (100) aşılmış');
  for (const cmd of commands.values()) {
    const json = cmd.data.toJSON();
    assert.match(json.name, /^[\p{Ll}\p{N}_-]{1,32}$/u, `${json.name}: geçersiz komut adı`);
    assert.ok(json.description.length > 0 && json.description.length <= 100, `${json.name}: açıklama 1-100 karakter olmalı`);
    assert.ok(cmd.category, `${json.name}: category eksik`);
    assert.equal(typeof cmd.execute, 'function');
  }
});

test('guild kaydında contexts alanı çıkarılır, global kayıtta DM komutları BotDM bağlamı taşır', () => {
  const commands = loadCommands(new Collection());
  const guildBody = commandBody(commands, true);
  assert.ok(guildBody.every((c) => c.contexts === undefined && c.integration_types === undefined));
  const globalBody = commandBody(commands, false);
  const sohbet = globalBody.find((c) => c.name === 'sohbet');
  assert.deepEqual(sohbet.contexts.sort(), [0, 1], 'sohbet hem sunucuda (0) hem özel mesajda (1) çalışmalı');
  const ban = globalBody.find((c) => c.name === 'ban');
  assert.deepEqual(ban.contexts, [0], 'diğer komutlar yalnızca sunucuda');
  assert.ok(globalBody.length <= 100);
});

test('slash komut şemaları Discord API kurallarına uyuyor', () => {
  const commands = loadCommands(new Collection());
  const SUB = 1;
  const GROUP = 2;
  const checkOptions = (path, options = []) => {
    assert.ok(options.length <= 25, `${path}: en fazla 25 seçenek`);
    let seenOptional = false;
    for (const o of options) {
      if (o.type === SUB || o.type === GROUP) {
        checkOptions(`${path} ${o.name}`, o.options);
        continue;
      }
      assert.match(o.name, /^[\p{Ll}\p{N}_-]{1,32}$/u, `${path}: geçersiz seçenek adı "${o.name}"`);
      assert.ok(o.description.length >= 1 && o.description.length <= 100, `${path} ${o.name}: açıklama 1-100 karakter olmalı`);
      if (o.required) assert.ok(!seenOptional, `${path}: zorunlu "${o.name}" seçeneği isteğe bağlılardan önce gelmeli`);
      else seenOptional = true;
      if (o.choices) assert.ok(o.choices.length <= 25, `${path} ${o.name}: en fazla 25 seçenek (choices)`);
    }
  };
  for (const cmd of commands.values()) {
    const json = cmd.data.toJSON();
    checkOptions(`/${json.name}`, json.options);
  }
});

test('olay dosyaları geçerli discord.js olaylarına bağlı', () => {
  const valid = new Set(Object.values(Events));
  for (const file of fs.readdirSync(path.join(SRC, 'events'))) {
    for (const event of [].concat(require(path.join(SRC, 'events', file)))) {
      assert.ok(valid.has(event.name), `${file}: bilinmeyen olay "${event.name}"`);
      assert.equal(typeof event.execute, 'function');
    }
  }
});

test('özelliklerin customId önekleri benzersiz', () => {
  const prefixes = require('../src/features').map((f) => f.prefix);
  assert.equal(new Set(prefixes).size, prefixes.length);
  assert.ok(prefixes.every((p) => /^[a-z]$/.test(p)));
});

test('guard ve otomod için kullanılan enum değerleri mevcut', () => {
  for (const key of ['ChannelCreate', 'ChannelDelete', 'RoleCreate', 'RoleDelete', 'RoleUpdate', 'BotAdd', 'MemberBanAdd', 'MemberKick', 'WebhookCreate', 'MemberRoleUpdate', 'GuildUpdate']) {
    assert.notEqual(AuditLogEvent[key], undefined, `AuditLogEvent.${key} yok`);
  }
  for (const key of ['BlockMessage', 'SendAlertMessage', 'Timeout']) assert.notEqual(AutoModerationActionType[key], undefined, key);
  for (const key of ['Keyword', 'Spam', 'KeywordPreset', 'MentionSpam']) assert.notEqual(AutoModerationRuleTriggerType[key], undefined, key);
  for (const key of ['Profanity', 'Slurs']) assert.notEqual(AutoModerationRuleKeywordPresetType[key], undefined, key);
});

test('embed ve buton metinleri Discord limitlerini aşmıyor (yardım menüsü)', () => {
  const commands = loadCommands(new Collection());
  const help = require('../src/features/help');
  const fake = { commands, user: { displayName: 'Bot', displayAvatarURL: () => 'https://example.com/a.png' } };
  const payload = help.homePayload(fake);
  assert.ok(payload.embeds[0].data.description.length < 4096);
  const options = payload.components[0].components[0].options;
  assert.ok(options.length <= 25);
});
