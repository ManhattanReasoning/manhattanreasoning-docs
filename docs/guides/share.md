---
description: >-
  Share a game running on your board: a public link that shares your
  design's live view and keyboard, so anyone can watch or play in a browser.
---

# Share your game

The [live view](sdk.md#live-framebuffer-view-appshow-mrg-run-view)
(`mrg run --view`) only works on your own computer. A **share link** is a
public page instead: it shares your design's live view and keyboard. Send
the link to anyone and they can watch, or play, in their browser. They don't
need an account or the SDK, and your computer doesn't have to stay on: the
service talks to your board itself and serves every viewer.

!!! note "Needs SDK 0.9.0"
    `mrg share`, `mrg run --view --share` and `app.share()` need SDK 0.9.0 or
    later (`pip install -U manhattan-reasoning-gym`).

## What you can share

A link shares your design's **channels**: the ways viewers can see it or
talk to it. Each channel has a name and a **view**, which tells the page how
to show it, such as a picture or a keyboard.

Today the service finds the channels on the board when you make the link.
Any design with
[`mrw_vga_adapter.v`](https://github.com/ManhattanReasoning/manhattan-reasoning-sdk/blob/main/examples/vga_pong/mrw_vga_adapter.v)
at byte `0x300`, such as [VGA pong](../examples/vga-pong.md) or
[Doom](../examples/doom.md), shares two: "screen", its live view, and
"keys", its keyboard. `mrg share` prints them (for example
`screen (image 320x200), keys (keys)`), and `link.channels` lists them in
Python. A design with nothing to share is refused with `no_channels` ("this
design has nothing to share: no live view adapter found"). More kinds of
channels, such as sound, may come later.

## Share from the command line

Run your app as usual, with `--share` next to `--view`:

```bash
mrg run examples/doom/client_sdk.py --view --share
```

As soon as your board is up, `mrg run` makes the link, prints it and opens
it in your browser (set `MRG_NO_BROWSER=1` to only print it), then runs your
script as usual. It doesn't open the local view. The board stays yours after
the script ends, just as with `--view`, so viewers can go on watching or
playing.

```text
[doom] share link (watch: anyone with the link can watch):

  https://app.manhattanreasoning.com/#/play/...

  shares:       screen (image 320x200), keys (keys)
  lasts until:  2026-12-16 20:00 UTC (the session's limit; 'mrg reset' ends it sooner)
  watching:     0 of 50
  'mrg share --play' switches it, 'mrg share --revoke' ends it
[doom] the game stays up for whoever has the link until you run 'mrg reset' or the session reaches its time limit
```

For a session you already hold, use `mrg share`. It works on the session
you hold, like `mrg reset` (`--session ID` picks one if you hold several):

```bash
mrg share             # make a link, or show the one the session has
mrg share --play      # let viewers play
mrg share --watch     # back to watching only
mrg share --revoke    # end the link (your session goes on)
mrg share --json      # the link as JSON
```

## Share from the dashboard

On the dashboard's Overview, the **Reserved boards** panel has a sharing
control for each board you hold. The panel only appears while you hold one.

- If the session has no link yet, the control shows **Share**. It always
  makes a watch link.
- If the session already has a link (made there or with `mrg share`), the
  dashboard shows it straight away, with:
    - **Copy link** and **Open**;
    - a **Watch only / Anyone can play** switch. **Anyone can play** is
      greyed out when the design has no keyboard;
    - the viewer count, such as "2 viewers of 50", refreshed about every
      15 seconds;
    - **Stop sharing**, which asks you to confirm, then ends the link and
      disconnects everyone watching.

It is the same link either way: `mrg share` shows the one you made on the
dashboard, and the other way round.

## Watch or play

- **Watch** (the default): viewers see the live view. The page doesn't
  capture their keys and shows "Watch only".
- **Play**: viewers' keys reach your design's virtual keyboard, as on the
  local view. Everyone playing shares one keyboard, so if two people press
  keys at once, the game gets both.

You can switch a link between the two at any time. Everyone already on the
page switches with it, and the page's badge changes between "Watching" and
"Anyone can play".

## What viewers see

The person you send the link to opens it in any browser:

- **Playing:** click the picture to start. Clicking outside it stops
  playing and releases any keys still held, and so does switching to
  another tab. Ctrl, Shift and Alt can't be sent, so in Doom you fire with
  F or X.
- **Phones:** watching works on a phone; playing needs a keyboard.
- **When it ends:** the page says "This game has ended." If you stopped
  sharing, it says "The owner stopped sharing this game." If the link
  already has as many viewers as it allows, it says "This link is full
  right now."
- **A link from a newer design** may share something this page doesn't
  know yet. It then says "This link has a channel this page can't show
  yet" and shows the rest.

If the board is briefly unavailable or the connection drops, the page
reconnects by itself, with a countdown. Two cases are different:

- "Too many people joined from your network just now.": it waits a minute,
  then tries again by itself.
- "This link is full right now.": it doesn't retry by itself.

Every one of these messages has a **Try again now** button.

## How long a link lasts

A link belongs to one session and ends with it:

- when you run `mrg reset` (or the script releases the board);
- when the session reaches its time limit, which `mrg share` prints as
  "lasts until";
- when you end it: `mrg share --revoke`, or **Stop sharing** on the
  dashboard.

While people are watching, the session doesn't time out for being idle, but
it still ends at its time limit. After that the page says the game has ended.
To share again, start a new session and make a new link.

## Who can watch

**Anyone who has the link can watch**, and in play mode, play. The link
can't be guessed, but it isn't tied to an account either, so anyone you send
it to can pass it on. Send it only to people you want watching, and end it
(`mrg share --revoke` or **Stop sharing**) when you're done. A link allows a limited number of viewers at a time.

## In Python

```python
link = app.share()           # or app.share("play")
print(link.url, link.mode, link.ends_at)
for ch in link.channels:     # what it shares
    print(ch.name, ch.kind, ch.view)   # screen region image / keys input keys
screen = link.channel("screen")        # by name
print(screen["width"], screen["height"])
link.set_mode("play")
link.revoke()
app.share_link()             # the session's link, or None
```

Each channel has an `id`, a `name`, a `kind` (`region`, `fifo` or `input`:
how the service talks to the board), a `view` (the page's hint) and `raw`,
everything the server said about it. Kinds and views your SDK doesn't know
yet are kept as the server sent them.

`app.share()` returns the session's existing link if it has one, switched
to the mode you give. It raises `mrg.cloud.ShareError` when the server
refuses (its `.code` says why) and `mrg.cloud.ShareUnsupported` when the
server doesn't support share links yet.

## Your own connection while shared

Sharing doesn't take the board away from you. While a link is open, the
service passes your script's calls (`read`, `write`, `frames()`, your own
live view, `mrg read`/`mrg write`) to the board alongside the share page,
at full speed, and yours go first.

Making or ending a link briefly reconnects your script's connection. The
service first answers everything it already passed to the board, then
closes the connection (code 4412). The SDK reconnects at once and sends
again whatever was still waiting, which never reached the board. Your
`read`/`write` calls, `app.frames()` and your live view just carry on, a
moment slower.

If the board itself stops answering, the call fails with a
`ConnectionError` saying it may or may not have run, as it would without
sharing.
