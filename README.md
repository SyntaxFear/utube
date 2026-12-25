<p align="center"><img src="docs/media/icon.png" width="120" alt="UTube icon"></p>
<h1 align="center">UTube</h1>
<p align="center"><b>A calm iPhone player for YouTube and your own music.</b><br>
No ads, keeps playing with the phone locked, and can be controlled from your Home Screen.</p>
<p align="center">
<img src="https://img.shields.io/badge/iPhone-iOS%2026.1%2B-black?logo=apple" alt="iOS 26.1 or later">
<img src="https://img.shields.io/badge/version-3.11-e0102c" alt="Version 3.11">
<img src="https://img.shields.io/badge/Swift-SwiftUI-f05138?logo=swift&logoColor=white" alt="Made with SwiftUI">
<img src="https://img.shields.io/badge/use-private-555" alt="Private use">
</p>

<p align="center"><img src="docs/media/demo.gif" width="300" alt="Screen recording of UTube"></p>
<p align="center"><sub>Playing a song, the equalizer, and both widgets. <a href="docs/media/demo.mp4">Watch it as a video</a>.</sub></p>

> [!IMPORTANT]
> UTube is a personal project for its owner's own iPhone. It isn't in the App Store and isn't made by or connected to YouTube or Google.

**On this page:** [What is it?](#what-is-it) · [What it can do](#what-it-can-do) · [How to use it](#how-to-use-it) · [How it works](#how-it-works) · [Privacy](#your-privacy) · [Questions](#questions-and-answers) · [For developers](#for-developers)

## What is it?

Think of a radio that plays exactly what you want and never interrupts you. You search for a video or song, press play, put the phone in your pocket, and it keeps going.

| You want to… | With UTube |
|---|---|
| Listen with the screen off | Just lock the phone. The sound goes on, and so does the next song |
| Watch without ads | Ads are removed, and spoken sponsor parts are skipped |
| Change the song quickly | Press a button on the widget. No need to open the app |
| Listen without internet | Add your own music files to the **Offline** tab |
| Fall asleep to music | Set the sleep timer. It stops by itself |

## What it can do

### 🎵 Play videos and music
- Plays with the phone **locked** or while you use other apps
- **Up next** list that you can change, plus automatic next video
- Speed, captions, picture quality and full screen
- Skips **sponsor parts** inside videos, with an Undo button
- Hold the picture to play at double speed, tap twice to jump 10 seconds

### 🏠 Find things easily
- **Home** with topics, **Following** for your channels, and **Search**
- No Shorts anywhere
- Sign in to YouTube if you like: playlists, likes, Watch later and subscriptions. It works without an account too

### 📱 Widgets
Two styles, each in four sizes. The buttons work without opening the app.

<p align="center"><img src="docs/media/widget-controls.png" width="230" alt="Music controls widget"> <img src="docs/media/widget-classic.png" width="230" alt="Classic player widget, white"> <img src="docs/media/widget-classic-black.png" width="230" alt="Classic player widget, black"></p>

- **Music controls:** play, pause, next, previous, 15 seconds back or ahead, sleep timer, speed and Up next
- **Classic player:** a small screen and a click wheel, like music players from the 2000s. White in light mode, black in dark mode

### 🎧 Offline
<p align="center"><img src="docs/media/offline.png" width="230" alt="Offline tab"> <img src="docs/media/player.png" width="230" alt="The big player"> <img src="docs/media/equalizer.png" width="230" alt="Equalizer"></p>

- Add your own **MP3, M4A, FLAC or WAV** files and play them anywhere
- **Equalizer** with 10 sliders and ready-made sounds such as Bass boost, Voice and Rock
- Shuffle, repeat, speed and sleep timer
- **Download** under a video keeps its sound for offline. It is still experimental and may fail for some videos

### 🚗 In the car
<p align="center"><img src="docs/media/car.png" width="230" alt="In the car settings"></p>

When the iPhone connects to CarPlay or the car's Bluetooth, UTube can **play by itself**, or ask first: **Continue**, **Start again** or **Not now**. Music that is already playing just goes on. The car's Play, Next and Previous buttons work without opening the app, also after a long pause. This has not been tried in a real car yet.

### 😴 Small things that help
- **Sleep timer:** after some minutes, or when the song ends
- **Soft taps:** you feel the main buttons under your finger
- **Dark mode**, larger text and VoiceOver

## How to use it

1. **Get it:** open the TestFlight app on the iPhone, accept the invitation and tap **Install**.
2. **Play something:** open **Search**, type a name and tap a video.
3. **Lock the phone:** the sound goes on.
4. **Add a widget:** hold the UTube icon and pick a size. For the Classic player, hold an empty spot, then **Edit → Add Widget → UTube** and swipe.
5. **Add your own music:** open **Offline** and tap **+**.
6. **Use it in the car:** open **You → ⋯ → In the car** and follow the steps there.

> [!TIP]
> The biggest widget needs an empty Home Screen page.

## How it works

No technical words needed:

1. You choose a video. UTube asks YouTube for it, like the YouTube website does.
2. YouTube's own player plays it, but UTube shows only the picture with its own buttons.
3. Ads are taken out before they start.
4. When a video ends, UTube starts the next one, even with the phone locked.
5. UTube writes a small note about what is playing. The widgets read that note, so they always show the right song.

```mermaid
flowchart TB
  You([You press Play]) --> App[UTube]
  App --> YT[(YouTube)]
  App --> Files[(Your music files)]
  App --> Sound([Sound])
  App <-->|"song and buttons"| Widget[Widgets]
```

## Your privacy

- UTube has **no server of its own**, no tracking and no ads.
- Your history, searches and music stay **on the iPhone**.
- You type your password only on **Google's own page**. UTube never sees or stores it.
- YouTube knows which videos are played, as on its website.
- To skip sponsor parts, UTube asks the open project SponsorBlock. It sends only a small scrambled piece of the video's name.

## Questions and answers

<details><summary><b>Do I need a YouTube account?</b></summary><br>No. You only need one for your playlists, likes and subscriptions.</details>
<details><summary><b>Why does the equalizer not work for YouTube videos?</b></summary><br>Apple doesn't give apps the sound of streamed video, so it can only change your own music and downloaded sound.</details>
<details><summary><b>Why don't the widget buttons vibrate?</b></summary><br>Apple doesn't allow it. The buttons shrink under your finger instead.</details>
<details><summary><b>A widget button did nothing. Why?</b></summary><br>Right after you return to the Home Screen, a widget needs about two seconds to wake up. Tap again.</details>
<details><summary><b>Will it stop working one day?</b></summary><br>It can. If YouTube changes something, a list or the player may need an update. A TestFlight version also ends after 90 days, and then a new one is needed.</details>

## For developers

| Page | What it is about |
|---|---|
| [How it is built](docs/TECHNICAL.md) | Structure, building, tests, and what to do when something breaks |
| [What changed](CHANGELOG.md) | Every version |
| [Security](SECURITY.md) | How sign-in is protected |

```sh
xcodegen generate   # make the Xcode project
./install.sh        # put it on your iPhone
./testflight.sh     # send it to TestFlight
```

## Thanks and rights

Sponsor times come from [SponsorBlock](https://sponsor.ajay.app) (data under CC BY-NC-SA 4.0). YouTube is a trademark of Google LLC. iPhone and CarPlay are trademarks of Apple Inc.

© 2026 Levan Parastashvili. All rights reserved. See [LICENSE](LICENSE).
