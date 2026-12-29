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

function backgroundPage() {
  const ctx = vm.createContext({ setTimeout: (f, ms, ...a) => { if (ms < 4000) f(...a); }, clearTimeout() {}, clock: 10000 });
  vm.runInContext(`
    var window = globalThis; var state = 'visible'; var performance = { now: () => clock };
    var docL = {}, winL = {};
    class Document { get visibilityState() { return state; } get hidden() { return state !== 'visible'; }
      addEventListener(t, f) { (docL[t] ??= []).push(f); } }
    class HTMLMediaElement { paused = true; ended = false;
      play() { this.paused = false; return Promise.resolve(); } pause() { this.paused = true; } }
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
  run(`systemPause(v); clock += 300; __quietTubeBackground.left()`);
  assert.equal(run('v.paused'), false);
  run = backgroundPage();
  run(`__quietTubeBackground.left(); clock += 300; systemPause(v)`);
  assert.equal(run('v.paused'), false);
});

test('pausing from the lock screen later stays paused', () => {
  const run = backgroundPage();
  run(`__quietTubeBackground.left(); clock += 60000; systemPause(v)`);
  assert.equal(run('v.paused'), true);
});

test('a pause for another app is not undone, also not while you are leaving', () => {
  const run = backgroundPage();
  run(`__quietTubeBackground.left(); __quietTubeBackground.taken(true); systemPause(v)`);
  assert.equal(run('v.paused'), true);
  run(`__quietTubeBackground.left()`);
  assert.equal(run('v.paused'), true);
  assert.equal(run('__quietTubeBackground.byIOS(v)'), true);
  run(`__quietTubeBackground.taken(false); v.play(); v.pause()`);
  assert.equal(run('__quietTubeBackground.byIOS(v)'), false);
});

test('a video you paused yourself does not restart when you leave', () => {
  const run = backgroundPage();
  run(`v.pause(); systemPause(v); clock += 300; __quietTubeBackground.left()`);
  assert.equal(run('v.paused'), true);
});

test('sound restarts at once when leaving, without waiting for a timer', () => {
  const run = backgroundPage();
  run(`setTimeout = () => {}; __quietTubeBackground.left(); clock += 10; systemPause(v)`);
  assert.equal(run('v.paused'), false);
});

test('if iOS refuses the first restart, it tries again, but not after you pause', () => {
  const run = backgroundPage();
  run(`var timers = []; setTimeout = (f, ms, ...a) => timers.push(() => f(...a)); __quietTubeBackground.left();`);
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

function playerPage() {
  const ctx = vm.createContext({ Date, Promise, Uint8Array, DataView, setTimeout: () => 1, clearTimeout() {}, URL: { createObjectURL: () => 'blob:silence' }, Blob: class {} });
  vm.runInContext(`
    var window = globalThis, ticks = [], told = [], docL = {}, winL = {}, handlers = {};
    window.top = window;
    var setInterval = (f) => ticks.push(f), DOMException = Error;
    window.webkit = { messageHandlers: { player: { postMessage: (m) => told.push(m) } } };
    window.ytcfg = { get: () => ({ client: { visitorData: 'me', clientVersion: '9' } }) };
    class HTMLMediaElement { paused = true; ended = false; currentTime = 0; duration = 100; readyState = 4; videoWidth = 16; videoHeight = 9;
      buffered = { length: 1, end: () => 30 }; play() { this.paused = false; return Promise.resolve(); } pause() { this.paused = true; } }
    window.Audio = class extends HTMLMediaElement { constructor() { super(); window.filler = this; } };
    class MediaSession { setActionHandler(a, f) { handlers[a] = f; } }
    window.MediaSession = MediaSession; var navigator = { mediaSession: new MediaSession() };
    var v = new HTMLMediaElement(), id = 'warm', status = 'OK';
    var player = { querySelector: () => v, getVideoData: () => ({ video_id: id }), isMuted: () => true, unMute() { this.loud = true; },
      loadVideoById(o) { id = o.videoId; this.start = o.startSeconds; v.currentTime = o.startSeconds; v.ended = false; v.play(); },
      playVideo: () => v.play(), pauseVideo: () => v.pause(), seekTo: (s) => { v.currentTime = s; },
      getPlayerResponse: () => ({ videoDetails: { videoId: id }, playabilityStatus: { status, reason: 'Gone' } }) };
    var document = { querySelector: () => player, createElement: () => ({}), documentElement: { append() {} }, addEventListener: (t, f) => (docL[t] ??= []).push(f) };
    window.addEventListener = (t, f) => (winL[t] ??= []).push(f);
    var tick = () => { told = []; ticks.forEach((f) => f()); return JSON.stringify(told); };
    var end = () => { let hidden = false; v.ended = true; told = []; winL.ended.forEach((f) => f({ target: v, stopImmediatePropagation() { hidden = true; } })); return hidden; };
  `, ctx);
  vm.runInContext(source('player'), ctx);
  return (code) => vm.runInContext(code, ctx);
}

test('nothing plays until the app asks for a video', async () => {
  const run = playerPage();
  await assert.rejects(run('v.play()'));
  assert.equal(run('v.paused'), true);
  assert.equal(run('tick()'), '[{"ready":true,"visitor":"me","version":"9"}]');
  assert.equal(run('tick()'), '[]');
  run(`quietPlayer.load('a', 12)`);
  assert.equal(run('v.paused'), false);
  assert.equal(run('player.start'), 12);
  assert.equal(run('player.loud'), true);
});

test('the app hears about changes, and only about changes', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a')`);
  const state = JSON.parse(run('tick()'))[0].state;
  assert.deepEqual(state, { id: 'a', time: 0, length: 100, buffered: 30, paused: false, held: false, waiting: false, wide: 16, high: 9, live: false, behind: false });
  assert.equal(run('tick()'), '[]');
  run('quietPlayer.pause()');
  assert.equal(JSON.parse(run('tick()'))[0].state.paused, true);
});

