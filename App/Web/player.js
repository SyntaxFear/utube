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

