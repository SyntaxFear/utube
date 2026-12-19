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

test('ad entries leave feeds and Shorts, normal entries stay', () => {
  const ctx = adPage();
  ctx.text = JSON.stringify({
    contents: [{ adSlotRenderer: {} }, { video: 1 }, { richItemRenderer: { content: { adSlotRenderer: {} } } }],
    entries: [{ command: { reelWatchEndpoint: { adClientParams: { isAd: true } } } }, { command: { reelWatchEndpoint: { videoId: 'a' } } }],
  });
  assert.equal(vm.runInContext('JSON.stringify(JSON.parse(text))', ctx), '{"contents":[{"video":1}],"entries":[{"command":{"reelWatchEndpoint":{"videoId":"a"}}}]}');
});

test('data without ads and revivers are untouched', () => {
  const ctx = adPage();
  assert.equal(vm.runInContext(`JSON.parse('{"a":1}', (k, v) => k === 'a' ? v + 1 : v).a`, ctx), 2);
  assert.throws(() => vm.runInContext(`JSON.parse('{')`, ctx));
});

test('video requests ask for no ad slot, other data is left alone', () => {
  const ctx = adPage();
  const run = (code) => vm.runInContext(code, ctx);
  assert.equal(run(`JSON.stringify({ videoId: 'a', playbackContext: { contentPlaybackContext: {} } })`),
    '{"videoId":"a","playbackContext":{"contentPlaybackContext":{}},"params":"eAFgAQ%3D%3D"}');
  // A link's own setting is kept, with ours added once, even if the request is written twice.
  run(`var req = { params: 'ugUEEgJydQ%3D%3D', playbackContext: { contentPlaybackContext: {} } }; JSON.stringify(req); JSON.stringify(req)`);
  const bytes = Buffer.from(decodeURIComponent(run('req.params')), 'base64url').toString('hex');
  assert.equal(bytes, Buffer.from('ugUEEgJydQ==', 'base64').toString('hex') + '78016001');
  assert.equal(run(`JSON.stringify({ a: 1 }, null, 1)`), '{\n "a": 1\n}');
  assert.equal(run(`JSON.stringify(null)`), 'null');
  assert.equal(run(`JSON.stringify(undefined)`), undefined);
});