test('at the end the next video starts inside the page, and YouTube never hears of the end', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true)`);
  assert.equal(run('end()'), true);
  assert.equal(run('id'), 'b');
  assert.equal(run('JSON.stringify(told)'), '[{"moved":"b","from":"a","skipped":false}]');
  run(`v.currentTime = 2; told = []; handlers.previoustrack()`);
  assert.equal(run('id'), 'a');
  assert.equal(run('JSON.stringify(told)'), '[{"moved":"a","from":"b","back":true}]');
});

test('without a next video it stops, and play starts it again from the beginning', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [])`);
  assert.equal(run('end()'), true);
  assert.equal(run('JSON.stringify(told)'), '[{"ended":true,"id":"a"}]');
  run(`v.currentTime = 100; v.paused = true; handlers.play()`);
  assert.equal(run('v.currentTime'), 0);
  assert.equal(run('v.paused'), false);
});

test('previous goes to the start when the video is already going', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('b'); quietPlayer.around({ id: 'a', start: 0 }, []); v.currentTime = 40; handlers.previoustrack()`);
  assert.equal(run('id'), 'b');
  assert.equal(run('v.currentTime'), 0);
});

test('a video that cannot be played is reported once, with the reason', () => {
  const run = playerPage();
  run(`tick(); status = 'ERROR'; quietPlayer.load('x')`);
  assert.equal(run('tick()'), '[{"failed":"x","reason":"Gone","detail":""}]');
  assert.ok(!run('tick()').includes('failed'));
});

test('lock-screen buttons stay ours', () => {
  const run = playerPage();
  run(`navigator.mediaSession.setActionHandler('pause', null); quietPlayer.load('a'); handlers.pause()`);
  assert.equal(run('v.paused'), true);
  run('handlers.seekto({ seekTime: 33 })');
  assert.equal(run('v.currentTime'), 33);
});

test('after the user closes the video nothing can start again by itself', async () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); quietPlayer.stop()`);
  assert.equal(run('v.paused'), true);
  await assert.rejects(run('v.play()'));
  run('end()');
  assert.equal(run('id'), 'a');
});

