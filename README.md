# QuietTube 2

A real iPhone app for YouTube: its own Home, Following, Offline, You, Search and player screens. No ads, and it keeps
playing with the phone locked or in another app. Works without an account; you can sign in to YouTube in the You tab. Private use only: not for the App Store.
The first QuietTube (`../QuietTube`) shows YouTube's website instead; both can be installed together.

## Install or update

Unlock the iPhone, then run `./install.sh`.
The current signing profile ends on 6 July 2027. Run it again around then to renew.

## How it works

- Lists, search, comments and channels come straight from the service YouTube's own mobile site uses (`App/Data/YouTube.swift`).
- Videos play in YouTube's own player, inside a hidden web page that shows only the picture (`App/Player`, `App/Web`).
  The page loads once when the app opens, so each video after that starts in about a second.
- Offline plays your own music files with the app's own player and a 10-band equalizer (`App/Offline`). The files are in the
  app's folder in the Files app. It takes nothing from YouTube. The equalizer can't work for YouTube's player: iOS gives apps
  no sound from streamed video.
- Signed in, the app can like, subscribe and save to playlists (`App/Data/YouTubeAccount.swift`). The password only goes into
  Google's own page; the sign-in cookie stays in the phone's web storage (`App/Data/Account.swift`).
- Followed channels, history and searches are kept only on the phone (`library.json`). Home recommendations come from
  YouTube, based on what this app has played (an anonymous visitor name, no account).

