<p align="center"><img src="docs/media/icon.png" width="120" alt="UTube icon"></p>
<h1 align="center">UTube</h1>
<p align="center"><b>A calm iPhone player for YouTube and your own music.</b><br>
No ads, keeps playing with the phone locked, and can be controlled from your Home Screen.</p>
<p align="center">
<a href="https://testflight.apple.com/join/z14XV5EZ"><img src="https://img.shields.io/badge/TestFlight-Get%20the%20app-0d96f6?logo=apple&logoColor=white" alt="Get the app on TestFlight"></a>
<img src="https://img.shields.io/badge/iPhone-iOS%2026.1%2B-black?logo=apple" alt="iOS 26.1 or later">
<img src="https://img.shields.io/badge/version-3.12-e0102c" alt="Version 3.12">
<img src="https://img.shields.io/badge/Swift-SwiftUI-f05138?logo=swift&logoColor=white" alt="Made with SwiftUI">
</p>

<h3 align="center"><a href="https://testflight.apple.com/join/z14XV5EZ">➜ Get UTube on TestFlight</a></h3>
<p align="center"><sub><a href="https://utube-player.vercel.app">Website</a> · <a href="https://utube-player.vercel.app/support">Help</a> · <a href="CHANGELOG.md">What changed</a></sub></p>

<p align="center"><img src="docs/media/demo.gif" width="300" alt="Screen recording of UTube"></p>
<p align="center"><sub>Playing a song, the equalizer, and both widgets. <a href="docs/media/demo.mp4">Watch it as a video</a>.</sub></p>

> [!IMPORTANT]
> UTube is a personal project, shared as a test version. It isn't in the App Store and isn't made by or connected to YouTube or Google.

