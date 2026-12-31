# Quickstart

## First run in the browser

1. Open the [dashboard](https://app.manhattanreasoning.com/) and sign in with
   GitHub. Your first sign-in creates a free account. No card is required.
2. Click **Run on an FPGA** and keep the tab open. The cloud builds a Verilog
   memory and programs an available ECP5. Build and queue times vary.
3. The browser writes a random word, reads it back and shows whether it
   matched. The example releases the board automatically. If the tab closes,
   its board reservation lasts at most one minute.

The free plan renews on the first of each month (UTC). It includes **15 minutes
of board time** across all sessions and **60 cloud build minutes**. Cloud builds
round up to whole minutes, including failed and canceled builds. Board time
starts after programming and includes idle time until release or expiry.
Check [Membership](https://app.manhattanreasoning.com/#/membership) for both
balances. Local compilation uses no cloud build minutes.

## Run your own design from Python

!!! info "What you need"
    - **Python 3.12+**
    - **Docker**, needed for `mrg run`'s default local build (or pass `--cloud`),
      for `mrg synth`/`mrg pnr` and for sandboxing (the SDK runs the pinned
      toolchain image for you, you never install yosys/nextpnr/LiteX)
    - A **GitHub account** for cloud FPGA access (`mrg login`)

## 1. Install

```bash
pip install manhattan-reasoning-gym
```

The commands below use files from the SDK repository. To follow along:

```bash
git clone https://github.com/ManhattanReasoning/manhattan-reasoning-sdk.git
cd manhattan-reasoning-sdk
```

The first local build downloads the toolchain image.

If your system Python is broken or externally managed, the robust path is
`uv venv && uv pip install manhattan-reasoning-gym`.

## 2. Log in

```bash
mrg login
```

Open the link, sign in with GitHub and authorize your terminal. The CLI saves
your key at `~/.config/mrg/credentials.json`. For headless environments:

```bash
export MRG_API_KEY=...                        # already have a key
# or
mrg login --github-token <no-scope PAT>       # or $GITHUB_TOKEN
```

A no-scope personal access token is sufficient to verify your GitHub identity.

## 3. Get a local build report: no board needed

This step is optional and requires Docker.

```bash
mrg synth examples/design.py   # resource utilization, ~seconds
mrg pnr   examples/design.py   # Fmax + timing closure, ~tens of seconds
```

Both print a JSON report on stdout and exit non-zero if the build fails,
useful in scripts and CI without ever touching a real board.

## 4. Run it on real hardware

`mrg run` builds your design into a bitstream, flashes it onto a free board
and runs your app. With SDK 0.6.0 or later it builds on **your own computer**
by default; our **cloud build servers** build it when you ask for them:

| | When it's used |
| --- | --- |
| [<span class="opt-num">1</span>**Build locally**](#1-build-locally){ .quiet-link } | The default. Needs Docker. The bitstream and build log land on your own disk, and you don't wait in the cloud build queue. |
| [<span class="opt-num">2</span>**Cloud build**](#2-cloud-build){ .quiet-link } | You pass `--cloud`. Nothing to install beyond the SDK. |

```bash
mrg run examples/app.py
```

You don't pick the board: the server assigns one and gives you a
**session** for it. The board stays yours afterward, so
`mrg run --no-program`, `mrg read` and `mrg write` reach it again without
rebuilding; `mrg status` shows your session.

### <span class="opt-num">1</span> Build locally { #1-build-locally data-toc-label="① Build locally" }

`mrg run` builds the bitstream on your computer in
[Docker](https://docs.docker.com/get-docker/), uploads it, and we flash it onto
a free board and run your app. If Docker isn't installed or running, `mrg run`
stops and says so, with how to fix it; it doesn't switch to the cloud on its
own.
(SDK 0.6.0 still switched to the cloud; from 0.6.1 it stops.)

The first run downloads our public build image
(`ghcr.io/manhattanreasoning/mrg-sandbox`, about 1.7 GB, pinned per SDK
release) and shows its progress; later runs reuse it. The bitstream, manifest
and build logs are saved to `./build/<app name>/`, and the path is printed when
the build finishes. Add `build/` to your `.gitignore`. Your build also shows up
on the web dashboard, with its build log.

Multi-file designs (`--include-dir`, `--source`, discovered imports) build
locally from the same source bundle a cloud build would upload.

!!! note "Good to know"
    - **Give Docker at least 4 GB of memory.** Local builds warn when it has
      less (Docker Desktop → Settings → Resources).
    - **One local build at a time.** A second local `mrg run` waits for the
      first to finish flashing.
    - **Your machine's platform by default.** On Apple silicon the build runs
      as linux/arm64, which can give a slightly different Fmax from the cloud.
      Add `--platform linux/amd64` to match the cloud exactly (slower there).

### <span class="opt-num">2</span> Cloud build { #2-cloud-build data-toc-label="② Cloud build" }

Send us your design and our build servers turn it into a bitstream, then flash
it onto a free board and run your app (~2-3 min the first time).

```bash
mrg run --cloud examples/app.py
```

To make the cloud the default, set `MRG_BUILD=cloud`. `MRG_BUILD` takes
`auto` (the default: build locally, and if Docker isn't usable, stop with an
error; SDK 0.6.1+), `local` (the same, but explicit) or `cloud` (always build
in the cloud). A flag wins over it. Services and CI without Docker need
`MRG_BUILD=cloud` or `App(..., local=False)`. If the build is still in flight and you want to check on
it from elsewhere, `mrg jobs` lists your jobs.

### Free the board

Either way, free the board for someone else with:

```bash
mrg reset
```

`reset` is an async queued job that reflashes the base image (~1 min); poll
with `mrg status` rather than expecting it to complete instantly.

## What's next

<div class="grid cards" markdown>

-   :material-language-python: **[The Python SDK](sdk.md)**: write your own `App`, or run agents in a `Sandbox`.
-   :material-console: **[The CLI](cli.md)**: every `mrg` command.
-   :material-flask: **[Examples](../examples/index.md)**: runnable, real designs.

</div>
