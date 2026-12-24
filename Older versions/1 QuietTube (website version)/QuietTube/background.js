// Keeps playback going when the phone is locked or the app is in the background.
(() => {
  'use strict';
  if (window.__quietTubeBackground) return;

  const realState = Object.getOwnPropertyDescriptor(Document.prototype, 'visibilityState').get;
  const isHidden = () => realState.call(document) !== 'visible';

  // YouTube pauses when the page is hidden, so the page always reports "visible".
  const fake = (name, value) =>
    Object.defineProperty(Document.prototype, name, { configurable: true, enumerable: true, get: () => value });
  fake('visibilityState', 'visible');
  fake('hidden', false);
  fake('webkitVisibilityState', 'visible');
  fake('webkitHidden', false);

  // iOS itself also pauses video at the moment of leaving. Only pauses that arrive right
  // around that moment are undone, so a later pause from the lock screen still works.
  const WINDOW_MS = 2500;
  const { play, pause } = HTMLMediaElement.prototype;
  const askedToPause = new WeakSet();
  let leftAt = -Infinity;
  let leaving = false;
  let lastSystemPause = { video: null, at: -Infinity };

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
    if (!video || !video.paused || video.ended || askedToPause.has(video)) return;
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
      if (askedToPause.has(video) || video.ended || moving >= 5 || --checksLeft <= 0) {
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

  // Called by the page's own event and by the app when it moves to the background.
  function left() {
    leaving = false;
    leftAt = performance.now();
    if (leftAt - lastSystemPause.at < WINDOW_MS) resume(lastSystemPause.video);
  }

  // The app says so at the first sign of a lock or swipe, before iOS pauses anything.
  const setLeaving = (value) => { leaving = value; };

  for (const type of ['visibilitychange', 'webkitvisibilitychange']) {
    window.addEventListener(type, (event) => {
      event.stopImmediatePropagation();
      if (isHidden()) left();
    }, true);
  }

  // Lock-screen buttons. YouTube's mobile site leaves these out, so the app supplies them.
  const player = () => document.querySelector('#movie_player');
  const currentVideo = () => player()?.querySelector('video') ?? document.querySelector('video');
  const buttons = {
    play: () => currentVideo()?.play(),
    pause: () => currentVideo()?.pause(),
    nexttrack: next,
    previoustrack: () => {
      const video = currentVideo();
      if (video?.currentTime < 5 && openFromPlaylist(-1)) return;
      if (video) video.currentTime = 0;
    },
    seekto: ({ seekTime }) => { const video = currentVideo(); if (video) video.currentTime = seekTime; },
  };
  // In a playlist, opens the item before or after the current one.
  function openFromPlaylist(step) {
    if (!new URLSearchParams(location.search).has('list')) return false;
    const items = [...document.querySelectorAll('ytm-playlist-panel-video-renderer')];
    const current = items.findIndex((item) => item.getAttribute('aria-selected') === 'true');
    const link = current < 0 ? null : items[current + step]?.querySelector('a[href*="/watch"]');
    link?.click();
    return !!link;
  }
  function next() { if (!openFromPlaylist(1)) player()?.nextVideo?.(); }

  // YouTube normally opens the next video by itself. If it hasn't a few seconds after the end, do it.
  document.addEventListener('ended', (event) => {
    const video = event.target;
    const id = player()?.getVideoData?.()?.video_id;
    if (location.pathname !== '/watch' || !id || video !== currentVideo()) return;
    setTimeout(() => {
      if (video.ended && player()?.getVideoData?.()?.video_id === id) next();
    }, 7000);
  }, true);

  if (window.MediaSession && navigator.mediaSession) {
    const setHandler = MediaSession.prototype.setActionHandler;
    MediaSession.prototype.setActionHandler = function (action, handler) {
      if (!(action in buttons)) setHandler.call(this, action, handler);
    };
    const install = () => {
      for (const action in buttons) setHandler.call(navigator.mediaSession, action, buttons[action]);
    };
    install();
    document.addEventListener('playing', install, true);
  }

  Object.defineProperty(window, '__quietTubeBackground', { value: { left, setLeaving, isHidden, next } });
})();