test('moving on passes over videos that cannot be played, and previous still finds the last good one', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'bad', start: 0 }, { id: 'c', start: 0 }], true); end(); status = 'ERROR';`);
  assert.equal(run('id'), 'bad');
  assert.equal(run('tick()'), '[{"moved":"c","from":"bad","skipped":true}]');
  run(`status = 'OK'; v.currentTime = 1; handlers.previoustrack()`);
  assert.equal(run('id'), 'a');
});

test('Next on the lock screen without a next video changes nothing', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, []); told = []; handlers.nexttrack()`);
  assert.equal(run('JSON.stringify(told)'), '[]');
  assert.equal(run('id'), 'a');
  assert.equal(run('v.paused'), false);
});

test('with automatic next switched off it stops at the end, but the Next button still works', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], false); end()`);
  assert.equal(run('JSON.stringify(told)'), '[{"ended":true,"id":"a"}]');
  assert.equal(run('id'), 'a');
  run('handlers.nexttrack()');
  assert.equal(run('id'), 'b');
});

test('a long video goes on where it was, when you come back to it or reach it by Next', () => {
  const run = playerPage();
  run(`tick(); v.duration = 4000; quietPlayer.load('podcast'); quietPlayer.around(null, [{ id: 'talk', start: 900 }], true); v.currentTime = 2400; handlers.nexttrack()`);
  assert.equal(run('id'), 'talk');
  assert.equal(run('player.start'), 900);
  run(`v.currentTime = 2; handlers.previoustrack()`);
  assert.equal(run('id'), 'podcast');
  assert.equal(run('player.start'), 2400);
});

test('the end of an ad is not the end of the video', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); player.classList = { contains: () => true }`);
  assert.equal(run('end()'), false);
  assert.equal(run('id'), 'a');
});

test('when YouTube refuses everything it stops after a few and says so', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); status = 'ERROR'; var refill = () => quietPlayer.around(null, [1, 2, 3].map((n) => ({ id: 'x' + Math.random() + n, start: 0 })), true);
    refill(); v.currentTime = 0; v.readyState = 0; quietPlayer.goNext();`);
  let failures = 0;
  for (let i = 0; i < 30; i++) { run('refill()'); if (run('tick()').includes('failed')) failures++; }
  assert.equal(failures, 1);
});

test('captions show one entry for each language, the written one first', () => {
  const run = playerPage();
  run(`player.getPlayerResponse = () => ({ captions: { playerCaptionsTracklistRenderer: { captionTracks: [
    { languageCode: 'en', kind: 'asr', name: { simpleText: 'English (auto)' } }, { languageCode: 'en', name: { simpleText: 'English' } },
    { languageCode: 'ka', kind: 'asr', name: { runs: [{ text: 'Georgian (auto)' }] } }] } } })`);
  assert.deepEqual(JSON.parse(run('JSON.stringify(quietPlayer.options().captions.list.map((c) => c.name))')), ['English', 'Georgian (auto)']);
});

test('Previous leaves a live stream, although it runs for hours already', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('live'); player.getVideoData = () => ({ video_id: id, isLive: true }); v.currentTime = 36000; quietPlayer.around({ id: 'a', start: 0 }, []); handlers.previoustrack()`);
  assert.equal(run('id'), 'a');
});