**On this page:** [What is it?](#what-is-it) · [Get the app](#get-the-app) · [First steps](#first-steps) · [All features](#all-features) · [Taps and swipes](#taps-and-swipes) · [How it works](#how-it-works) · [Privacy](#your-privacy) · [What it can't do](#what-it-cant-do) · [Questions](#questions-and-answers) · [For developers](#for-developers)

## What is it?

Think of a radio that plays exactly what you want and never interrupts you. You search for a video or song, press play, put the phone in your pocket, and it keeps going.

| You want to… | With UTube |
|---|---|
| Listen with the screen off | Just lock the phone. The sound goes on, and so does the next song |
| Watch without ads | Ads are removed, and spoken sponsor parts are skipped |
| Never see some channels, words or AI videos | Block them, and YouTube's lists come without them |
| Change the song quickly | Press a button on the widget. No need to open the app |
| Listen without internet | Add your own music files to the **Offline** tab |
| Listen in the car | Use the car's own Play, Next and Previous buttons |
| Fall asleep to music | Set the sleep timer. It stops by itself |

## Get the app

You need an iPhone with **iOS 26.1 or later**. It's free.

1. Install Apple's [TestFlight](https://apps.apple.com/app/testflight/id899247664) app.
2. Open **[the UTube link](https://testflight.apple.com/join/z14XV5EZ)** on the iPhone.
3. Tap **Accept**, then **Install**.

> [!NOTE]
> Right now TestFlight gives you version **3.9**. Everything marked 🆕 below was made after it and comes with the next test versions. A test version works for 90 days; TestFlight then offers a newer one, if there is one.

## First steps

1. **Play something:** open **Search**, type a name and tap a video.
2. **Lock the phone:** the sound goes on.
3. **Add a widget:** hold an empty spot on the Home Screen, then **Edit → Add Widget → UTube**, and swipe to pick one.
4. **Add your own music:** open **Offline** and tap **+**.
5. **Sign in, if you like:** open **You** and tap **Sign in to YouTube**.
6. **Use it in the car:** open **You → ⋯ → In the car** and follow the steps there.

## All features

The app has five tabs: **Home**, **Following**, **Offline**, **You** and **Search**.

### 🏠 Find something to play
- **Home:** videos you may like, and ready topics such as Music, News, Podcasts, Football and Cooking
- **Search:** videos, channels and playlists, with suggestions while you type. Your last 20 searches are kept
- **Following:** the newest videos of your channels in one list. You can follow channels without an account
- **Channel pages** with videos, live streams and playlists. **Playlists** can be played in order or shuffled
- **No Shorts** anywhere

### ▶️ Play videos
- **Keeps playing** with the phone locked or while you use other apps
- **No ads**, and **sponsor parts** inside videos are skipped, with an Undo button
- **Up next:** hold a video to put it next or last in line. Change the order or take videos out with **Edit**
- **Next video by itself**, which you can switch off
- **Speed** from 0.5× to 2×, **captions**, **picture quality** and full screen
- **Live streams**, with a button that jumps back to live
- **Goes on where you stopped** in videos longer than 7 minutes
- Description, comments, similar music and more videos under the player
- 🆕 Music **comes back by itself** after another app, a call or Siri had the sound

### 🧭 Your rules
You decide what you see, not YouTube. Your choices are under **You → ⋯ → Your rules**, and stay on your iPhone.
- 🆕 **Block a channel:** hold one of its videos and tap **Block channel**. It disappears from Home, Following, Search and suggestions, and never plays by itself. **Undo** is there for a few seconds
- 🆕 **Block words:** videos with such a word in the title or the channel's name are gone. Only whole words count, and `prank*` also hides "pranks"
- 🆕 **Hide AI videos** that YouTube labels as made with AI. YouTube labels only some of them
- 🆕 **Channel groups:** make groups such as Music or News on top of **Following**, and see only their new videos
- 🆕 **Keep for channel:** the player's settings remember speed, captions and quality for one channel, so podcasts can play at 1.5× and music as usual
- 🆕 **Skip parts:** besides sponsors also intros, endings, self-promotion, "subscribe" reminders and non-music parts of songs. They are off at first. Switch them on in Your rules or in the player's settings
- What you open yourself is never changed: playlists, history, your queue and a channel's own page

### 🎧 Your own music, without internet
<p align="center"><img src="docs/media/offline.png" width="230" alt="Offline tab"> <img src="docs/media/player.png" width="230" alt="The big player"> <img src="docs/media/equalizer.png" width="230" alt="Equalizer"></p>

- Add **MP3, M4A, AAC, FLAC, WAV or AIFF** files, or a whole folder. You can also put them in the **UTube** folder of the Files app
- **Equalizer** with 10 sliders and 10 ready-made sounds: Flat, Bass boost, Less bass, Treble boost, Voice, Rock, Pop, Electronic, Classical and Quiet listening
- **Shuffle**, repeat all or one song, speed, and a button to choose the speaker
- **Sort** by newest, title or artist, and share or delete songs
- **Download** under a video keeps its sound for offline. It is still experimental and may fail for some videos

### 📱 Widgets
Two styles for the Home Screen. The buttons work without opening the app.

<p align="center"><img src="docs/media/widget-controls.png" width="230" alt="Music controls widget"> <img src="docs/media/widget-classic.png" width="230" alt="Classic player widget, white"> <img src="docs/media/widget-classic-black.png" width="230" alt="Classic player widget, black"></p>

- **Music controls:** play, pause, next, previous, 15 seconds back or ahead, sleep timer, speed and Up next. Bigger sizes show more buttons
- **Classic player:** a small screen and a click wheel, like music players from the 2000s. White in light mode, black in dark mode
- **Sizes:** small, medium and large, and extra large on iOS 27. The biggest one needs an empty Home Screen page
- Music controls also has two small widgets for the **Lock Screen**, which open the app and go on

### 🚗 In the car
Works with **CarPlay** and 🆕 with cars that only have **Bluetooth**. Under **You → ⋯ → In the car** you choose what happens when the car connects:

| Choice | What happens |
|---|---|
| **Do nothing** | Press Play in the car when you want music |
| **Ask me** | UTube asks: Continue, Start again or Not now |
| 🆕 **Play by itself** | Your last video or song goes on |

- For the last two, the iPhone's Shortcuts app needs a small automation, made once. UTube gives you the text to paste, and the steps
- Music that is already playing just goes on, also when it comes from another app
- 🆕 **On the phone?** UTube waits until you hang up, and starts then if you are still in the car. The question waits too
- 🆕 Play, Next and Previous in the car, on the Lock Screen and on headphones also work after a long pause, or when iOS has closed the app
- This has not been tried in a real car yet

### 👤 With your YouTube account
Signing in is optional. It adds:
- Your **playlists**, **Liked videos**, **Watch later** and **subscriptions**
- **Like**, **Dislike**, **Subscribe**, **Save** to a playlist, and new playlists
- Home shows what YouTube recommends to you

### 😴 Small things that help
- **Sleep timer:** 15, 30, 45 or 60 minutes, or when the video or song ends
- **History** by day, kept on the phone. Swipe to remove one video, or clear it all
- **Soft taps:** you feel the main buttons under your finger
- **Dark mode**, larger text and VoiceOver
- 🆕 Without internet, your **Offline music** is one tap away

## Taps and swipes

| Do this | What happens |
|---|---|
| Tap the video | Shows or hides the buttons |
| Tap twice on the left or right side | 10 seconds back or ahead. Keep tapping for more |
| Hold the video | Double speed until you let go |
| Swipe up on the video | Full screen |
| Swipe down | Leaves full screen, or makes the player small |
| Pinch in full screen | Fills the whole screen with the picture |
| Tap the small player, or swipe it up | Opens the big one |
| Swipe the small player down | Stops and closes it |
| Hold a video in a list | Play next or last, download, save, go to its channel, follow it, put it in a group, block it, share |

## How it works

No technical words needed.

**When you play a video**

1. You choose a video. UTube asks YouTube for it, like the YouTube website does.
2. YouTube's own player plays it, but UTube shows only the picture with its own buttons.
3. Ads are taken out before they start.
4. UTube asks SponsorBlock, an open project, where the ads that people read out are in this video, and jumps over the parts you don't want.
5. When a video ends, UTube starts the next one, even with the phone locked.

**When you play your own music**

The files are on your iPhone, and UTube plays them with its own player. That is why the equalizer works here and needs no internet.

**When you press a button outside the app**

UTube writes a small note about what is playing. The widgets read that note, so they show the right song. Their buttons wake UTube in the background, and it does what you pressed.

```mermaid
flowchart TB
  You([You press Play]) --> App[UTube]
  App --> YT[(YouTube)]
  App --> Files[(Your music files)]
  App --> Sound([Sound])
  App <-->|"song and buttons"| Widget[Widgets]
  Car[Car, headphones, Lock Screen] -->|buttons| App
```

Only one thing plays at a time: a video or your own music.

## Your privacy

- UTube has **no server of its own**, no tracking and no ads.
- Your history, searches, followed channels and music stay **on the iPhone**.
- You type your password only on **Google's own page**. UTube never sees or stores it.
- YouTube knows which videos are played, as on its website. If you sign in, they also count in your YouTube history.
- SponsorBlock gets only a small scrambled piece of the video's name, so it can't tell which video you play.
- With **Hide AI videos** on, UTube asks YouTube about the videos in your lists, without your account. With it off, it asks nothing.
- Your rules, groups and settings per channel stay **on the iPhone** and change nothing on your YouTube account.
- TestFlight is made by Apple. It shows the developer how often a test version is opened and when it crashes.

More on the [privacy page](https://utube-player.vercel.app/privacy).

## What it can't do

- **Find every AI video.** It only knows what YouTube has labelled
- **Change the sound of YouTube videos.** Apple doesn't give apps the sound of streamed video, so the equalizer is only for your own music and downloaded sound
- **Show its own screen in the car.** You see the car's normal Now Playing screen
- **Write comments.** You can only read them
- **Run on iPad or Android.** It is made for iPhone

## Questions and answers

<details><summary><b>Do I need a YouTube account?</b></summary><br>No. You only need one for your playlists, likes and subscriptions.</details>
<details><summary><b>Does it cost anything?</b></summary><br>No. There is nothing to buy and no subscription.</details>
<details><summary><b>Why isn't it in the App Store?</b></summary><br>It is a personal project. TestFlight, Apple's app for test versions, is enough to share it.</details>
<details><summary><b>Why don't the widget buttons vibrate?</b></summary><br>Apple doesn't allow it. The buttons shrink under your finger instead.</details>
<details><summary><b>A widget button did nothing. Why?</b></summary><br>Right after you return to the Home Screen, a widget needs about two seconds to wake up. Tap again.</details>
<details><summary><b>What happens to my music if I delete the app?</b></summary><br>The files inside UTube are deleted with it. Keep a copy elsewhere, for example in iCloud Drive.</details>
<details><summary><b>Will it stop working one day?</b></summary><br>It can. If YouTube changes something, a list or the player may need an update. A TestFlight version also ends after 90 days, and then a new one is needed.</details>
<details><summary><b>Something doesn't work. Where do I say it?</b></summary><br>Take a screenshot in the app and share it as beta feedback, or <a href="https://github.com/SyntaxFear/utube/issues/new/choose">open an issue</a> here.</details>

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

Sponsor times come from [SponsorBlock](https://sponsor.ajay.app) (data under CC BY-NC-SA 4.0). YouTube is a trademark of Google LLC. iPhone, CarPlay and TestFlight are trademarks of Apple Inc.

© 2026 Levan Parastashvili. All rights reserved. You can read the code here, but it isn't open source. See [LICENSE](LICENSE).
