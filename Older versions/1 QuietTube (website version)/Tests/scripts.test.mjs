// Run with: node --test Tests/*.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import { readFileSync } from 'node:fs';

const source = (name) => readFileSync(new URL(`../QuietTube/${name}.js`, import.meta.url), 'utf8');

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

function backgroundPage() {
  const ctx = vm.createContext({ setTimeout: (f, _ms, ...a) => f(...a), clock: 10000, URLSearchParams });
  vm.runInContext(`
    var window = globalThis; var state = 'visible'; var performance = { now: () => clock };
    var docL = {}, winL = {};
    class Document { get visibilityState() { return state; } get hidden() { return state !== 'visible'; }
      addEventListener(t, f) { (docL[t] ??= []).push(f); } }
    class HTMLMediaElement { paused = true; ended = false;
      play() { this.paused = false; return Promise.resolve(); } pause() { this.paused = true; } }
    var handlers = {}; class MediaSession { setActionHandler(a, f) { handlers[a] = f; } }
    window.MediaSession = MediaSession; var navigator = { mediaSession: new MediaSession() };
    var player = { querySelector: () => v, nextVideo() { this.next = true; } };
    Document.prototype.querySelector = () => player;
    var location = { pathname: '/watch', search: '' }, opened = null, items = [];
    Document.prototype.querySelectorAll = () => items;
    var document = new Document(); window.addEventListener = (t, f) => (winL[t] ??= []).push(f);
    var systemPause = (v) => { v.paused = true; docL.pause.forEach(f => f({ target: v })); };
    var change = (s) => { state = s; let stopped = false; winL.visibilitychange.forEach(f => f({ stopImmediatePropagation() { stopped = true; } })); return stopped; };
  `, ctx);
  vm.runInContext(source('background'), ctx);
  vm.runInContext('var v = new HTMLMediaElement(); v.play();', ctx);
  return (code) => vm.runInContext(code, ctx);
}

test('the page never learns it is hidden', () => {
  const run = backgroundPage();
  assert.equal(run(`change('hidden')`), true);
  assert.equal(run('document.visibilityState'), 'visible');
  assert.equal(run('document.hidden'), false);
});

test('a system pause just before or after leaving is undone', () => {
  let run = backgroundPage();
  run(`systemPause(v); clock += 300; change('hidden')`);
  assert.equal(run('v.paused'), false);
  run = backgroundPage();
  run(`change('hidden'); clock += 300; systemPause(v)`);
  assert.equal(run('v.paused'), false);
});

test('pausing from the lock screen later stays paused', () => {
  const run = backgroundPage();
  run(`change('hidden'); clock += 60000; systemPause(v)`);
  assert.equal(run('v.paused'), true);
});

test('a video you paused yourself does not restart when you leave', () => {
  const run = backgroundPage();
  run(`v.pause(); systemPause(v); clock += 300; change('hidden')`);
  assert.equal(run('v.paused'), true);
});

test('lock-screen buttons work even when YouTube tries to remove them', () => {
  const run = backgroundPage();
  run(`navigator.mediaSession.setActionHandler('pause', null); navigator.mediaSession.setActionHandler('nexttrack', null)`);
  run('handlers.pause()');
  assert.equal(run('v.paused'), true);
  run(`change('hidden')`);
  assert.equal(run('v.paused'), true);
  run('handlers.play()');
  assert.equal(run('v.paused'), false);
  run('handlers.nexttrack()');
  assert.equal(run('player.next'), true);
});

test('next and previous follow the playlist, and leave it only at the end', () => {
  const run = backgroundPage();
  run(`var item = (n, on) => ({ getAttribute: () => String(on), querySelector: () => ({ click() { opened = n; } }) });
    location.search = '?v=b&list=L'; items = [item(1, false), item(2, true), item(3, false)]; v.currentTime = 2;`);
  run('handlers.nexttrack()');
  assert.equal(run('opened'), 3);
  assert.equal(run('player.next'), undefined);
  run('handlers.previoustrack()');
  assert.equal(run('opened'), 1);
  run(`opened = null; v.currentTime = 90; handlers.previoustrack()`);
  assert.equal(run('opened'), null);
  assert.equal(run('v.currentTime'), 0);
  run(`items = [item(1, false), item(2, true)]; handlers.nexttrack()`);
  assert.equal(run('player.next'), true);
});

test('sound restarts at once when leaving, without waiting for a timer', () => {
  const run = backgroundPage();
  run(`setTimeout = () => {}; change('hidden'); clock += 10; systemPause(v)`);
  assert.equal(run('v.paused'), false);
});

test('if iOS refuses the first restart, it tries again, but not after you pause', () => {
  const run = backgroundPage();
  run(`var timers = []; setTimeout = (f, ms, ...a) => timers.push(() => f(...a)); change('hidden');`);
  run(`v.paused = true; Object.defineProperty(v, 'paused', { configurable: true, get: () => true, set() {} });
    docL.pause.forEach(f => f({ target: v }));`);
  assert.equal(run('timers.length'), 1);
  run(`delete v.paused; v.paused = true; timers.shift()()`);
  assert.equal(run('v.paused'), false);
  run(`systemPause(v); timers = [() => {}]; v.pause(); timers.forEach(f => f())`);
  assert.equal(run('v.paused'), true);
});

test('a pause during a lock or swipe is undone at once, even before the page is hidden', () => {
  const run = backgroundPage();
  run(`setTimeout = () => {}; __quietTubeBackground.setLeaving(true); systemPause(v)`);
  assert.equal(run('v.paused'), false);
  run(`__quietTubeBackground.setLeaving(false); systemPause(v)`);
  assert.equal(run('v.paused'), true);
});
