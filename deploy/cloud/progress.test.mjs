import assert from 'node:assert/strict';
import test from 'node:test';
import { parseProgress, sameProgress } from './progress.js';

const partida = {
  version: 1,
  section: 1,
  checkpoints: { 1: [89, 120] },
  mechanisms: { 1: { sil: true } },
  completed: [0],
  flags: { STORY_01: true },
  records: {},
};

test('acepta partidas válidas, incluida una aventura recién reiniciada', () => {
  assert.deepEqual(parseProgress(JSON.stringify(partida)), partida);
  assert.equal(parseProgress(JSON.stringify({ ...partida, section: -1 })).section, -1);
});

test('rechaza una sección o una estructura incompatible', () => {
  const { records, ...incomplete } = partida;
  assert.equal(parseProgress(JSON.stringify(incomplete)), null);
  assert.equal(parseProgress(JSON.stringify({ ...partida, section: 12 })), null);
  assert.equal(parseProgress(JSON.stringify({ ...partida, checkpoints: { 1: [89, null] } })), null);
  assert.equal(parseProgress(JSON.stringify({ ...partida, mechanisms: { 1: { sil: 'yes' } } })), null);
  assert.equal(parseProgress(JSON.stringify({ ...partida, flags: Object.fromEntries(
    Array.from({ length: 250 }, (_, index) => [index + 'á'.repeat(150), true]),
  ) })), null);
});

test('compara revisiones sin depender del orden de las claves de PostgreSQL', () => {
  const reordered = Object.fromEntries(Object.entries(partida).reverse());
  assert.equal(sameProgress(partida, reordered), true);
  assert.equal(sameProgress(partida, { ...reordered, completed: [1] }), false);
});
