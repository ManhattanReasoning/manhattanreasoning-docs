# Quickstart

Install the SDK, program an FPGA, and run a real workload, in a few minutes,
headless-friendly (no browser required if you'd rather use a token).

!!! info "What you need"
    - **Python 3.12+**
    - **Docker**, for local synth/PnR feedback and sandboxing (the SDK runs the
      pinned toolchain image for you, you never install yosys/nextpnr/LiteX)
    - An **allowlisted API key** for cloud FPGA access (`mrg login`)

## 1. Install

```bash
pip install manhattan-reasoning-gym
docker pull ghcr.io/manhattanreasoning/mrg-sandbox:latest
```

If your system Python is broken or externally managed, the robust path is
`uv venv && uv pip install manhattan-reasoning-gym`.

## 2. Log in

```bash
mrg login
```

Opens a GitHub device-flow login in your browser and stores the resulting API
key at `~/.config/mrg/credentials.json`. Headless / CI environments can skip
the browser entirely:

```bash
export MRG_API_KEY=...                        # already have a key
# or
mrg login --github-token <no-scope PAT>       # or $GITHUB_TOKEN
```

A no-scope personal access token is sufficient, it's only used to read your
GitHub username against the allowlist.

## 3. Get a local build report: no board needed

```bash
mrg synth examples/design.py   # resource utilization, ~seconds
mrg pnr   examples/design.py   # Fmax + timing closure, ~tens of seconds
```

Both print a JSON report on stdout and exit non-zero if the build fails,
useful in scripts and CI without ever touching a real board.

## 4. Run it on real hardware

We offer two ways to build your design, and both end with it running on a real
FPGA. Pick either one:

| | Best when |
| --- | --- |
| [<span class="opt-num">1</span>**Cloud build**](#1-cloud-build){ .quiet-link } | You're getting started. Nothing to install beyond the SDK. |
| [<span class="opt-num">2</span>**Build locally**](#2-build-locally){ .quiet-link } | You want the bitstream and build log on your own disk, or the cloud build queue is busy. |

When you're done, [**Free the board**](#free-the-board){ .quiet-link } with `mrg reset`.

### <span class="opt-num">1</span> Cloud build { #1-cloud-build data-toc-label="① Cloud build" }

Send us your design file and our build servers turn it into a bitstream,
then flash it onto a free board and run your app.

```bash
mrg run examples/app.py
```

`mrg run` submits the design, builds it (~2-3 min the first time), and flashes
it onto a board. You don't pick the board: the server assigns one and gives
you a **session** for it. The board stays yours afterward, so
`mrg run --no-program`, `mrg read` and `mrg write` reach it again without
rebuilding; `mrg status` shows your session. If the build is still in flight
and you want to check on it from elsewhere, `mrg jobs` lists your jobs.

### <span class="opt-num">2</span> Build locally { #2-build-locally data-toc-label="② Build locally" }

You can also build the bitstream on your own computer and upload it. We then
flash it onto a free board and run your app, the same way as a cloud build.
You need [Docker](https://docs.docker.com/get-docker/) running and SDK 0.4.0
or later (`pip install -U manhattan-reasoning-gym`).

```bash
mrg run --local examples/app.py
```

The first run downloads our public build image
(`ghcr.io/manhattanreasoning/mrg-sandbox`, about 1.7 GB) and shows its
progress; later runs reuse it. The bitstream, manifest and build logs are
saved to `./build/<app name>/`, and the path is printed when the build
finishes. Add `build/` to your `.gitignore`.

!!! note "Limits"
    - **Single design file only.** Multi-file designs (`--include-dir`,
      `--source`) are not supported with `--local` yet.
    - **One local build at a time.** A second `mrg run --local` waits for the
      first to finish flashing.
    - **Your machine's platform by default.** On Apple silicon the build runs
      as linux/arm64, which can give a slightly different Fmax from the cloud.
      Add `--platform linux/amd64` to match the cloud exactly (slower there).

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
