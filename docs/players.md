# Music behind a video or call

macOS names one app as Now Playing and sends every play, pause and skip to it. When a video or call app takes that place (a Viber video, a browser tab), the Now Playing panel and the media keys control that app, and the music playing in Spotifast, Spotify or Music can no longer be reached from the bar.

The OmniFlex recipe `mullion-players` keeps it in reach:

- The Now Playing panel lists each player besides the one in Now Playing, with its song and a pause or play button.
- The Live Activity shows that player's icon beside the video's orb: bright while the music plays, dimmed once paused. A click opens the Now Playing panel, like the video's orb.
- A meeting's **Join** pauses that music too, as it pauses what plays in Now Playing.

Spotify follows the Spotify Connect session Spotifast plays, so both report the same song; the panel lists it once. With nothing in Now Playing, a paused player shows only in the panel, not on the bar.

## Install

From a checkout of this repository, `make install` installs the recipe where Community would. Then, in OmniWM's **Community**, choose **Review…** on `mullion-players`, once after each change to it. macOS asks once to let OmniWM control Spotify and Music; Spotifast needs no permission.

## How it works

- Every 5 seconds while one plays, every 15 while none does, and a second after a click, the recipe reads the running players: Spotifast through its command line (`Spotifast now-playing --raw`), Spotify and Music through AppleScript. A player that is not running is left alone, never launched. One that doesn't answer is left out, and a new read starts only once the last one ended.
- It shares the reading as `mullion.players` when it changes, and every minute in any case; the Live Activity drops the rows when the reading is over 150 seconds old, so turning the recipe off removes them.
- A button runs `mullion-player-<id>-play` or `-pause` (`spotifast`, `spotify`, `music`). The button shows the new state at once, until a later reading confirms it.

## Lyrics

The Lyrics section of Now Playing stays for Spotifast, Spotify and Music, also while a song has none, so the panel keeps its size between songs. For other apps (a video, a call) it shows only when lyrics were found.
