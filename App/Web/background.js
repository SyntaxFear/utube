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

