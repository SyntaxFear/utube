// Removes ad instructions from YouTube's own data before its player reads them.
// Field names follow the public uBlock Origin / Brave filter lists for m.youtube.com.
(() => {
  'use strict';
  if (window.__quietTubeAds) return;

  const AD_KEYS = ['adPlacements', 'adSlots', 'playerAds', 'adBreakHeartbeatParams'];
  const HINT = /"(?:adPlacements|adSlots|playerAds|adBreakHeartbeatParams|adSlotRenderer|adClientParams)"/;
  const stats = { removed: 0, skipped: 0 };
  Object.defineProperty(window, '__quietTubeAds', { value: stats });

  const isAdItem = (item) =>
    !!item && typeof item === 'object' && (
      'adSlotRenderer' in item ||
      !!item.richItemRenderer?.content?.adSlotRenderer ||
      item.command?.reelWatchEndpoint?.adClientParams?.isAd === true
    );

  const cleaned = new WeakSet();

  // Walks the data once, deleting ad fields and dropping ad entries from lists.
  function clean(root) {
    if (!root || typeof root !== 'object' || cleaned.has(root)) return root;
    cleaned.add(root);
    const stack = [root];
    while (stack.length) {
      const node = stack.pop();
      if (Array.isArray(node)) {
        for (let i = node.length - 1; i >= 0; i--) {
          const item = node[i];
          if (isAdItem(item)) {
            node.splice(i, 1);
            stats.removed++;
          } else if (item && typeof item === 'object') {
            stack.push(item);
          }
        }
        continue;
      }
      for (const key of AD_KEYS) {
        if (key in node) {
          delete node[key];
          stats.removed++;
        }
      }
      for (const key in node) {
        const value = node[key];
        if (value && typeof value === 'object') stack.push(value);
      }
    }
    return root;
  }

  const parse = JSON.parse;
  JSON.parse = function (text, reviver) {
    const value = parse.call(this, text, reviver);
    if (typeof text !== 'string' || !value || typeof value !== 'object') return value;
    if (HINT.test(text)) return clean(value);
    cleaned.add(value);
    return value;
  };

  const readText = Response.prototype.text;
  Response.prototype.json = function () {
    return readText.call(this).then((text) => JSON.parse(text));
  };

  // The first video's data is written straight into the page, not fetched.
  for (const name of ['ytInitialPlayerResponse', 'ytInitialData', 'playerResponse']) {
    let current;
    Object.defineProperty(window, name, {
      configurable: true,
      enumerable: true,
      get: () => current,
      set: (value) => { current = clean(value); },
    });
  }

  // YouTube's server makes the player wait out the length of a removed ad (about 12 seconds).
  // This request setting, also used by uBlock Origin, asks for the video without an ad slot.
  // Many links carry their own setting. It is a list of numbered fields, so ours is added to the end.
  const NO_AD_SLOT = '\x78\x01\x60\x01';
  function withoutAdSlot(params) {
    try {
      const own = atob(decodeURIComponent(params ?? '').replace(/-/g, '+').replace(/_/g, '/'));
      if (own.endsWith(NO_AD_SLOT)) return params;
      return encodeURIComponent(btoa(own + NO_AD_SLOT).replace(/\+/g, '-').replace(/\//g, '_'));
    } catch {
      return params;
    }
  }
  const stringify = JSON.stringify;
  JSON.stringify = function (value, ...rest) {
    const request = value?.playerRequest ?? value;
    if (request?.playbackContext?.contentPlaybackContext) request.params = withoutAdSlot(request.params);
    return stringify.call(this, value, ...rest);
  };

  // Safety net: if an ad still starts, jump to its end.
  setInterval(() => {
    const player = document.querySelector('#movie_player.ad-showing, .html5-video-player.ad-showing');
    if (!player) return;
    const video = player.querySelector('video');
    if (video && Number.isFinite(video.duration) && video.currentTime < video.duration - 0.2) {
      video.currentTime = video.duration;
      stats.skipped++;
    }
    player.querySelector('.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button')?.click();
  }, 400);
})();