test('lock-screen buttons are reported at once', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); told = []; handlers.pause(); handlers.play()`);
  assert.equal(run('JSON.stringify(told)'), '[{"pressed":"pause"},{"pressed":"play"}]');
});

test('a pause that iOS presses for another app is not taken for yours', () => {
  const run = playerPage();
  run(`var timers = []; setTimeout = (f, ms) => timers.push(f); clearTimeout = (n) => { if (n) timers[n - 1] = () => {}; };
    var mine = false, taken = []; window.__quietTubeBackground = { byIOS: () => !mine, taken: (on) => taken.push(on) };
    var happens = (t) => docL[t].forEach((f) => f({ target: v }));
    tick(); quietPlayer.load('a'); happens('playing'); told = [];`);
  // iOS presses Pause and then stops the video itself. YouTube's player never hears of it.
  run(`handlers.pause(); v.paused = true; happens('pause'); timers.forEach((f) => f()); handlers.pause()`);
  assert.equal(run('JSON.stringify(told.filter((m) => !m.state))'), '[{"interrupted":true}]');
  assert.equal(run('taken.at(-1)'), true, 'nothing fights the other app for the sound');
  // It goes on by itself, and from there your own press counts again.
  run(`v.paused = false; happens('playing'); told = []; timers = []; handlers.pause()`);
  assert.equal(run('v.paused'), false, 'first it is made sure whose press it was');
  run(`mine = true; timers.forEach((f) => f())`);
  assert.equal(run('v.paused'), true);
  assert.equal(run('JSON.stringify(told.filter((m) => !m.state))'), '[{"pressed":"pause"}]');
  assert.equal(run('taken.at(-1)'), false);
});

test('after Play outside the app, the video begins afresh once, so that iOS shows Pause', () => {
  const run = playerPage();
  run(`var timers = [], jumps = 0, place = 12; setTimeout = (f) => timers.push(f); var plays = () => { timers = []; docL.playing.forEach((f) => f({ target: v })); timers.forEach((f) => f()); };
    tick(); quietPlayer.load('a'); Object.defineProperty(v, 'currentTime', { get: () => place, set(t) { jumps++; place = t; } });
    plays()`);
  assert.equal(run('jumps'), 0, 'never when it was started in the app');
  run('quietPlayer.beginAfresh(); plays(); plays()');
  assert.equal(run('jumps'), 1);
  assert.equal(run('place'), 12, 'to the same place');
});

test('Play works while another app had the sound', () => {
  const run = playerPage();
  run(`window.__quietTubeBackground = { byIOS: () => true, taken(on) { this.now = on; } };
    tick(); quietPlayer.load('a'); docL.playing.forEach((f) => f({ target: v })); handlers.pause(); v.paused = true; docL.pause.forEach((f) => f({ target: v }));
    quietPlayer.resume()`);
  assert.equal(run('v.paused'), false);
  assert.equal(run('window.__quietTubeBackground.now'), false);
});

test('silence fills the moment between two videos, and ends when the next one plays', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a')`);
  assert.equal(run('filler.paused'), false);
  run(`docL.playing.forEach((f) => f({ target: v }))`);
  assert.equal(run('filler.paused'), true);
  run(`quietPlayer.around(null, [{ id: 'b', start: 0 }], true); handlers.nexttrack()`);
  assert.equal(run('filler.paused'), false, 'Next on the lock screen');
  run('handlers.pause()');
  assert.equal(run('filler.paused'), true, 'your pause means quiet');
});

test('the sleep timer pauses by itself, or waits for the end instead of going on', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); v.paused = false; quietPlayer.sleep(Date.now() + 60000, false); tick()`);
  assert.equal(run('v.paused'), false, 'not yet');
  run(`told = []; quietPlayer.sleep(Date.now() - 1, false); tick()`);
  assert.equal(run('v.paused'), true);
  assert.ok(run('JSON.stringify(told)').includes('{"slept":true}'));
  run(`v.paused = false; told = []; quietPlayer.sleep(null, true); end()`);
  assert.equal(run('id'), 'a', 'the next one does not start');
  assert.ok(run('JSON.stringify(told)').includes('"slept":true'));
  run(`end()`);
  assert.equal(run('id'), 'b', 'only once');
});

test('sponsor parts are jumped over once, and only in the right video', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 50; told = [];
    quietPlayer.sponsors('b', [{ from: 40, until: 80, length: 300 }]); tick()`);
  assert.equal(run('v.currentTime'), 50, 'times of another video');
  run(`quietPlayer.sponsors('a', [{ from: 40, until: 80, length: 300 }, { from: 100, until: 120, length: 999 }]); tick()`);
  assert.equal(run('v.currentTime'), 80);
  assert.ok(run('JSON.stringify(told)').includes('{"sponsor":40,"until":80,"at":50}'));
  run(`v.currentTime = 45; tick()`);
  assert.equal(run('v.currentTime'), 45, 'going back plays it');
  run(`v.currentTime = 105; tick()`);
  assert.equal(run('v.currentTime'), 105, 'the video was cut again since');
});

