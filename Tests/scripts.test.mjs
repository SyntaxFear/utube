// Run with: node --test Tests/*.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import { readFileSync } from 'node:fs';

const source = (name) => readFileSync(new URL(`../App/Web/${name}.js`, import.meta.url), 'utf8');

function adPage() {
  const ctx = vm.createContext({ setInterval() {}, document: { querySelector: () => null }, atob, btoa });
  vm.runInContext(`var window = globalThis; class Response { constructor(t) { this.t = t; } text() { return Promise.resolve(this.t); } } globalThis.Response = Response;`, ctx);
  vm.runInContext(source('adblock'), ctx);
  return ctx;
}
const player = { adPlacements: [1], adSlots: [2], playerAds: [3], videoDetails: { title: 'Song' } };

test('JSON.parse drops ad fields and keeps the video', () => {
  const ctx = adPage();
  ctx.text = JSON.stringify([{ playerResponse: player }]);
  assert.equal(vm.runInContext('JSON.stringify(JSON.parse(text))', ctx), '[{"playerResponse":{"videoDetails":{"title":"Song"}}}]');
});

test('fetched data is cleaned through Response.json', async () => {
  const ctx = adPage();
  ctx.text = JSON.stringify(player);
  assert.equal(await vm.runInContext('new Response(text).json().then(v => JSON.stringify(v))', ctx), '{"videoDetails":{"title":"Song"}}');
});

test('data written into the page is cleaned', () => {
  const ctx = adPage();
  vm.runInContext(`var ytInitialPlayerResponse = ${JSON.stringify(player)};`, ctx);
  assert.equal(vm.runInContext('JSON.stringify(ytInitialPlayerResponse)', ctx), '{"videoDetails":{"title":"Song"}}');
});

