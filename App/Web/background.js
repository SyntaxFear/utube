// Keeps playback going when the phone is locked or the app is in the background.
(() => {
  'use strict';
  if (window.__quietTubeBackground) return;

  // YouTube pauses when the page is hidden, so the page always reports "visible".
  const fake = (name, value) =>
    Object.defineProperty(Document.prototype, name, { configurable: true, enumerable: true, get: () => value });
  fake('visibilityState', 'visible');
  fake('hidden', false);
  fake('webkitVisibilityState', 'visible');
  fake('webkitHidden', false);
  for (const type of ['visibilitychange', 'webkitvisibilitychange'])
    window.addEventListener(type, (event) => event.stopImmediatePropagation(), true);

  // iOS can also pause video at the moment of leaving. Only pauses that arrive right around
  // that moment are undone, so a later pause from the lock screen still works.
  const WINDOW_MS = 2500;
  const { play, pause } = HTMLMediaElement.prototype;
  const askedToPause = new WeakSet();
  let leftAt = -Infinity;
  let leaving = false;
  let leavingEnds;
  let lastSystemPause = { video: null, at: -Infinity };

  HTMLMediaElement.prototype.pause = function () {
    askedToPause.add(this);
    return pause.call(this);
  };
  HTMLMediaElement.prototype.play = function () {
    askedToPause.delete(this);
    return play.call(this);
  };

