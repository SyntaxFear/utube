# UTube 3.12 "Your rules": plan

> **For agentic workers:** work through this task by task, test first (superpowers:executing-plans). Tick a box only when its test and its screenshot exist.

**Goal:** you decide what you see: block channels and words, hide AI videos, group your channels, keep settings per channel, and skip more than sponsors.

**Architecture:** everything you choose is one value, `Rules`, kept in the library file on the phone. One gate, `Sieve`, answers "may this be shown?" for every list and for what plays next. Lists that you open yourself (a channel's page, a playlist, history, the queue, Offline) are never changed.

**Tech stack:** Swift 5 mode, SwiftUI, iOS 26.1+, no outside packages. SponsorBlock for the parts to skip.

---

## What was measured first (27 December 2026)

| Question | Answer | What follows from it |
|---|---|---|
| Do lists say that a video is AI? | No, only the video's own page does | Each video has to be asked about once, and the answer is kept |
| How heavy is asking? | 127–603 bytes with `fields=`, 20 videos in 1.0 s | Fine while a list loads; wait 3 s at most |
| Does the section "How this was made" mean AI? | **No.** Of 256 videos it said "Auto-dubbed" 63 times, "Made with AI" 27 times, "Altered or synthetic content" once | Only the two AI texts count, never the section itself |
| What happens when YouTube's player is sent to the end of a video? | It stops without saying that it ended, and 10 s later starts a video of its own | The page never sends it there: it declares the end itself |
| Do parts to skip overlap? | Yes: a non-music part 238–263 and an ending 252–263 in the same song | Join them, so there is one jump and one Undo |

## Rules for all five features

1. **One place for one thing.** No second copy of a component; the table below says what is shared.
2. **Nothing jumps.** AI videos are taken out before a list is shown, never while you look at it.
3. **Everything can be undone:** blocking shows an Undo, and *Your rules* lists all you have set.
4. **The music never stops** because of a rule. What plays now plays on.
5. **Kept on this phone only.** Nothing changes on your YouTube account.

### Shared parts

| Part | Used by |
|---|---|
| `Rules` + `Library.change(_:)` | all five features |
| `Sieve` | Home, topics, Following, groups, Search, similar music, more videos, what plays next |
| `ChipPages` (from Home's topics) | Home, Following |
| `ChannelActions` (menu items: groups, block) | video menu, channel page, channel in Search, channel in Following, channel under the player |
| `FollowButton` (now also "Unblock") | everywhere a channel can be followed |
| `UndoPill` (from the player's "Sponsor skipped") | player, blocking |
| `ChannelLine` (picture + name in a list) | *Your rules*, group editor |
| `SkipToggles` | player menu, *Your rules* |
| `ScreenNote`, `RemoteImage`, `Avatar`, `PillLabel` | already there, used as they are |

### Files

- Create: `App/Data/Rules.swift` (values and word matching, no UI), `App/Data/Sieve.swift` (the gate and the AI answers), `App/Screens/ChipPages.swift`, `App/Screens/ChannelActions.swift` (menu items, `UndoPill`), `App/Screens/RulesView.swift`, `App/Screens/GroupEditor.swift`, `Tests/Player/RulesTests.swift`
- Change: `Library`, `YouTube`, `Reader`, `Sponsors`, `Player`, `player.js`, `Feed`, `HomeView`, `LibraryViews`, `ChannelViews`, `Pieces`, `PlayerView`, `RootView`, `UTubeApp`

---

## Feature 1: block channels and words

**Where:** hold a video, or the ⋯ on a channel's page → **Block channel**. Words: **You → ⋯ → Your rules**.

| # | Case | What must happen |
|---|---|---|
| B1 | Block from a video's menu | All its videos leave the list at once; "Blocked … · Undo" for 5 s (15 s with VoiceOver) |
| B2 | Undo | Everything is back in the same place |
| B3 | Block a channel you follow | Hidden, but still followed; unblocking brings it back |
| B4 | Block the channel that plays now | It plays on; none of its videos comes next by itself |
| B5 | Open a blocked channel's page | It opens, with **Unblock** in place of Follow |
| B6 | Its videos in a playlist, history or the queue | Stay: you chose those yourself |
| B7 | Word "art" | Hides "Modern art", not "Party" |
| B8 | `prank*` | Also hides "pranks" and "pranked" |
| B9 | Upper case, accents, curly quotes, Georgian, Japanese, emoji | All work |
| B10 | Empty, only spaces, only `*`, or a word that is already there | Nothing is added |
| B11 | "one, two" | Adds two words |
| B12 | You search for a word you blocked | "Hidden by your rules", with a button to them; not an endless spinner |
| B13 | Whole parts of a list are hidden | More is loaded; it stops after three empty parts |
| B14 | A list file from an older version | Opens as before, with no rules |
| B15 | Two channels with the same name | Only the blocked one is hidden (compared by its id) |

## Feature 2: hide AI videos

**Where:** Your rules → **Hide AI videos**. Off at first.

| # | Case | What must happen |
|---|---|---|
| A1 | Switched on | Labelled videos are gone from Home, topics, Following, Search, similar and next |
| A2 | "Auto-dubbed" | Never hidden |
| A3 | No label from YouTube | Stays. The page says that YouTube marks only some |
| A4 | YouTube is slow or refuses | After 3 s the list is shown; what is unknown stays. After a refusal it is not asked for 10 minutes |
| A5 | Same video again | The answer is remembered: AI for good, "no" for a week |
| A6 | Switched off | The videos are back without loading |
| A7 | Off | Not one question is asked |
| A8 | What plays next by itself | Never a labelled one |
| A9 | Your account | Asked without it, and without cookies |

## Feature 3: channel groups

**Where:** chips on top of Following, like the topics on Home.

| # | Case | What must happen |
|---|---|---|
| G1 | No channels followed | No chips, the message as before |
| G2 | Channels but no group | "All" and "New group" |
| G3 | Make a group | Name, tick channels, Done; it opens |
| G4 | Name empty, "All", or already used | Done is off. For a name that is taken it says why |
| G5 | Open a group | Only its channels and their newest videos |
| G6 | A group without channels | A message with **Add channels** |
| G7 | Delete the group that is open | Asks first; then "All" is open. The channels stay followed |
| G8 | Stop following a channel | It leaves the group's list; followed again, it is back |
| G9 | Signed in and signed out | Works with both kinds of channels |
| G10 | One channel can't be loaded | The others are shown, with a note |
| G11 | A channel in two groups | Allowed |
| G12 | Add from a channel's menu | "Groups" with ticks, and "New group…" |

## Feature 4: settings per channel

**Where:** the player's settings → **Keep for channel**.

| # | Case | What must happen |
|---|---|---|
| K1 | Switch on | Speed, captions and quality are kept for this channel |
| K2 | Its next video | Starts with them |
| K3 | Then another channel | Back to your usual speed |
| K4 | Change the speed while it is on | Changes this channel's, not the usual one |
| K5 | The video lacks that quality | The best one below it |
| K6 | The video lacks those captions | No captions; the choice is kept |
| K7 | Switch off | Forgotten; this video stays as it is |
| K8 | The channel is only known a moment later | Applied then |
| K9 | Speed from the widget, or 2× by holding | Follow the same rule, and holding never changes what is kept |
| K10 | Remove in Your rules | Gone |

## Feature 5: skip more parts

**Where:** the player's settings → **Skip**, and Your rules. Sponsors stay on, the new ones are off at first.

| # | Case | What must happen |
|---|---|---|
| S1 | Six kinds | Sponsors, self-promotion, reminders to subscribe, intros, endings, non-music parts of songs |
| S2 | You had sponsors switched off | Stays off after the update |
| S3 | Two parts overlap or touch | One jump, one Undo |
| S4 | Undo | Back to where it jumped from |
| S5 | The part reaches the end | The next video starts, and its Undo is gone |
| S6 | Nothing chosen | Nobody is asked |
| S7 | Changed while playing | Works at once |
| S8 | The pill's words | "Intro skipped", "Ending skipped" … |

---

## Tasks

- [x] **1. Store and gate.** `Rules`, `Library.rules`, `Sieve`, `Feed.shown`. Tests B7–B15.
- [x] **2. Blocking.** `ChannelActions`, `UndoPill`, `FollowButton`, `RulesView`. Tests B1–B6.
- [x] **3. AI.** `YouTube.isMadeWithAI`, `Sieve.look`. Tests A1–A9.
- [x] **4. Groups.** `ChipPages` out of Home, then Following, `GroupEditor`. Tests G1–G12.
- [x] **5. Settings per channel.** `Player`, player menu. Tests K1–K10.
- [x] **6. Skipping.** `Sponsors.Kind`, joining, `SkipToggles`. Tests S1–S8.
- [x] **7. Checks.** Several reviewers per feature, all tests, and a screenshot for every row above that can be seen.
- [x] **8. README, CHANGELOG, version 3.12.** One small commit per task.

**Run:** `node --test Tests/*.mjs`, the UTube tests in Xcode, and `Tests/check.sh`.
