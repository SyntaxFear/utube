// Makes YouTube's mobile site behave like an app: real full screen, sound on by default,
// no "Open App" button, no web-style touch effects.
(() => {
  'use strict';
  if (window !== window.top || window.__quietTubePage) return;
  Object.defineProperty(window, '__quietTubePage', { value: true });

  const root = document.documentElement;
  const tell = (message) => window.webkit?.messageHandlers?.page?.postMessage(message);
  const player = () => document.querySelector('#movie_player');

  const style = document.createElement('style');
  style.textContent = `
    .mobile-topbar-header-sign-in-button { display: none !important; }
    * { -webkit-tap-highlight-color: transparent !important; }
    body { -webkit-touch-callout: none; -webkit-user-select: none; user-select: none; }
    input, textarea, [contenteditable] { -webkit-user-select: text; user-select: text; }

    [data-qt-full], [data-qt-full] body { overflow: hidden !important; background: #000 !important; }
    [data-qt-full] ytm-mobile-topbar-renderer, [data-qt-full] ytm-pivot-bar-renderer { display: none !important; }
    [data-qt-full] #player-container-id {
      position: fixed !important; inset: 0 !important; width: 100vw !important; height: 100vh !important;
      max-width: none !important; margin: 0 !important; padding: 0 !important;
      z-index: 100000 !important; background: #000 !important;
    }
    [data-qt-full] #player, [data-qt-full] #movie_player {
      width: 100% !important; height: 100% !important; padding: 0 !important;
    }
    [data-qt-full] #movie_player video {
      left: 0 !important; top: 0 !important; width: 100vw !important; height: 100vh !important;
      object-fit: contain !important;
    }`;
  root.append(style);

  // YouTube starts the first video muted in browsers. Previews in the feed stay muted.
  document.addEventListener('playing', () => {
    if (location.pathname === '/watch' && player()?.isMuted?.()) player().unMute();
  }, true);

  // Full screen: turn the phone, or use the player's button. Upright videos fill the upright screen.
  const sideways = matchMedia('(orientation: landscape)');
  let uprightFull = false;
  let lastScreen = '';
  function updateScreen() {
    const watching = location.pathname === '/watch';
    if (!watching || sideways.matches) uprightFull = false;
    const full = watching && (sideways.matches || uprightFull);
    const screen = `${watching} ${full}`;
    if (screen === lastScreen) return;
    lastScreen = screen;
    root.toggleAttribute('data-qt-full', full);
    tell({ watching, full });
    window.dispatchEvent(new Event('resize'));
  }
  sideways.addEventListener('change', updateScreen);

  window.addEventListener('click', (event) => {
    if (!event.target.closest?.('.fullscreen-icon')) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    const video = player()?.querySelector('video');
    if (video && video.videoHeight > video.videoWidth) {
      uprightFull = !uprightFull;
      updateScreen();
    } else {
      tell({ turn: sideways.matches ? 'upright' : 'sideways' });
    }
  }, true);

  const parse = (css) => css.match(/[\d.]+/g)?.map(Number) ?? [];
  function headerColor() {
    const header = document.querySelector('ytm-mobile-topbar-renderer');
    if (!header) return null;
    const background = parse(getComputedStyle(header).backgroundColor);
    if (background.length === 3 || background[3] === 1) return background.slice(0, 3);
    // On video pages the header is see-through, so judge by its icons: light icons, dark header.
    const icon = header.querySelector('.mobile-topbar-header-content button');
    if (!icon) return null;
    return parse(getComputedStyle(icon).color)[0] > 127 ? [15, 15, 15] : [255, 255, 255];
  }

  let lastColor = '';
  let ready = false;
  setInterval(() => {
    updateScreen();
    if (!ready && document.querySelector('ytm-rich-item-renderer, ytm-video-with-context-renderer, #movie_player, ytm-shorts-lockup-view-model')) {
      ready = true;
      tell({ ready });
    }
    const color = lastScreen.endsWith('true') ? null : headerColor();
    if (!color || String(color) === lastColor) return;
    lastColor = String(color);
    tell({ headerColor: color });
  }, 200);
})();
