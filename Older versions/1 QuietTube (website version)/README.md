# QuietTube

YouTube for your own iPhone, without ads, and it keeps playing with the phone locked or in another app.
It shows YouTube's normal mobile site full screen. Private use only: not for the App Store.

## Install or update

Unlock the iPhone, then run `./install.sh`.
The current signing profile ends on 6 July 2027. Run it again around then to renew.

## If ads come back or videos stop starting

YouTube changed something. The parts to update:

| File | Job |
|---|---|
| `QuietTube/adblock.js` | Removes ad data, and asks for videos without an ad slot (`NO_AD_SLOT`) so they start at once |
| `QuietTube/ad-rules.json` | Blocks ad addresses and hides ad boxes |
| `QuietTube/GaplessBackground.swift` | Stops iOS from pausing the sound when you lock or leave |
| `QuietTube/background.js` | Lock-screen buttons, automatic next video, and restarting the sound if iOS pauses it anyway |
| `QuietTube/page.js` | Full screen, sound on by default, hides "Open App", app-like touch, header colour |
| `QuietTube/AppFeel.swift` | Launch screen, 120 Hz, keeps prepared ad rules between launches |
| `QuietTube/YouTubeViewController.swift` | The app itself: one web view, YouTube links only |

Current rules to compare with: `quick-fixes.txt` in github.com/uBlockOrigin/uAssets.

## Icon

Drawn by `swift Design/make-icon.swift` (light, dark and tinted).

## Tests

`node --test Tests/*.mjs`

In the simulator the app is always muted, unless launched with `QT_SOUND=1`. The other test switches are in `TestSupport.swift`.
The simulator can't show YouTube's newest video format, so test builds ask for the basic one.

The project file is generated from `project.yml` with `xcodegen generate`.
