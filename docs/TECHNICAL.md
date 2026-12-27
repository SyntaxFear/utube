# How UTube is built

For developers. The [README](../README.md) explains the app in simple words.

## The big picture

```mermaid
flowchart TB
  subgraph iPhone
    Screens["Screens<br/>(SwiftUI)"] --> Player["Video player<br/>(hidden web page)"]
    Screens --> Songs["Offline player<br/>+ equalizer"]
    Widgets["Widgets"] -->|buttons| Remote["Widget remote"]
    Car["CarPlay question"] --> Remote
    Remote --> Player
    Remote --> Songs
    Player -->|what plays now| Note["Small shared note"]
    Songs --> Note
    Note --> Widgets
  end
  Screens -->|lists, search| YouTube[(YouTube)]
  Player -->|video| YouTube
  Player -->|sponsor times| SB[(SponsorBlock)]
```

| Folder | What is inside |
|---|---|
| `App/Data` | Lists, search, account and history |
| `App/Player`, `App/Web` | The video player and the scripts of its page |
| `App/Offline` | Music files, their player and the equalizer |
| `App/Screens` | Everything you see |
| `App/Shared` | Used by both the app and the widgets |
| `Widget` | The two widgets |
| `Tests` | All tests |
| `Design` | Icon, icon ideas and store pictures |
| `Older versions` | How the app looked before |

Made with Swift and SwiftUI for iOS 26.1 or later. No outside libraries.

## How it works

- Lists, search, comments and channels come straight from the service YouTube's own mobile site uses (`App/Data/YouTube.swift`).
- Videos play in YouTube's own player, inside a hidden web page that shows only the picture (`App/Player`, `App/Web`).
  The page loads once when the app opens, so each video after that starts in about a second.
- The sleep timer (`App/SleepTimer.swift`) counts in the app and in YouTube's page, so it also works on a locked phone.
- **Your rules** (`App/Data/Rules.swift`) are one value in the library file. `App/Data/Sieve.swift` is the only place that decides
  what may be shown: every `Feed` and the player's suggestions go through it. Lists that you open yourself use `Feed(sieve: nil)`
- Lists don't say which videos are made with AI, only a video's own page does. `AILabels` asks for that one line (about 150 bytes),
  without the account, at most 30 at a time, before a list shows them. Answers are kept in the caches folder
- Ads read out inside videos, and other parts, are skipped with times from the open project SponsorBlock (`App/Data/Sponsors.swift`; data CC BY-NC-SA 4.0,
  sponsor.ajay.app). It only gets four letters of a scrambled video name. Switch it off under the gear in the player.
- The widgets (`Widget`: Music controls and Classic player) read one small note about what played last, shared through the keychain (`App/Shared/Latest.swift`). Their buttons are in
  `App/Shared/MusicButtons.swift` and `App/WidgetRemote.swift`. The question in the car is in `App/InTheCar.swift`.
- Buttons outside the app (car, lock screen, headphones): while a video plays they belong to YouTube's page. iOS puts that page to sleep
  soon after a pause and never wakes it for a button, so then the app takes them over (`App/Player/PausedCard.swift`).
- Nothing starts by itself during a call (`PhoneCalls`, CallKit). When the car connects in a call, `App/InTheCar.swift` waits: a silence
  beside the call keeps the app awake, because iOS tells a sleeping app nothing about the end of a call. If iOS refuses that, UTube asks
  with a notification. Try it in the simulator with `QT_CALL=0-40 QT_CAR=1 QT_DO="5 car"`
- When another app, a call or Siri takes the sound, iOS sends the page a normal Pause first. `App/Web/player.js` tells it from yours, and
  `App/Player/SoundBreak.swift` goes on when the other one is done.
- Offline plays your own music files with the app's own player and a 10-band equalizer (`App/Offline`). The files are in the
  app's folder in the Files app. YouTube sound saved with Download is separate (`App/Offline/YouTubeOffline.swift`). The equalizer can't work for YouTube's player: iOS gives apps
  no sound from streamed video.
- Signed in, the app can like, subscribe and save to playlists (`App/Data/YouTubeAccount.swift`). The password only goes into
  Google's own page; the sign-in cookie stays in the phone's web storage (`App/Data/Account.swift`).
- Followed channels, history and searches are kept only on the phone (`library.json`). Home recommendations come from
  YouTube, based on what this app has played (an anonymous visitor name, no account).

## Build it

You need a Mac with Xcode 27, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and Node.js.

| To do this | Run this |
|---|---|
| Make the Xcode project again | `xcodegen generate` |
| Put the app on an unlocked iPhone nearby | `./install.sh` |
| Send a build to TestFlight | Raise `CURRENT_PROJECT_VERSION` in `project.yml`, then `./testflight.sh` |

The signing profile for `install.sh` ends on 6 July 2027. A TestFlight build works for 90 days.
`./testflight.sh` sends a build only to the owner's group, Personal. The public link belongs to the group Friends: send that build with
`./testflight.sh store`, add it to the group, and Apple checks it first. The app is not meant for the App Store: **never press "Add for Review".**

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
- `Tests/screens.sh <simulator> <folder>`: uses the app like a person and saves a picture of every case in `docs/plans`

In the simulator the app is always muted. The test switches are in `App/TestSupport.swift`.
The icon is the picture `Design/icon/chosen.png`; `swift Design/make-icon.swift` makes its dark and launch versions. The project file comes from `project.yml` with `xcodegen generate`.
