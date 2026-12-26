You are helping me with my own iPhone app, UTube. It is a personal project, shared through TestFlight, not for the App Store.

PROJECT
- Folder: /Volumes/Personal/Projects/UTube (read README.md first)
- SwiftUI, Swift 5 mode, iOS 26.1 or newer, no outside packages
- project.yml makes the Xcode project: run "xcodegen generate" after adding or removing files
- ./install.sh builds the app and installs it on my iPhone

WHAT THE APP DOES NOW
- Tabs: Home, Following, Offline, You, Search
- Plays YouTube videos without ads, also with the phone locked
- Optional YouTube sign-in: like, subscribe, save to playlists
- Offline: plays my own music files, with a 10-band equalizer

WHERE THINGS ARE
- App/UTubeApp.swift: start of the app, connects the parts
- App/Data: YouTube lists, account, history and followed channels
- App/Player: the YouTube player and its state
- App/Web: scripts for the player page
- App/Offline: my music files, their player, the equalizer
- App/Screens: all screens
- Tests: automatic tests

RULES
- Explain your plan in simple words and wait for my OK before changing files.
- Change as little as possible. Keep the code simple and in the style that is there.
- Only one player may play at a time: YouTube or my own music.
- Do not break playing with the phone locked, or Next on the lock screen.
- Keep the look: native iOS, small controls, transparent top, no blurred bars.
- Tests must never play sound out loud.
- Never log or send my sign-in cookies anywhere.
- After each change run: node --test Tests/*.mjs, and the UTube tests in Xcode. Tell me honestly what failed.

WHAT I WANT
[write your wish here]
