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
  let isTaken = false; // Another app has the sound now. Fighting for it would break both.

  HTMLMediaElement.prototype.pause = function () {
    askedToPause.add(this);
    return pause.call(this);
  };
  HTMLMediaElement.prototype.play = function () {
    askedToPause.delete(this);
    return play.call(this);
  };

  // Restarts at once, so there is no gap to hear. On a real iPhone a restart this early sometimes
  // says "playing" while the sound stands still, so check that it moves and nudge it until it does.
  const CHECK_MS = 150;
  let watched = null;
  function resume(video) {
    if (isTaken || !video || !video.paused || video.ended || askedToPause.has(video)) return;
    play.call(video).catch(() => {});
    if (watched === video) return;
    watched = video;
    let last = video.currentTime;
    let moving = 0;
    let checksLeft = 40;
    const check = () => {
      const now = video.currentTime;
      moving = now > last ? moving + 1 : 0;
      last = now;
      if (isTaken || askedToPause.has(video) || video.ended || moving >= 5 || --checksLeft <= 0) {
        watched = null;
        return;
      }
      if (!moving) {
        pause.call(video);
        play.call(video).catch(() => {});
      }
      setTimeout(check, CHECK_MS);
    };
    setTimeout(check, CHECK_MS);
  }

  document.addEventListener('pause', (event) => {
    const video = event.target;
    if (!(video instanceof HTMLMediaElement) || video.ended || askedToPause.has(video)) return;
    lastSystemPause = { video, at: performance.now() };
    if (leaving || performance.now() - leftAt < WINDOW_MS) resume(video);
  }, true);

  Object.defineProperty(window, '__quietTubeBackground', { value: {
    // Did iOS stop this one, and not YouTube, the app or you?
    byIOS: (video) => !video.ended && !askedToPause.has(video),
    taken: (value) => { isTaken = value; },
    // The app says so at the first sign of a lock or swipe, before iOS pauses anything.
    // It ends by itself, so a pause made later in Control Center or by Siri is respected.
    setLeaving: (value) => {
      leaving = value;
      clearTimeout(leavingEnds);
      if (value) leavingEnds = setTimeout(() => { leaving = false; }, 4000);
    },
    left: () => {
      leaving = false;
      leftAt = performance.now();
      if (leftAt - lastSystemPause.at < WINDOW_MS) resume(lastSystemPause.video);
    },
  } });
})();
