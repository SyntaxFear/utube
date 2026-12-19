# Review log

| Round | Critic | Score | Must-fix | What followed |
|---|---|---|---|---|
| 1 | Playing and locked phone | 79 | 1: sound can stop for good on a locked phone when the suggested next video can't be played or the internet drops | All 14 findings fixed |
| 1 | Screens and daily use | 78.5 | 0 | All findings fixed, except the ones below |
| 2 | Screens and daily use | 80 (85.5 before the cap) | 2: sound stays off after a longer internet drop; a half-watched video can vanish from History | Both fixed and tested, and all smaller findings except the ones below |
| 2 | Playing and locked phone | 94 | 0 | All findings fixed; 11 automatic tests added for the player's own logic |
| 3 | Playing and locked phone | 94 | 0 | All findings fixed |
| 3 | Screens and daily use | 91.4 | 0 | All findings fixed |
| 4 | Screens and daily use | 94 | 0 | All findings fixed |
| 4 | Playing and locked phone | 92 | 0 | All findings fixed; 20 player tests now |
| 5 | Screens and daily use | 93.75 | 0 | All findings fixed except version history (needs the owner's OK) |
| 5 | Playing and locked phone | 95.75 | 0 | All findings fixed; 22 player tests now |
| 6 | Screens and daily use (v2.10, with account) | 84 | 0 | All 14 findings fixed |
| 6 | Playing and account (v2.10, with account) | 86, capped at 80 | 1: a refused Subscribe deleted the follow kept on the phone | Fixed and tested, and all smaller findings; 36 app tests now |

Not taken over:
- Channel page: the row with Videos / Live / Playlists stays above the videos. It is needed, and everything else moved beside the back button.
- Channel and playlist pages keep the normal system bar with its back button; it does not slide away.
- 24 Dec 2026: at the owner's wish, lists fill the whole screen behind the clock and buttons float over them without a background (`FloatingTop.swift`).
- Equalizer: not possible with YouTube's player. iOS gives no sound from streamed (MediaSource) video to Web Audio; measured with a test tone: plain file 0.00101, stream 0.