test('changing what is skipped does not jump over a part you went back to', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 50;
    quietPlayer.sponsors('a', [{ from: 40, until: 80, length: 300 }]); tick(); v.currentTime = 45;
    quietPlayer.sponsors('a', [{ from: 40, until: 80, length: 300 }, { from: 200, until: 220, length: 300 }]); tick()`);
  assert.equal(run('v.currentTime'), 45);
  run(`v.currentTime = 205; tick()`);
  assert.equal(run('v.currentTime'), 220, 'the new one is jumped over');
});

test('jumping over the ending goes on to the next video, because YouTube would only stop', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); v.paused = false; v.readyState = 4; v.duration = 500; v.currentTime = 480; told = [];
    quietPlayer.sponsors('a', [{ from: 470, until: 500, length: 500 }]); tick()`);
  assert.equal(run('id'), 'b');
  assert.ok(run('JSON.stringify(told)').includes('"sponsor":470') && run('JSON.stringify(told)').includes('"moved":"b"'));
  run('v.currentTime = 1; handlers.previoustrack()');
  assert.equal(run('id'), 'a');
  assert.equal(run('v.currentTime'), 0, 'it was over, so it begins again');
});

test('jumping over the ending with nothing next stops, and Play starts again', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [], true); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 280; told = [];
    quietPlayer.sponsors('a', [{ from: 270, until: 300, length: 300 }]); tick()`);
  assert.ok(run('JSON.stringify(told)').includes('"ended":true'));
  assert.equal(run('v.paused'), true);
  run('quietPlayer.resume()');
  assert.equal(run('v.currentTime'), 0);
  assert.equal(run('v.paused'), false);
});

test('Undo after the ending plays it', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [], true); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 280;
    quietPlayer.sponsors('a', [{ from: 270, until: 300, length: 300 }]); tick(); quietPlayer.seek(280); quietPlayer.resume(); tick()`);
  assert.equal(run('v.currentTime'), 280);
  assert.equal(run('v.paused'), false);
});

test('the sleep timer at the end of the video also counts when the ending is jumped over', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); quietPlayer.sleep(null, true); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 280; told = [];
    quietPlayer.sponsors('a', [{ from: 270, until: 300, length: 300 }]); tick()`);
  assert.equal(run('id'), 'a');
  assert.ok(run('JSON.stringify(told)').includes('"slept":true'));
  assert.equal(run('v.paused'), true);
});

test('Previous right after a skipped opening goes to the video before', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around({ id: 'z', start: 0, speed: 1.5 }, []); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 1;
    quietPlayer.sponsors('a', [{ from: 0, until: 21, length: 300 }]); tick(); v.currentTime = 22; handlers.previoustrack()`);
  assert.equal(run('id'), 'z');
});

