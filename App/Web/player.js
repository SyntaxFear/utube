// Turns YouTube's video page into a bare player that the app controls.
// The page loads once and waits silently; every video after that starts inside the same player,
// which takes under a second instead of loading a whole page.
(() => {
  'use strict';
  if (window !== window.top || window.quietPlayer) return;

  const tell = (message) => window.webkit?.messageHandlers?.player?.postMessage(message);
  const youTube = () => document.querySelector('#movie_player');
  const video = () => youTube()?.querySelector('video');

  let wanted = null; // The video the app asked for. Until there is one, nothing may play.
  let before = null; // { id, start }: the video to go back to, and where it goes on.
  let after = []; // What plays next, in order, written the same way.
  let mayMoveOn = false; // Next always works; moving on by itself is up to the user.
  let skipped = 0; // How many in a row. YouTube refusing everything must not go on forever.
  let skipsFailures = false; // Moving on by itself passes over videos that can't be played.
  let failedId = null;
  let sleepAt = null; // The time to stop by itself.
  let sleepAtEnd = false;
  let isOver = false; // Its end was jumped to, so the video is over although it stands before that.
  let held = false; // Paused by you or the sleep timer, also while it still loads. Then nothing starts by itself.
  let sponsors = { id: null, parts: [] }; // { from, until, length, done } in seconds.

  const { play } = HTMLMediaElement.prototype;
  HTMLMediaElement.prototype.play = function () {
    if (!wanted) return Promise.reject(new DOMException('Nothing chosen yet', 'NotAllowedError'));
    const started = play.call(this);
    // For the app's own notes: only the kind of refusal, never what was playing.
    started?.catch?.((error) => { if (error?.name !== 'AbortError') tell({ refused: `${this.tagName} ${error?.name}` }); });
    return started;
  };

  const style = document.createElement('style');
  style.textContent = `
    html, body { background: #000 !important; overflow: hidden !important; }
    body * { visibility: hidden !important; }
    #movie_player video, .caption-window, .caption-window * { visibility: visible !important; }
    #player-container-id {
      position: fixed !important; inset: 0 !important; width: 100vw !important; height: 100vh !important;
      max-width: none !important; margin: 0 !important; padding: 0 !important; z-index: 100000 !important;
    }
    #player, #movie_player { width: 100% !important; height: 100% !important; padding: 0 !important; }
    #movie_player video {
      left: 0 !important; top: 0 !important; width: 100vw !important; height: 100vh !important;
      object-fit: contain !important;
    }
    /* While the app's own buttons are there, captions move above them, or hide where there is no room. */
    .caption-window { transition: translate .18s ease-out, opacity .18s ease-out; }
    [data-raise] .caption-window { translate: 0 -58px; }
    @media (max-height: 300px) { [data-raise] .caption-window { translate: none; opacity: 0; } }
    [data-fill] #movie_player video { object-fit: cover !important; }`;
  document.documentElement.append(style);

  // Between two videos there is a moment without sound. On a locked iPhone, iOS takes that for the end
  // of the music and lets nothing start after it. A silent sound of our own fills that moment.
  const filler = window.Audio ? new window.Audio() : null;
  let fillerEnds;
  function fillGap() {
    if (!filler) return;
    if (!filler.src) {
      const wav = new Uint8Array(44 + 16000); // One second of nothing: 8000 samples of two bytes.
      const view = new DataView(wav.buffer);
      const text = (at, letters) => [...letters].forEach((c, i) => view.setUint8(at + i, c.charCodeAt(0)));
      text(0, 'RIFF'); view.setUint32(4, 16036, true); text(8, 'WAVEfmt '); view.setUint32(16, 16, true);
      view.setUint16(20, 1, true); view.setUint16(22, 1, true); view.setUint32(24, 8000, true);
      view.setUint32(28, 16000, true); view.setUint16(32, 2, true); view.setUint16(34, 16, true);
      text(36, 'data'); view.setUint32(40, 16000, true);
      filler.src = URL.createObjectURL(new Blob([wav], { type: 'audio/wav' }));
      filler.loop = true;
    }
    filler.play()?.catch(() => {});
    clearTimeout(fillerEnds);
    fillerEnds = setTimeout(endFiller, 45000); // Nothing came: don't keep the phone awake for nothing.
  }
  function endFiller() {
    clearTimeout(fillerEnds);
    filler?.pause();
  }

  // Heard again from the start, a part is jumped over again.
  function restart() {
    if (sponsors.id === wanted) sponsors.parts.forEach((p) => { p.done = false; });
    seek(0);
  }
  function load(id, start) {
    isOver = held = false;
    taken(false);
    isRunning = false;
    if (id !== wanted) sponsors = { id: null, parts: [] }; // Its own come from the app, and nothing counts as jumped over yet.
    wanted = id;
    fillGap();
    failedId = null;
    skipsFailures = false;
    const player = youTube();
    player.unMute?.();
    player.loadVideoById({ videoId: id, startSeconds: start || 0 });
  }
  const seek = (seconds) => {
    const { duration } = video() ?? {};
    if (wanted && seconds > duration - 0.5 && !youTube().getVideoData().isLive) return jumpToEnd();
    isOver = false;
    youTube()?.seekTo(seconds, true);
  };
  // Sent to its end, YouTube's player stops without a word, and later starts a video of its own. So it is never sent
  // there: the video is over here and now.
  function jumpToEnd() {
    isOver = true;
    if (!finish()) { youTube().pauseVideo(); endFiller(); }
  }
  const resume = () => {
    held = false;
    taken(false);
    if (video()?.ended || isOver) restart();
    youTube()?.playVideo();
  };

  // Channels can have a speed of their own.
  const hurry = (speed) => { if (speed) youTube()?.setPlaybackRate?.(speed); };

  // Moving on happens here and not in the app, because iOS may have put the app to sleep.
  function goNext() {
    const next = after.shift();
    if (!next) return false;
    const { id, start, speed } = next;
    const wasRefused = failedId === wanted;
    const v = video();
    if (!wasRefused) before = { id: wanted, start: v && !v.ended && !isOver && v.duration > 420 ? v.currentTime : 0, speed: v?.playbackRate };
    const over = isOver;
    const from = wanted;
    load(id, start);
    hurry(speed);
    skipsFailures = true;
    tell({ moved: id, from, skipped: wasRefused, ...(over && { over }) });
    return true;
  }
  function goBack() {
    if (isOver || video()?.ended) return resume(); // Nothing came after it, so it begins again.
    // Five seconds in, Previous means "from the start". A live stream has no start to go to.
    const isLive = !!youTube()?.getVideoData?.().isLive;
    // An opening that was jumped over doesn't count as heard.
    const opening = sponsors.id === wanted ? sponsors.parts.find((p) => p.done && p.from < 1)?.until ?? 0 : 0;
    if (isLive ? !before : !before || video()?.currentTime > opening + 5) return isLive ? undefined : restart();
    const { id, start, speed } = before;
    const from = wanted;
    before = null;
    load(id, start);
    hurry(speed);
    tell({ moved: id, from, back: true });
  }

  // The page must not hear that a video ended, or it opens its own next one.
  window.addEventListener('ended', (event) => {
    // If an ad ever gets through, its end is not the end of the video.
    if (!wanted || event.target !== video() || youTube().classList?.contains('ad-showing')) return;
    event.stopImmediatePropagation();
    finish();
  }, true);
  // The next one starts, or it stops here. Says whether it goes on.
  function finish() {
    if (sleepAtEnd) { sleepAtEnd = false; tell({ ended: true, id: wanted, slept: true }); return false; }
    if (mayMoveOn && goNext()) return true;
    tell({ ended: true, id: wanted });
    return false;
  }

  document.addEventListener('playing', (event) => {
    if (event.target === video()) endFiller();
    if (wanted && youTube()?.isMuted?.()) youTube().unMute();
  }, true);

  const captions = () => {
    const player = youTube();
    // Read from the video's own data: YouTube's captions part only knows them once captions are on.
    const all = player?.getPlayerResponse?.()?.captions?.playerCaptionsTracklistRenderer?.captionTracks ?? [];
    // One for each language: written by a person if there is one, else the automatic one.
    const list = all.filter((t, i) => i === all.findIndex((o) => o.languageCode === t.languageCode && o.kind !== 'asr')
      || (t.kind === 'asr' && !all.some((o) => o.languageCode === t.languageCode && o.kind !== 'asr')));
    const current = player?.getOption?.('captions', 'track')?.languageCode ?? '';
    return { list: list.map((t) => ({ code: t.languageCode, name: t.name?.simpleText ?? t.name?.runs?.map((r) => r.text).join('') ?? t.languageCode })), current };
  };

  window.quietPlayer = {
    load, seek, resume, goNext, goBack,
    beginAfresh: () => { beginsAfresh = true; },
    pause: () => { held = true; taken(false); youTube()?.pauseVideo(); endFiller(); },
    // Closed by the user: from here nothing may start by itself again.
    stop: () => { taken(false); youTube()?.pauseVideo(); endFiller(); wanted = before = null; after = []; },
    around: (previous, next, automatic) => { before = previous; after = next; mayMoveOn = automatic; },
    sleep: (at, atEnd) => { sleepAt = at; sleepAtEnd = atEnd; },
    // What was already jumped over stays done, so that a part you went back to plays.
    sponsors: (id, parts) => {
      const old = sponsors.id === id ? sponsors.parts.filter((p) => p.done) : [];
      sponsors = { id, parts: parts.map((p) => ({ ...p, done: old.some((o) => o.from <= p.from && p.until <= o.until) })) };
    },
    // Real time and video time together, to see how much sound was lost while leaving or returning.
    clock: () => {
      const v = video();
      return v && !v.paused && v.playbackRate === 1 ? [performance.now(), v.currentTime * 1000] : null;
    },
    goLive: () => {
      const player = youTube();
      if (player?.seekToLiveHead) player.seekToLiveHead(); else seek(player?.getDuration?.() ?? 0);
      resume();
    },
    raise: (on) => document.documentElement.toggleAttribute('data-raise', on),
    fill: (on) => document.documentElement.toggleAttribute('data-fill', on),
    speed: (rate) => youTube()?.setPlaybackRate(rate),
    quality: (name) => youTube()?.setPlaybackQualityRange(name, name),
    captions: (code) => {
      const player = youTube();
      player?.loadModule?.('captions');
      player?.setOption?.('captions', 'track', code ? { languageCode: code } : {});
    },
    options: () => {
      const player = youTube();
      return { captions: captions(), speed: player?.getPlaybackRate?.() ?? 1,
        qualities: player?.getAvailableQualityLevels?.() ?? [], quality: player?.getPlaybackQuality?.() ?? '' };
    },
  };

  // iOS presses Pause as well when another app, a call or Siri takes the sound, and then stops the video itself.
  // YouTube's player must not hear of that one: only a video that nobody asked to pause goes on by itself
  // when the other app is done. A real press leaves the video running, so that is how the two are told apart.
  let isRunning = false;
  let isTaken = false;
  // After Play in the car or on the lock screen, iOS kept showing Play while the video played, because the app had the
  // sound just before. Measured on an iPhone: a jump to the same place makes it look again.
  let beginsAfresh = false;
  let pressEnds;
  const background = () => window.__quietTubeBackground;
  function taken(value) { isTaken = value; background()?.taken(value); }
  function pausePressed() {
    if (isTaken) return;
    const really = () => { pressEnds = null; held = true; taken(false); youTube()?.pauseVideo(); endFiller(); tell({ pressed: 'pause' }); };
    if (!isRunning) return really();
    taken(true); // Until it is known, nothing may start it again.
    clearTimeout(pressEnds);
    pressEnds = setTimeout(really, 150);
  }
  document.addEventListener('pause', (event) => {
    if (event.target !== video()) return;
    isRunning = false;
    if (!pressEnds) return;
    clearTimeout(pressEnds);
    pressEnds = null;
    if (!background()?.byIOS(event.target)) { held = true; taken(false); return tell({ pressed: 'pause' }); }
    endFiller();
    tell({ interrupted: true });
  }, true);
  document.addEventListener('playing', (event) => {
    if (event.target !== video()) return;
    isRunning = true;
    if (!pressEnds) taken(false);
    if (!beginsAfresh) return;
    beginsAfresh = false;
    setTimeout(() => { const v = video(); if (v && !v.paused) v.currentTime = v.currentTime; }, 300);
  }, true);

  // Lock-screen and headphone buttons.
  if (window.MediaSession && navigator.mediaSession) {
    const buttons = {
      // The app hears about these at once, also while a video is still loading.
      play: () => { taken(false); resume(); tell({ pressed: 'play' }); },
      pause: pausePressed,
      nexttrack: goNext, previoustrack: goBack,
      seekto: ({ seekTime }) => seek(seekTime),
    };
    const setHandler = MediaSession.prototype.setActionHandler;
    MediaSession.prototype.setActionHandler = function () {};
    const install = () => {
      for (const name in buttons) setHandler.call(navigator.mediaSession, name, buttons[name]);
    };
    install();
    document.addEventListener('playing', install, true);
  }

  // Jumps over the parts you don't want, such as ads that are read out, once each: going back to one plays it.
  function skipSponsor() {
    const v = video();
    if (sponsors.id !== wanted || !v || v.paused || v.readyState < 3 || youTube().getVideoData().video_id !== wanted) return;
    const part = sponsors.parts.find((p) => !p.done && v.currentTime >= p.from && v.currentTime < p.until - 1);
    if (!part) return;
    part.done = true;
    // A different length means that the video was cut again, and the times are no longer right.
    if (part.length && Math.abs(part.length - v.duration) > 2) return;
    tell({ sponsor: part.from, until: part.until, at: v.currentTime });
    if (part.until < v.duration - 1.5) seek(part.until); else jumpToEnd();
  }

  // Tells the app what is going on, a few times a second, but only when something changed.
  let ready = false;
  let last = '';
  let place = -1; // Where it was, and since when.
  let since = 0;
  function report() {
    const player = youTube();
    if (!ready && player?.loadVideoById && player.getVideoData && window.ytcfg?.get('INNERTUBE_CONTEXT')) {
      ready = true;
      const { visitorData, clientVersion } = window.ytcfg.get('INNERTUBE_CONTEXT').client;
      tell({ ready, visitor: visitorData ?? '', version: clientVersion ?? '' });
    }
    if (!ready || !wanted) return;
    // YouTube stops by itself after hours without a touch. This says someone is still here.
    window._lact = Date.now();
    if (sleepAt && Date.now() >= sleepAt) {
      sleepAt = null;
      held = true;
      player.pauseVideo();
      endFiller();
      tell({ slept: true });
    }
    skipSponsor();
    const v = video();
    const answer = player.getPlayerResponse?.();
    const status = answer?.playabilityStatus;
    if (answer?.videoDetails?.videoId !== wanted && player.getVideoData().video_id !== wanted) return;
    if (status && status.status !== 'OK' && failedId !== wanted) {
      failedId = wanted;
      if (skipsFailures && !held && skipped < 5) {
        skipped++;
        if (goNext()) return;
      }
      skipped = 0;
      const extra = status.errorScreen?.playerErrorMessageRenderer?.subreason;
      const detail = extra?.simpleText ?? extra?.runs?.map((run) => run.text).join('') ?? '';
      tell({ failed: wanted, reason: status.reason ?? '', detail });
      return;
    }
    if (!v) return;
    if (!v.paused && v.currentTime > 0 && v.readyState > 2) skipped = 0;
    // Neither paused nor out of data, but standing still: that is waiting too, and the app then loads it again.
    if (v.paused || v.ended || v.currentTime !== place) { place = v.currentTime; since = Date.now(); }
    const isStuck = Date.now() - since > 3000;
    const buffered = v.buffered.length ? v.buffered.end(v.buffered.length - 1) : 0;
    const state = {
      id: wanted, time: v.currentTime, length: Number.isFinite(v.duration) ? v.duration : 0, buffered,
      paused: v.paused, held, waiting: !v.paused && (v.readyState < 3 || isStuck), wide: v.videoWidth, high: v.videoHeight,
      live: !!player.getVideoData().isLive, behind: player.isAtLiveHead?.() === false,
    };
    const text = JSON.stringify(state);
    if (text === last) return;
    last = text;
    tell({ state });
  }
  setInterval(report, 200);
  for (const type of ['play', 'playing', 'pause', 'seeked', 'waiting', 'loadedmetadata'])
    document.addEventListener(type, report, true);
})();
