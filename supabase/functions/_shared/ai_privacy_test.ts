import test from 'node:test';
import assert from 'node:assert/strict';
import { redactPersonalText, ownerTopics, createPersonAliases } from './ai_privacy.ts';

test('filters synthetic identifiers and known names', () => {
  const input = 'Örnek Kişi - test@example.invalid, +90 555 123 45 67, 12345678901, TR00 0000 0000 0000 0000 0000 00, https://example.invalid/private, sb_secret_dummy';
  const output = redactPersonalText(input, ['Örnek Kişi']);
  for (const value of ['Örnek Kişi','test@example.invalid','555 123 45 67','12345678901','TR00','example.invalid','sb_secret_dummy']) {
    assert.equal(output.includes(value), false);
  }
  assert.ok(output.includes('[PERSON]'));
});
test('does not send arbitrary owner text', () => {
  const result = ownerTopics('Ad Soyad: Örnek Kişi; vardiya ve randevu; test@example.invalid');
  assert.equal(result,'PT appointment counts; staff shift coverage and availability');
  assert.equal(ownerTopics('random private text'), 'general operational summary');
});
test('aliases are consistent inside a request', () => {
  const alias = createPersonAliases();
  assert.equal(alias('Örnek Kişi'), 'Personel 1');
  assert.equal(alias('ÖRNEK KİŞİ'), 'Personel 1');
  assert.equal(alias('Başka Kişi'), 'Personel 2');
  assert.equal(alias(null), 'Unassigned');
});
test('ordinary exercise details remain usable', () => {
  assert.equal(redactPersonalText('3 set 12 tekrar, 20 kg'), '3 set 12 tekrar, 20 kg');
});

test('known Turkish names are masked across I variants', () => {
  assert.equal(redactPersonalText('ÖRNEK KİŞİ', ['Örnek Kişi']), '[PERSON]');
});
