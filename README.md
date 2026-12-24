# UTube

A real iPhone app for YouTube: its own Home, Following, Offline, You, Search and player screens. No ads, and it keeps
playing with the phone locked or in another app. Works without an account; you can sign in to YouTube in the You tab. Private use only: not for the App Store.
Earlier versions are in `Older versions`.

## Install or update

Unlock the iPhone, then run `./install.sh`.
The current signing profile ends on 6 July 2027. Run it again around then to renew.

TestFlight (app "UTube App", id 6851792565, internal group "Personal"): raise the build number in `project.yml`, then run `./testflight.sh`.
Never press "Add for Review": the app is for private use. Store pictures are in `Design/store`.

## How it works

- Lists, search, comments and channels come straight from the service YouTube's own mobile site uses (`App/Data/YouTube.swift`).
- Videos play in YouTube's own player, inside a hidden web page that shows only the picture (`App/Player`, `App/Web`).
  The page loads once when the app opens, so each video after that starts in about a second.
- The sleep timer (`App/SleepTimer.swift`) counts in the app and in YouTube's page, so it also works on a locked phone.
- Ads read out inside videos are skipped with times from the open project SponsorBlock (`App/Data/Sponsors.swift`; data CC BY-NC-SA 4.0,
  sponsor.ajay.app). It only gets four letters of a scrambled video name. Switch it off under the gear in the player.
- The widgets (`Widget`: Music controls and Classic player) read one small note about what played last, shared through the keychain (`App/Shared/Latest.swift`). Their buttons are in
  `App/Shared/MusicButtons.swift` and `App/WidgetRemote.swift`. The question in the car is in `App/InTheCar.swift`.
- Offline plays your own music files with the app's own player and a 10-band equalizer (`App/Offline`). The files are in the
  app's folder in the Files app. YouTube sound saved with Download is separate (`App/Offline/YouTubeOffline.swift`). The equalizer can't work for YouTube's player: iOS gives apps
  no sound from streamed video.
- Signed in, the app can like, subscribe and save to playlists (`App/Data/YouTubeAccount.swift`). The password only goes into
  Google's own page; the sign-in cookie stays in the phone's web storage (`App/Data/Account.swift`).
- Followed channels, history and searches are kept only on the phone (`library.json`). Home recommendations come from
  YouTube, based on what this app has played (an anonymous visitor name, no account).

## If something stops working

| What you see | Look at |
|---|---|
| A list or screen is empty | Run `Tests/check.sh`. It names the broken list; fix it in `App/Data/Reader.swift` |
| Ads are back, or videos start after 10 seconds | `App/Web/adblock.js` (same file as in the first QuietTube), `App/Web/ad-rules.json` |
| Videos don't start at all, or controls do nothing | `App/Web/player.js` |
| Sound stops when you lock or leave | `App/Player/GaplessBackground.swift`, `App/Web/background.js` |

Ad rules to compare with: `quick-fixes.txt` in github.com/uBlockOrigin/uAssets.

## Tests

- `node --test Tests/*.mjs`: ad removal, background playing, player page
- `Tests/Player` (in Xcode: Product > Test): what plays next, internet drops, history, playlists
- `Tests/phone-timings.sh`: how fast videos started on the real iPhone (numbers only)
- `Tests/check.sh`: asks the real YouTube for every list and checks it can be read

In the simulator the app is always muted. The test switches are in `App/TestSupport.swift`.
The icon is the picture `Design/icon/chosen.png`; `swift Design/make-icon.swift` makes its dark and launch versions. The project file comes from `project.yml` with `xcodegen generate`.
