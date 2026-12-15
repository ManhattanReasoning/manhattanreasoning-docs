# The Python SDK

`manhattan-reasoning-gym` (imported as `mrg`) has three surfaces, matching the
three ways to use the platform:

| Surface | What it does | Needs |
| --- | --- | --- |
| [`mrg.build`](#mrgbuild-local-synth-pnr) | local synth / place-and-route reports, no board | Docker |
| [`mrg.Sandbox`](#mrgsandbox-locked-agent-execution) | run an untrusted agent in a locked container that can promote to silicon | Docker |
| [`mrg.cloud`](#mrgcloud-real-hardware) | program + drive a real ECP5 over the cloud | API key, and Docker for the default local build (or `local=False`) |

## `mrg.cloud`: real hardware

You describe an **application** with three things: a **design** (an Amaranth
`.py` file, or a plain Verilog `.v` file, whose top-level module is a
Wishbone B4 slave), an optional **register map** (the byte offsets your
design exposes), and API config.

```python
import manhattan_reasoning_gym as mrg

class Regs(mrg.cloud.RegisterMap):
    CTRL     = 0x0000
    DATA_IN  = 0x0004
    DATA_OUT = 0x0008

app = mrg.cloud.App(
    "my_design",
    design="design.py",
    registers=Regs,
)

@app.local_entrypoint()
def main():
    app.write(Regs.DATA_IN, 0x1234)
    app.write(Regs.CTRL, 1)            # kick off
    print(hex(app.read(Regs.DATA_OUT)))
```

Run it with the CLI, which programs the FPGA then calls the entrypoint:

```bash
mrg run my_design.py
```

### `App`

```python
mrg.cloud.App(
    name,
    *,
    design,                    # path to the Amaranth .py or plain Verilog .v design
    sources=None,               # exact list of supporting files, see Multi-file designs
    include_dir=None,           # directory of supporting files, see Multi-file designs
    top=None,                   # Verilog-only top-module disambiguator, see below
    session=None,               # reconnect to a session you hold, see below
    registers=None,              # a RegisterMap subclass (optional)
    api_key=None,                # explicit arg > $MRG_API_KEY > `mrg login`
    api_url=DEFAULT_API_URL,
    sys_clk_freq=None,            # SoC compute clock override (Hz)
    timing_target_mhz=None,        # PnR/grading timing target (MHz)
    poll_timeout=None,             # how long to wait for a build (s), see below
    transport=None,                # "websocket" (default) or "http", see below
    local=None,                    # True: build locally, False: in the cloud, None: $MRG_BUILD / auto, see below
    solve_cycle_counter=None,      # SoC answers words 10-11 with a solve-cycle counter, see below
    build_dir=None,                # local build output (default $MRG_BUILD_DIR, else ./build/<name>/)
    build_timeout=None,            # local gateware stage limit (s) (default $MRG_BUILD_TIMEOUT, else none)
    build_platform=None,           # local Docker platform (default $MRG_BUILD_PLATFORM, else native)
    peripherals=None,              # board peripherals the design needs, see Board peripherals
    flash_image=None,              # file written to the board's SPI flash for your session, see below (0.8.0+)
)
```

Creating an `App` registers it so the CLI can discover it, you don't export
anything. If a file defines several, `mrg run` uses the last one.

**Verilog designs.** `design=` also accepts a plain Verilog `.v` file — the
extension picks the language server-side, nothing else about `App` changes.
Since a `.v` file has no `Elaboratable` to scan for, its top module is found
by matching the one module whose port list has this Wishbone contract by
name, width, and direction:

| Port | Width | Direction |
| --- | --- | --- |
| `clk` | 1 | input |
| `rst` | 1 | input |
| `wb_cyc` | 1 | input |
| `wb_stb` | 1 | input |
| `wb_we` | 1 | input |
| `wb_adr` | 9 | input |
| `wb_dat_w` | 32 | input |
| `wb_sel` | 4 | input |
| `wb_dat_r` | 32 | output |
| `wb_ack` | 1 | output |

If a file has more than one module matching this contract, pass `top="..."`
(ignored for an Amaranth design) to disambiguate; with only one match it's
auto-detected. See the [Verilog Hello](../examples/verilog-hello.md) example.

### Multi-file designs

`design=` names the top-level file, and the SDK uploads its local dependencies
with it. It reads the source text, without running anything, and follows these
recursively from the design's folder:

- Python imports of local modules (package `__init__.py` files included)
- Verilog module instances
- literal `` `include "file.vh" `` headers
- literal `$readmemh`/`$readmemb` data files

```python
app = mrg.App("my_design", design="project/design.v")  # dependencies found automatically
```

Two alternatives for projects discovery can't follow (dynamic imports,
generated file names, macro-based includes):

- **`include_dir="support"`** uploads every supported file in that directory
  and its subdirectories, with the design. It's relative to the design's
  folder. Point it at a directory holding only what the build needs. Use
  `include_dir=".."` when a design in `project/rtl/top.v` needs files elsewhere
  under `project/`.
- **`sources=["rtl/child.v", "include/constants.vh"]`** uploads exactly those
  files and turns discovery off. Paths are relative to `include_dir` if given,
  otherwise to the design's folder. Don't list the design itself.
  `sources=[]` turns discovery off with no extra files.

Supported files are `.py`, `.v`, `.vh`, `.mem` and `.hex`, with simple path
names. Symlinks and paths that escape the project are rejected. A bundle is
capped at 128 files, 8 MiB compressed and 16 MiB expanded. Python packages the
server already has, such as Amaranth, are not uploaded. A design with no local
dependencies is uploaded as a single file, exactly as before. Local
`mrg synth`/`mrg pnr` still take a single file.

See the [Multi-file example](../examples/multi-file.md).

**Sessions, not boards.** You never pick a board or learn which one you got:
the server assigns one when your build is flashed and gives the reservation a
session with a random id. `app.session_id` is filled in once the build is
flashed. Pass `session=` to reconnect to a session you already hold without
rebuilding (`mrg run --no-program` does this for you). A session's id stops
working when the session ends; the next build gets a new one.

`fpga_id=` and `app.fpga_id` were removed in 0.2.0: they raise a
`FutureWarning` and are ignored.

!!! info "Sys clock vs. timing target"
    A build carries two independent frequencies. **Sys clock** is what the SoC
    actually runs at (produced by the ECP5 PLL from a fixed 12 MHz input,
    default **50 MHz**), because the PLL divides that fixed input, only
    certain output frequencies are realizable. **Timing target** is the
    frequency place-and-route is *constrained* to hit and the build is
    *graded* against; it carries no PLL restriction, so it can be any value,
    and defaults to the sys clock. Keeping them separate lets you ask "can
    this design close at 90 MHz?" without re-clocking the SoC, and grade
    against thresholds the PLL can't synthesize exactly. Set both via
    `App(sys_clk_freq=..., timing_target_mhz=...)` or the CLI's
    `--sys-clk`/`--timing-target-mhz` flags.

**Where it builds.** With `local=None` (the default) and no `$MRG_BUILD`, the
bitstream is built on your computer in Docker; see
[Build locally](quickstart.md#1-build-locally). If Docker isn't usable, or the
build image can't be pulled or can't build a multi-file design, programming
raises `mrg.cloud.LocalBuildUnavailable` (a `RuntimeError`) saying why and how
to fix it, and nothing is submitted (SDK 0.6.1+). Pass `local=False`, or set
`MRG_BUILD=cloud`, to build in the cloud; services and CI without Docker need
one of those.

**`poll_timeout` is normally left unset.** `mrg run` blocks while your design
builds, and the SDK waits up to 4 hours for it -- longer than the server lets a
build run -- so a slow build is never reported as failed while it's still
going. If the wait does run out, the `TimeoutError` says so: the build is not
cancelled and may still finish, so check `mrg jobs`. Pass `poll_timeout=` (in
seconds) or set `$MRG_POLL_TIMEOUT` only to change that limit.

**`transport` is normally left unset.** Every `app.read()`/`app.write()` goes
over a single WebSocket to the orchestrator, relayed straight through to the
FPGA's Wishbone bus. The SDK opens it on the first call, reuses it for every
call after that. The socket stays open for your whole session. A tight loop --
loading a CNF instance one literal per write, or an RL reward loop grading
many episodes per training step -- pays the connection cost once rather than
once per op. Pass `transport="http"` (or
set `$MRG_TRANSPORT=http`, or `mrg run --transport http`) only if your network
blocks WebSockets: each call then dispatches its own job against the cloud API
and polls for completion every 0.5s, so it costs roughly that much wall-clock
time no matter how small the payload is.

#### `app.read(addr, count=1)`

Read `count` 32-bit words starting at byte address `addr`. Returns a single
`int` when `count == 1`, otherwise a `list[int]`. Programs the FPGA first if
it hasn't been programmed yet.

#### `app.write(addr, value, fixed_address=False)`

Write one or more 32-bit words to byte address `addr`. `value` may be a single
`int` or a `list[int]` for a burst write, which increments the address by 4
per word (loading a register array, like a RAM). Pass `fixed_address=True` to
instead repeat `addr` for every word in the burst -- for a FIFO or
push-register port where your design keeps its own internal write index
(a common streaming-load pattern: writing a sequence of words one at a time to
a single register, with the RTL auto-advancing into the next clause/slot). A
plain burst would scatter those words across whatever registers happen to sit
at `addr+4`, `addr+8`, ... instead of pushing them all through the one port.

```python
with app:
    for word in words:
        app.write(LITERAL_IN, word, fixed_address=True)
    app.write(REG_CTRL, 1)
    while not (app.read(REG_CTRL) & 1):
        pass
```

**Sessions and sharing.** A session ends after 60 minutes without a read or
write, or after its maximum length (120 minutes by default). An admin can also
end a session; the reason then says "ended by an admin". The next call
then raises a `ConnectionError`: "Your session has ended (<reason>). Submit
your design again to get a board." Submit your design again to start a new
session.

The server locks each single operation on a board, so an open stream holds
nothing between operations. Several connections of the session owner -- two
scripts, or `mrg read` while a script streams -- can use the board at once and
take turns, one operation at a time. An operation waits up to 20 s for its
turn. If the board stays busy longer, for example while it is being flashed or
reset, the call raises a `ConnectionError`: "Your board is busy (<reason>).
Try again in a moment." Only the session owner can use the board.

If the connection drops mid-call you also get a `ConnectionError`, saying the
op may or may not have run; the next call opens a fresh socket.

**Suspended accounts.** If an admin suspends your account, your sessions end,
and builds that haven't reached a board yet are cancelled. Every request is
then refused with `403 account_inactive` ("Account status is 'suspended'.")
until an admin reactivates the account.

**Per-write payload limit:** a burst `write(addr, value, ...)` is capped at
roughly **2KB (~500 32-bit words)**. Going over it closes the connection,
raised client-side as a `ConnectionError` that may say the board is in use or
busy -- ignore that, it's a payload size limit, not another connection. If you
need to send more than that, split `value` into chunks under ~500 words and
call `write()` once per chunk; `fixed_address=True` composes fine across
chunked calls.

#### Solve-cycle counter: `app.solve_cycles()` and `app.design_clock_hz`

For designs that implement the
[FPSAT register map](https://github.com/ManhattanReasoning/agentsat-template/blob/main/docs/register_map_v1.md)
(SAT solvers), the SoC can time the solve itself.
`App(..., solve_cycle_counter=True)`, `mrg run --solve-cycle-counter`, or
`$MRG_SOLVE_CYCLE_COUNTER=1` builds the SoC with a 64-bit counter of
design-clock cycles. It sits outside your design and answers words 10-11 of the
register window (byte addresses `0x28`/`0x2C`), which then never reach your
design. The counter starts when your design accepts a `START` (word 0, bit 0,
written while `STATUS`, word 1, is idle). It stops when the SoC sees `DONE` or
`REJECTED` in `STATUS`, or an `ABORT` is written. The SoC reads `STATUS` on its
own, so reading it must have no side effects. Off by default: without it,
words 10-11 are your design's like any other.

- `app.solve_cycles()` reads the counter. It reads high, low, high and retries
  if the high half moved, so it is safe while the counter runs.
- `app.design_clock_hz` is the clock the PLL actually produces for the
  bitstream on your board, which can be up to ~1% from `sys_clk_freq`. Divide
  by it: `app.solve_cycles() / app.design_clock_hz` is the solve time in
  seconds. `app.reclock()` updates it to the new rate.
- `app.has_solve_cycle_counter` says whether the server built the counter (an
  older server ignores the request, and the SDK prints a warning).

It works the same with `mrg run --local`. Needs SDK 0.5.0 or later.

```python
app = mrg.cloud.App("sat", design="design.py", solve_cycle_counter=True)
with app:
    ...                                  # load the instance
    app.write(0x0, 1)                    # CTRL.START
    while not app.read(0x4) & 0b110:     # STATUS.DONE | STATUS.REJECTED
        pass
    print(app.solve_cycles() / app.design_clock_hz, "s")
```

#### `app.release()`

Release the active session, returning the board to `idle`. Closes the app's
WebSocket first, then releases the board. Returns the reset `job_id`. `App` is also a context manager that calls this on exit.

Leaving `with app:` with Ctrl-C still releases the board: the release request
is shielded from further Ctrl-C presses. Pressing Ctrl-C while a build is
still running cancels that build, so it can't flash later and leave a board
reserved in your name.

### Live framebuffer view: `app.show()` / `mrg run --view`

*SDK 0.8.0 and later.* A design that draws into a framebuffer can be
watched, and played, from your browser. Drop
[`mrw_vga_adapter.v`](https://github.com/ManhattanReasoning/manhattan-reasoning-sdk/blob/main/examples/vga_pong/mrw_vga_adapter.v)
into it: it has the usual course VGA adapter drawing port (`x`, `y`,
`colour`, `plot`), keeps a 160 x 120 RGB332 framebuffer (up to 320 x 240) in
block RAM, and exposes it on the bus with a virtual keyboard. The
[VGA pong example](../examples/vga-pong.md) is built on it.

```bash
mrg run examples/vga_pong/client_sdk.py --view
```

`--view` (or `viewer = app.show()` in Python) starts a small server on
`127.0.0.1` and opens its page. The page paints frames as they arrive, and
the keys you press on it go to the design's keyboard register. Frames use
the App's own connection, so your script's `read`/`write` calls keep
working alongside. The page stays open after your entrypoint returns, until
Ctrl-C. With `$MRG_NO_BROWSER=1` only the link is printed. Only this machine
can reach the page, and only with the random token in its URL.

```python
for frame in app.frames(count=100):      # Frame: pixels (RGB332), changed pages
    frame.save_png("frame.png", scale=4)
app.press_key("left"); app.press_key("left", down=False)
```

A frame is one request to the board (`mode="dirty"`, the default, reads only
the pages the design marked as changed; `mode="full"` reads them all), and
several frames are kept in flight: 6 when the server pipelines requests to
the board, else 2; `depth=` sets it. Round trips between your machine and
the service set the frame rate, so it is higher the closer you are; the
[VGA pong example](../examples/vga-pong.md) has measured figures.
`app.read_fifo(addr, n)` reads one register `n` times in one request, for a
FIFO pop port. `app.firmware_info()` reports the protocol version and bulk
ops the board answers, and `link_mbps` its Ethernet speed.

### Flash data for your session: `flash_image=`

*SDK 0.8.0 and later.* A design can read data from the board's 16 MB SPI
flash, for example to run a program in place or load game data. Send that
data with your build:

```python
app = mrg.cloud.App("game", design="soc.py", flash_image="game.img")
```

or `mrg run game_app.py --flash-image game.img`. It works for cloud and
local builds alike:

- **Placement:** byte 0 of the file is written at flash byte `0x100000`
  (1 MiB). The first 1 MiB is never written.
- **Size:** up to 15 MiB (`mrg.cloud.MAX_FLASH_IMAGE_BYTES`, 15,728,640
  bytes). A bigger file is refused before anything is built
  (`FlashImageError`).
- **When:** the file is written to the board you get and checked by reading
  it back, before your bitstream is loaded, so your design can read it from
  its first cycle. Writing takes about 10 s per MiB when the session starts.
  A reclock reloads only the bitstream, so the data stays.
- **For how long:** your session only. When the session ends (release,
  reset or expiry), the server erases what was written and checks that the
  flash reads back erased before the board goes to anyone else.

Your design reads the data through the flash ports described in
[Hardware: SPI flash](../reference/hardware.md#spi-flash-read-only). The
read engine streams it at 12.5 MB/s with quad reads; mrg-sandbox's
[`examples/spiflash_quad`](https://github.com/ManhattanReasoning/mrg-sandbox/tree/main/examples/spiflash_quad)
is a complete design that does it. For a bigger example, the SDK's
[`examples/doom`](https://github.com/ManhattanReasoning/manhattan-reasoning-sdk/tree/main/examples/doom)
runs Doom (with Freedoom's game data) from a 14 MB flash image, through
the same read engine with a line cache in front. A server without
flash-image support raises `FlashImageUnsupported` and cancels the job;
nothing is flashed.

### `RegisterMap`

A marker base class for your design's address map, subclass it and set
integer class attributes for the byte offsets. Byte offset = 4 × word offset.
Passing `registers=` to `App` is optional; it's for your own organization,
`read`/`write` take raw addresses either way.

### `@app.local_entrypoint()`

Marks the function `mrg run` calls after programming. Not called on plain
`import`/`python`, so the same file doubles as an importable module and a
runnable app.

### `secret(env_var)`

Reads a required environment variable, raising immediately if it's unset,
useful for API keys you want to fail loudly on rather than silently pass
through as `None`.

### Module-level session functions

```python
mrg.cloud.list_sessions(api_key, api_url)                # your live sessions
mrg.cloud.get_session(session_id, api_key, api_url)      # one session's info
mrg.cloud.release_session(session_id, api_key, api_url)  # release, returns job_id
```

## `mrg.Sandbox`: locked agent execution

For running an **untrusted agent**: the agent gets a locked-down container
with no API key and no network. Having vetted a candidate locally with
`mrg.build`, it calls `mrg.sandbox.promote(...)`, a file handoff on the
shared workspace, and your trusted process outside the container decides
whether to run it on real silicon.

```python
import manhattan_reasoning_gym as mrg

sb = mrg.Sandbox(files=["design.py", "agent.py"])  # mock silicon unless a key is set
result = sb.run("agent.py")
for promotion in result.promotions:
    print(promotion)
```

```python
mrg.Sandbox(
    files=(),
    *,
    isolation="locked",       # or "dev", or a custom SandboxProfile
    silicon="auto",           # "auto" | "cloud" | "mock" | a callable
    api_key=None,
    api_url=None,
    sys_clk_freq=None,
    guard=None,               # optional (design_bytes, report) -> reject reason | None
    image=None,
    poll_interval=0.2,
)
```

`sb.run(entrypoint, *, timeout=1800)` launches `entrypoint` in the container
and brokers its promotes to silicon, returning a `SandboxResult(returncode,
stdout, stderr, promotions)`.

**No gating by default**: the framework doesn't decide whether a promote is
"good enough"; the agent gates itself, and you only get a promote check if you
pass `guard=`. **The trust boundary is fixed**: the container has no key and
no network; promote is a file handoff on the shared workspace; only the
trusted process outside the container holds the key and touches silicon.

### Inside the container: `mrg.sandbox.promote`

The only function available to a sandboxed agent, it never holds a key or
calls the orchestrator directly:

```python
report = mrg.build.pnr("design.py")
if report.fits and report.timing_met:
    mrg.sandbox.promote("design.py", report, agent="demo-agent")
```

## `mrg.build`: local synth / PnR

Fast, no-cloud, no-board build feedback. The same call works everywhere: run
inside the sandbox image (toolchain present) executes in-process; run on a
plain host transparently runs the pinned Docker image and parses its JSON
report. Either way you get a `BuildReport` back.

```python
mrg.build.synth(design, *, top=None, work=None) -> BuildReport
mrg.build.pnr(
    design, *,
    top=None,                # Verilog-only top-module disambiguator
    target_mhz=None,        # legacy alias, sets both knobs below
    sys_clk_mhz=None,
    timing_target_mhz=None,
    seed=1,
    work=None,
) -> BuildReport
```

- `synth`: resource utilization only, fast, no timing analysis.
- `pnr`: full-SoC place-and-route (Fmax, `timing_met`, SoC-wide utilization).
- `design` accepts an Amaranth `.py` or plain Verilog `.v` file; `top` is the
  same Verilog-only disambiguator as `App(top=...)` (ignored for Amaranth),
  only needed when a `.v` file exposes more than one module matching the
  Wishbone contract.

`BuildReport` fields: `mode`, `ok`, `scope`, `fits`, `fmax_mhz`, `sys_clk_mhz`,
`target_mhz`, `timing_met`, `clock`, `util`, `synth_cells`, `warnings`,
`design_hash`, `toolchain`, `log_tail`, plus `.to_json()`/`.to_dict()`.

## See also

- [CLI reference](cli.md), driving all three surfaces from the terminal.
- [Examples](../examples/index.md), complete, runnable apps.
- [API Reference](../reference/index.md), the full generated docstring reference.