test('from the start again, the opening is jumped over again', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around({ id: 'z', start: 0 }, []); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 1;
    quietPlayer.sponsors('a', [{ from: 0, until: 21, length: 300 }]); tick(); v.currentTime = 40; handlers.previoustrack()`);
  assert.equal(run('id'), 'a');
  assert.equal(run('v.currentTime'), 0);
  run('v.currentTime = 1; tick()');
  assert.equal(run('v.currentTime'), 21);
});

test('the next video starts at its own speed, also when the app is asleep', () => {
  const run = playerPage();
  run(`var speeds = []; tick(); player.setPlaybackRate = (r) => speeds.push(r); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0, speed: 1.5 }], true); end()`);
  assert.equal(run('id'), 'b');
  assert.equal(run('speeds.at(-1)'), 1.5);
});

test('dragged to the very end, the next one starts, but a live stream only goes to now', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); v.duration = 300; quietPlayer.seek(299.8)`);
  assert.equal(run('id'), 'b');
  run(`v.duration = 300; quietPlayer.seek(290)`);
  assert.equal(run('id + v.currentTime'), 'b290');
  run(`player.getVideoData = () => ({ video_id: id, isLive: true }); quietPlayer.goLive(); quietPlayer.seek(300)`);
  assert.equal(run('id + v.currentTime'), 'b300');
});

test('played a second time, the parts are jumped over again', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 1;
    quietPlayer.sponsors('a', [{ from: 0, until: 21, length: 300 }]); tick(); handlers.nexttrack(); v.currentTime = 2; handlers.previoustrack(); v.duration = 300; v.currentTime = 1;
    quietPlayer.sponsors('a', [{ from: 0, until: 21, length: 300 }]); tick()`);
  assert.equal(run('id'), 'a');
  assert.equal(run('v.currentTime'), 21);
});

test('a kind that is switched on inside its part is jumped over, although it touches one that was', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 41;
    quietPlayer.sponsors('a', [{ from: 40, until: 80, length: 300 }]); tick(); v.currentTime = 85;
    quietPlayer.sponsors('a', [{ from: 40, until: 120, length: 300 }]); tick()`);
  assert.equal(run('v.currentTime'), 120);
});

test('Previous after a skipped ending with nothing next begins again and plays', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around({ id: 'z', start: 0 }, [], true); v.paused = false; v.readyState = 4; v.duration = 300; v.currentTime = 280;
    quietPlayer.sponsors('a', [{ from: 270, until: 300, length: 300 }]); tick(); handlers.previoustrack()`);
  assert.equal(run('id + v.currentTime + v.paused'), 'a0false');
});

test('dragged to the end on the lock screen, the app hears that it is over', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }], true); v.duration = 600; told = []; handlers.seekto({ seekTime: 600 })`);
  assert.ok(run('JSON.stringify(told)').includes('"over":true'));
});

test('a pause while the next video loads is not forgotten, and nothing else starts after it', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around(null, [{ id: 'b', start: 0 }, { id: 'c', start: 0 }], true); quietPlayer.goNext(); quietPlayer.pause()`);
  assert.equal(JSON.parse(run('tick()'))[0].state.held, true);
  run(`status = 'ERROR'`);
  assert.equal(JSON.parse(run('tick()'))[0].failed, 'b', 'YouTube refuses it now, but you wanted silence');
  assert.equal(run('v.paused'), true);
  run(`status = 'OK'; quietPlayer.resume()`);
  assert.equal(JSON.parse(run('tick()'))[0].state.held, false);
});

test('a video that stands still says that it waits', () => {
  const run = playerPage();
  run(`var time = 1000; Date = class { static now() { return time; } }; tick(); quietPlayer.load('a'); v.currentTime = 5; tick(); time += 2900`);
  assert.equal(run('tick()'), '[]');
  run('time += 200');
  assert.equal(JSON.parse(run('tick()'))[0].state.waiting, true);
  run('v.currentTime = 5.2');
  assert.equal(JSON.parse(run('tick()'))[0].state.waiting, false);
  run(`quietPlayer.pause(); tick(); time += 60000`);
  assert.equal(run('tick()'), '[]', 'paused is not stuck');
});

test('Previous after the last video ended plays it again', () => {
  const run = playerPage();
  run(`tick(); quietPlayer.load('a'); quietPlayer.around({ id: 'z', start: 0 }, [], true); v.currentTime = 100; end(); v.paused = true; quietPlayer.goBack()`);
  assert.equal(run('v.paused'), false);
  assert.equal(run('v.currentTime'), 0);
  assert.equal(run('id'), 'a');
});
