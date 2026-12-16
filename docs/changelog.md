---
description: Release notes for the manhattan-reasoning-gym SDK and CLI.
---

# Changelog

Notable changes to the `manhattan-reasoning-gym` SDK and CLI. The project is in
private beta, so surfaces may still change between `0.1.x` releases.

## 0.9.0 (private beta)

### Added
- **Share links.** `mrg share`, `mrg run --view --share` and `app.share()`
  make a public link that shares your design's live view and keyboard:
  anyone can watch in a browser, with no account; `--play` lets them play too. A link ends with
  its session. See [Share your game](guides/share.md).

## 0.8.0 (private beta)

### Added
- **Live framebuffer view.** `app.show()` and `mrg run --view` open a local
  page that paints your design's framebuffer as it changes and sends the
  keys you press to its virtual keyboard. `app.frames()` yields frames
  (RGB332 pixels, PNG export), `app.press_key()` presses keys, and
  `app.read_fifo()` reads a FIFO port in one request. Up to 6 frames are
  kept in flight. See
  [Live framebuffer view](guides/sdk.md#live-framebuffer-view-appshow-mrg-run-view)
  and the [VGA pong example](examples/vga-pong.md).
- **Per-session flash data.** `App(..., flash_image="data.bin")` or
  `mrg run --flash-image FILE` writes up to 15 MiB to your board's SPI
  flash at byte offset `0x100000` before your bitstream is loaded, and the
  server erases it when your session ends. Designs read it through the
  read-only flash ports, at 12.5 MB/s with quad reads. See
  [Flash data for your session](guides/sdk.md#flash-data-for-your-session-flash_image)
  and [Hardware: SPI flash](reference/hardware.md#spi-flash-read-only).

### Changed
- **New board platform.** Boards no longer run a CPU: the network stack and
  an Etherbone bridge are gateware (see
  [System architecture](reference/hardware.md#system-architecture)). The
  SDK pins the build image that builds it, the same one the cloud uses.
  Designs, the Wishbone contract and `read`/`write` are unchanged, and
  bitstreams built by older SDKs still run.

## 0.6.1 (private beta)

### Changed
- **Without Docker, `mrg run` stops instead of building in the cloud.** When
  you haven't chosen where to build (no `--local`/`--cloud`, no
  `App(local=...)`, no `MRG_BUILD`) and Docker is missing or not running, or
  the build image can't be pulled or can't build a multi-file design,
  `mrg run` stops with one line saying why and how to fix it, and nothing is
  submitted. Installing or starting Docker is the preferred fix. In Python
  this raises `mrg.cloud.LocalBuildUnavailable`, a `RuntimeError`. The cloud
  builds only when you ask for it: `--cloud`, `App(..., local=False)` or
  `MRG_BUILD=cloud`. Services and CI without Docker need one of those.

## 0.6.0 (private beta)

### Added
- **Board peripherals.** `App(..., peripherals=["mpu6050"])` or
  `mrg run --peripheral mpu6050` gets you a board with that peripheral wired
  to it; `mrg peripherals` lists what there is and how many boards are free.
  Without a request you get a plain board. See
  [Board peripherals](guides/peripherals.md).
- **User GPIO on header J39.** Designs can drive and read 20 header pins
  through the optional `gpio_i` / `gpio_o` / `gpio_oe` ports. See
  [User GPIO](reference/hardware.md#user-gpio) and `examples/mpu6050`.
- `App.abort()` cuts short a blocked `read`/`write` from another thread.
- Local builds show the image download's size and progress, report the
  target FPGA part, and send their build log and details to the web
  dashboard.

### Changed
- **`mrg run` builds locally by default.** It builds on your computer in
  Docker. The new `--cloud` builds in the cloud, and `MRG_BUILD=cloud`
  restores the old default.
- **Local builds take multi-file designs**, built from the same source bundle
  a cloud build uploads.
- The build image is pinned by digest per SDK release (now mrg-sandbox
  `78f83a81342f`) instead of following `:latest`. Local builds run natively
  by default (`--platform linux/amd64` matches the cloud), write to
  `./build/<app name>/`, and have no gateware time limit unless you set one.
- Ctrl-C while waiting for a cloud build says whether the build was
  cancelled.

## 0.5.2 (private beta)

### Fixed
- `mrg status` failed with a `TypeError` while listing your active builds
  (broken in 0.5.1).

## 0.5.1 (private beta)

### Fixed
- Every request to the server now has a timeout, so a connection that dies
  silently (a Wi-Fi drop, a proxy reset) no longer freezes reads, writes,
  builds or status calls. A stalled request raises `requests.Timeout`, which
  you can retry.

## 0.5.0 (private beta)

### Added
- **Solve-cycle counter.** `App(solve_cycle_counter=True)` /
  `mrg run --solve-cycle-counter` builds the SoC with the FPSAT solve-cycle
  counter. Read it with `app.solve_cycles()`, and divide by
  `app.design_clock_hz`, the achieved design clock. See
  [Solve-cycle counter](guides/sdk.md#solve-cycle-counter-appsolve_cycles-and-appdesign_clock_hz).
- `mrg job` shows the achieved design clock and whether the counter is on.

### Changed
- `mrg job`, `mrg jobs` and `mrg status` never show which board a session is
  on.

## 0.4.0 (private beta)

### Changed
- **`mrg run --local` uses the public build image.** Local builds run in
  `ghcr.io/manhattanreasoning/mrg-sandbox:latest` by default, pulled for you
  on each run (a copy already on disk is used if the pull fails). Pin a
  version with `$MRG_LOCAL_BUILD_IMAGE` (a sha tag or a digest).

## 0.3.0 (private beta)

### Changed
- **`mrg run --local` builds first.** With a current build image, the
  bitstream is built before the server is asked for anything, so no
  reservation can expire during a long build. Every bitstream is the same for
  every board: the board's network identity is filled in when it is flashed.
  The job is then created and the bitstream uploaded; a full server
  (`503 no_build_capacity`) or another build of yours still flashing
  (`402 build_in_flight`) is retried for up to 10 minutes. Older build images
  keep the old reserve-then-build order.
- A successful local build prints a timing and utilisation summary and writes
  it to `build.log`.

### Fixed
- `app.write()` splits writes longer than 256 words into 256-word bursts. A
  4096-word burst failed with 4502 "Board link failed".

## 0.2.1 (private beta)

### Fixed
- `mrg job`, `mrg logs` and `mrg cancel` accept the short job id that
  `mrg jobs` prints.
- Waiting for a build keeps polling through up to 5 minutes of server outage
  instead of giving up on the first dropped connection.
- `mrg logs`, and the log shown when a build fails, print as text instead of
  one line of escaped `\n`s.

## 0.2.0 (private beta)

### Changed
- **Sessions, not board numbers.** You never choose a board or see which one
  you got: the server assigns one when your build is flashed, and each
  reservation gets a random session id that stops working when it ends.
  `app.session_id` holds it after a build, and `App(session=...)` reconnects
  to a session you hold.
- `mrg run --no-program` reconnects to your session; `--session ID` picks one
  if you hold several. `--fpga-id` was removed.
- `mrg status` lists your sessions. `mrg reset [SESSION]`,
  `mrg read ADDRESS` and `mrg write ADDRESS VALUE` act on your session.
- `mrg jobs` shows a `SESSION` column instead of `FPGA`.
- Messages no longer name a board: "Your session has ended (<reason>)",
  "Your board is busy (<reason>)".
- New `mrg.cloud.list_sessions()`; `get_session` and `release_session` take a
  session id.

### Deprecated
- `App(fpga_id=...)` and `app.fpga_id` raise a `FutureWarning` and are
  ignored.

### Upgrading
- Older SDKs stop working once the server requires sessions and get an
  "upgrade required" error. Upgrade with `pip install -U manhattan-reasoning-gym`.

## 0.1.12 (private beta)

### Changed
- **Streams stay open for your whole session.** The SDK no longer closes an
  idle socket after 25 s. The server ends a session after 60 minutes without
  a read or write, or after its maximum length (120 minutes by default).
- **Clear messages when a session ends or a board is busy.** When the server
  ends your session, the next `read`/`write` raises `ConnectionError`:
  "Your session on FPGA N has ended (<reason>). Submit your design again to
  get a board." If the board is busy, it says "FPGA N is busy (<reason>). Try
  again in a moment."
- `mrg status` shows a `dirty` state: the session is over and the board is
  being wiped.

## 0.1.11 (private beta)

### Added
- **Multi-file designs.** `App(design=...)` now uploads the design's local
  dependencies too: Python imports, Verilog module instances, literal
  `` `include `` headers and `$readmemh`/`$readmemb` data files are discovered
  from the top-level file, without running any code. `include_dir=` sends a
  whole directory of supporting files instead, and `sources=[...]` gives an
  exact list. From the CLI: `mrg run --include-dir DIR` / `--source FILE`.
  See [Multi-file designs](guides/sdk.md#multi-file-designs) and the
  [Multi-file example](examples/multi-file.md).
- **Durations in status output.** `mrg status` shows `HELD FOR` (how long the
  current reservation has lasted) and `JOB AGE` (time since the board's current
  job was submitted). When you're logged in, it also lists your active builds,
  including ones with no board yet, with their elapsed time and current stage.
  `mrg jobs` and `mrg job` show elapsed time too.
- `mrg status` prints the server's deployed commit.
- `mrg jobs` options: `-n N`, `--all`, and `--type build|run|reset|all`.

### Changed
- **`mrg jobs` shows your 10 most recent builds by default**, with a footer
  counting what's hidden. It used to print every job, including one `run` job
  per HTTP read or write. `--json` still prints the full, unfiltered list.

### Fixed
- **Ctrl-C inside `with app:` releases the board.** The release request is
  shielded from repeated Ctrl-C, and a build interrupted while you're waiting
  is cancelled, so it can't flash later and leave a board reserved.

## 0.1.10 (private beta)

### Added
- `App(transport=...)`, `$MRG_TRANSPORT`, and `--transport` on `mrg run`,
  `mrg read`, and `mrg write`: set `"http"` to send each call as its own HTTP
  job instead, for networks that block WebSockets. Much slower, since every
  call is queued and polled.

### Changed
- **`app.read()`/`app.write()` use a WebSocket by default.** The SDK opens one
  socket on the first call, reuses it for every call after, and closes it
  after 25 s without a call, so tight loops get WebSocket speed with no setup.
  `mrg read`/`mrg write` use one too.
- Connection problems raise `ConnectionError` with a message that says what
  happened: the socket couldn't open (and how to switch to HTTP), the board is
  in use by another connection, or the connection dropped mid-call and the
  operation may or may not have run. The CLI prints these as a single
  `error:` line.
- Requires `websockets>=15`.

### Removed
- **`App.stream()` and `mrg.cloud.Stream` (breaking).** They're no longer
  needed: replace a `with app.stream() as s:` block with plain `app.read()`
  and `app.write()` calls.

## 0.1.9 (private beta)

### Fixed
- **Long builds are no longer reported as failed.** The SDK stopped waiting
  for a build after 40 minutes, but the server lets one run for up to about
  3 hours, so builds that succeeded after 40 minutes looked like failures.
  The SDK now waits up to 4 hours.
- If the SDK does stop waiting, the `TimeoutError` now says the build was not
  cancelled and may still complete, and points to `mrg jobs`.

### Added
- `App(poll_timeout=...)` and `$MRG_POLL_TIMEOUT`: how long, in seconds, the
  SDK waits for a build.

## 0.1.8 (private beta)

### Added
- **Plain Verilog designs.** `design=` on `App`, and the `design` argument to
  `mrg.build.synth`/`pnr` and `mrg synth`/`mrg pnr`, now also accept a `.v`
  file, not just an Amaranth `.py` module — the extension picks the language
  server-side. A Verilog file's top module is found by scanning for the one
  module whose port list matches the fixed Wishbone contract (`clk`, `rst`,
  `wb_cyc`, `wb_stb`, `wb_we`, `wb_adr`, `wb_dat_w`, `wb_sel`, `wb_dat_r`,
  `wb_ack`, exact widths and directions) by name; if a file exposes more than
  one matching module, pass `--top <name>` (CLI) or `top="<name>"`
  (`App(...)`/`mrg.build.synth`/`pnr`) to disambiguate. See the new
  [Verilog Hello](examples/verilog-hello.md) example.
- `mrg synth`/`mrg pnr` and `mrg run` gained a `--top` flag; `App`,
  `mrg.build.synth`, and `mrg.build.pnr` gained a matching `top=` keyword
  argument. All are ignored for an Amaranth design.

## 0.1.7 (private beta)

### Fixed
- `mrg.bench.CloudSilicon` still called the pre-0.1.6 client API
  (`find_idle_fpga`/`NoFPGAAvailableError`, and `submit(fpga_id, ...)`), left
  over from the 0.1.6 board-less submit change. It now submits without an
  `fpga_id`, treats a full build-slot pool as a `503` (surfaced as
  `no_board`) instead of a pre-flight idle-board check, and reads the
  assigned `fpga_id` off the completed job record instead of raising on
  success.

## 0.1.6 (private beta)

### Changed
- **Board-less submit.** `App`/`mrg run` no longer picks a board before
  building — the server claims a build slot (a network identity baked into
  the bitstream, decoupled from any physical board) and dispatches the build
  immediately, so many builds now run concurrently regardless of how many
  physical boards are live. `app.fpga_id` is filled in once some board's
  worker claims the finished bitstream and flashes it, not chosen up front.
  `App(fpga_id=...)` / `mrg run --fpga-id` now only matter for the
  `--no-program` reconnect case (skip rebuilding, talk to a board you already
  have a live session on).
- `mrg job`, `mrg logs`, and `mrg cancel` now take a `job_id` directly instead
  of `<fpga_id> [job_id]` — jobs are looked up by their own id, not scoped
  under a board, since a job with no board assigned yet has no board to look
  it up by.
- FPGA states are now `idle`, `programming`, `reserved`, `error` — `queued`
  and `building` were board states describing a build in progress on that
  board; a build never touches a board anymore, so those states no longer
  apply to one.

### Added
- `mrg jobs [--status STATUS]`: list every job the caller's API key has
  submitted, newest first — the only way to find a board-less build's
  `job_id` while it's still in flight, since it has no board to check
  instead.

## 0.1.5 (private beta)

### Added
- `App.write(addr, value, fixed_address=True)`: repeats `addr` for every word
  in a burst instead of incrementing it, for a FIFO or push-register port
  where a design keeps its own internal write index (a common streaming-load
  pattern — writing a sequence of words one at a time to a single register,
  with the RTL auto-advancing into the next clause/slot).
- `App.stream()`: a persistent, low-latency session for many small
  `read`/`write` ops. Unlike `App.write()`/`App.read()`, which each dispatch
  their own job against the cloud API and poll for completion every 0.5s, a
  `Stream` holds one WebSocket connection open for the life of a `with`
  block — useful for tight loops like loading a CNF instance one literal per
  write, or an RL reward loop grading many episodes per training step.

## 0.1.4 (private beta)

The current beta surface:

- **`mrg.cloud`** for direct cloud silicon: declare an `App`, program a real
  Lattice ECP5 over the network, and drive it over MMIO.
- **`mrg.build`** for local synthesis and place-and-route feedback (`synth`,
  `pnr`) in the pinned toolchain image, with no board and no cloud.
- **`mrg.sandbox`** and **`mrg.bench`** for running untrusted agents in a locked
  container that promotes candidates to silicon through a broker.
- The `mrg` CLI: `login`, `run`, `synth`, `pnr`, `status`, `job`, `logs`,
  `cancel`, `reset`, `read`, and `write`.

<!--
Add new releases above this line, newest first. Suggested format:

## 0.1.5 (YYYY-MM-DD)

### Added
- ...

### Changed
- ...

### Fixed
- ...
-->
