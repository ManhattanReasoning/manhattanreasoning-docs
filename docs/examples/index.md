# Examples

Runnable apps from the [`manhattan-reasoning-sdk`](https://github.com/ManhattanReasoning/manhattan-reasoning-sdk/tree/main/examples)
repo. Each is a complete `mrg.cloud.App` you launch with `mrg run`.

<div class="grid cards" markdown>

-   :material-hand-wave: **[Hello Wishbone](hello-wishbone.md)**

    The minimal smoke test, write a pattern to an echo RAM and read it back.
    Start here to verify the interface contract.

-   :material-file-code: **[Verilog Hello](verilog-hello.md)**

    The same echo RAM as Hello Wishbone, written as plain Verilog instead of
    Amaranth, to demonstrate submitting a hand-written `.v` design directly.

-   :material-file-tree: **[Multi-file](multi-file.md)**

    A Verilog design split across a top module, a submodule and an included
    header. `mrg run` finds the extra files automatically; the client never
    lists them.

-   :material-check-decagram: **[SAT solver](sat-solver.md)**

    A brute-force boolean satisfiability solver in hardware, up to 10
    variables: every clause is checked in parallel each cycle while a counter
    sweeps the assignments. The naive baseline to improve on.

-   :material-brain: **[BERT feed-forward](bert-ffn.md)**

    A small BERT encoder block whose whole feed-forward sublayer (both
    projections, requantization and GELU) runs on the FPGA in one call, on the
    FFN accelerator. Attention and LayerNorm stay on the host.

-   :material-chip: **[FFN accelerator](ffn-accel.md)**

    A streaming, tiled INT8 engine that runs the BERT feed-forward sublayer
    entirely in silicon: a parallel MAC grid, on-chip requantization and a
    GELU lookup table.

-   :material-compass: **[MPU-6050 over I2C](mpu6050.md)**

    Start with Python-controlled I2C, then move the controller onto the FPGA.
    Compare host CPU time and see how the FPGA captured 60 motion samples
    at 100 Hz without dropping a frame.

-   :material-gamepad-variant: **[VGA pong: live view](vga-pong.md)**

    A one-player pong drawn by the FPGA. Watch and play it in your browser
    with `mrg run --view`. Its framebuffer + virtual keyboard module
    (`mrw_vga_adapter.v`) drops into your own designs.

-   :material-skull: **[Doom: a CPU in your design](doom.md)**

    A RISC-V CPU you put on the FPGA runs Doom (with Freedoom's game data)
    from a 14 MB per-session flash image. Play it in your browser with
    `mrg run --view`.

</div>

!!! tip "Before you run"
    `pip install manhattan-reasoning-gym`, `mrg login`, and confirm a board is
    `idle` (`mrg status`). See the [Quickstart](../guides/quickstart.md).

## Community examples

Hardware designs written by others, run on the boards unchanged. The design
stays its author's: each example credits them at the top and fetches their
code from their own repository. The example adds only the harness that runs
it on a board.

<div class="grid cards" markdown>

-   :material-lightning-bolt: **[HFT UDP echo](hft-udp-echo.md)**

    A 2-cycle cut-through UDP echo core from an HFT challenge, by
    [@sumit-git-hub-design](https://github.com/sumit-git-hub-design), run on
    silicon: frames stream through it from BRAM at full rate while hardware
    counters measure the latency. No Vivado.

</div>
