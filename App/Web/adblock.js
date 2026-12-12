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

