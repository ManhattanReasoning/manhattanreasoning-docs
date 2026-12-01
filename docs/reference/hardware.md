# Hardware & SoC architecture

What's on the other end of `mrg run`: the board, the fixed LiteX SoC every
node boots, and the FPGA resources left over for your design.

## The board

Every node is a Lattice ECP5 FPGA, device `LFE5UM5G-85F-8BG381`. A cluster of
these boards is the pool `mrg run` schedules onto. See the
[CLI guide](../guides/cli.md) for `status` and `reset`.

## System architecture

Every board boots the same LiteX SoC: a VexRiscv CPU, a LiteEth network
stack, and a Wishbone bus, with one pluggable slot for your design.

```mermaid
flowchart LR
    PLL(["On-chip PLL"]) --> SYS["cd_sys<br/>50 MHz, fixed"]
    PLL --> USR["cd_user<br/>tunable"]

    subgraph SOC["Fixed LiteX SoC"]
        SYS --> CPU["VexRiscv CPU"]
        CPU --> BUS(("Wishbone bus"))
        BUS --> ROM["Firmware ROM"]
        BUS --> SRAM["SRAM"]
        BUS --> MAC["Ethernet MAC"]
        BUS --> BRIDGE["Clock domain bridge"]
    end

    MAC --> PHY["Ethernet PHY"]
    BRIDGE --> USR
    USR --> YOURS["Your design<br/>2 KB Wishbone window"]

    classDef focus fill:#0072ff1f,stroke:#0072ff,color:#f2f5fa,stroke-width:2px;
    class YOURS focus;
```

The control plane (`cd_sys`: CPU, bus, bridge firmware, MAC) always runs at a
fixed 50 MHz, identical on every build. Only `cd_user`, the domain your
design is instantiated in, is tunable. A clock sweep only changes your
design's clock, never the known-good infrastructure around it.

Your side of the contract is a plain Wishbone B4 peripheral, top module
`user_design`:

```text
input  clk, rst
input  wb_cyc, wb_stb, wb_we
input  [8:0]  wb_adr        (32-bit word address, 512 words)
input  [31:0] wb_dat_w
input  [3:0]  wb_sel
output [31:0] wb_dat_r
output        wb_ack        (registered, 1 cycle after cyc & stb)
```

Besides that 2 KB MMIO window, the only thing `user_design` can reach is the
board's [user GPIO pins](#user-gpio), through three optional ports. Everything
else (firmware, CPU memory, networking) is off limits and not reachable from
`user_design`.

## User GPIO

Eight FPGA pins are yours to drive and read: the PMOD header **J31**, in
standard Pmod order. Add any of these ports next to the Wishbone ones, all the
same width `W` (1 to 8); bit `n` is GPIO pin `n`:

```text
input  [W-1:0] gpio_i    level on the pad, synchronised into your clock (2 flops)
output [W-1:0] gpio_o    level to drive
output [W-1:0] gpio_oe   1 = drive gpio_o onto the pad, 0 = release it
```

- **Direction is per pin, at run time**: `gpio_oe[n]` turns pin `n`'s driver
  on and off, so a pin can be an output, an input, or bidirectional (I2C
  SDA, a tristate bus). `gpio_o` and `gpio_oe` come as a pair; with only
  `gpio_i` the design is input-only.
- **`gpio_i` is always live**, even while the pin drives, so reading it back
  shows the level actually on the pad.
- **`gpio_i` lags the pad by two clock cycles** (the synchroniser). Sample
  external signals slower than your clock, as with bit-banged SPI, I2C or a
  UART.
- **Only the first `W` pins get buffers.** The others stay unused.

| GPIO bit | J31 pin | FPGA ball | I/O standard |
| --- | --- | --- | --- |
| 0 | 1 | C6 | LVCMOS33 |
| 1 | 2 | C7 | LVCMOS33 |
| 2 | 3 | E8 | LVCMOS33 |
| 3 | 4 | D8 | LVCMOS33 |
| 4 | 7 | C8 | LVCMOS33 |
| 5 | 8 | B8 | LVCMOS33 |
| 6 | 9 | A7 | LVCMOS33 |
| 7 | 10 | A8 | LVCMOS33 |
| GND | 5, 11 | | |
| 3.3 V (VCCIO0) | 6, 12 | | |

The pins are in FPGA bank 0 at 3.3 V. They are 3.3 V signals and not
5 V tolerant. The I/O standard is fixed by the bank voltage, so it is not
configurable.

### Pull resistors

Each pin has a weak internal pull resistor, chosen at build time with the
`mrg_gpio_pull` attribute on any of the GPIO ports. Give it one of `UP`,
`DOWN` or `NONE` for every pin, or one value per pin, separated by spaces,
bit 0 first. Without it every pin pulls **down**, so a released, unconnected
pin reads 0.

=== "Amaranth"

    ```python
    self.gpio_i  = Signal(8, attrs={"mrg_gpio_pull": "UP"})
    self.gpio_o  = Signal(8)
    self.gpio_oe = Signal(8)
    ```

=== "Verilog"

    ```verilog
    (* mrg_gpio_pull = "UP UP DOWN DOWN NONE NONE NONE NONE" *)
    input  wire [7:0] gpio_i,
    output wire [7:0] gpio_o,
    output wire [7:0] gpio_oe,
    ```

The build fails with a message naming the problem if a GPIO port has the
wrong direction or width, if `gpio_o` comes without `gpio_oe`, or if the pull
value isn't valid. In Amaranth, a `gpio_oe` your design never drives is
exported as an input, which is also an error: drive it, even with a constant.

The [GPIO loopback example](https://github.com/ManhattanReasoning/manhattan-reasoning-sdk/tree/main/examples/gpio_loopback)
puts the pins behind registers you can read and write from the SDK.

!!! note "Attaching a peripheral"
    J31 is not fitted on the stock board: a peripheral needs a 2x6 header
    soldered to it, or wires to the pads. Ask us which boards in the pool
    have a peripheral attached before you rely on one.

### Pins the SoC uses

These are never available to your design:

| Function | FPGA balls |
| --- | --- |
| 12 MHz clock | A10 |
| Ethernet PHY (RMII, on header J40) | J4, K2, M5, J5, G1, N5, L5, L4, K4 |
| Board LEDs 0-7 (0-4 show SoC status; 5-7 are not exposed) | A13, A12, B19, A18, B18, C17, A17, B17 |
| Configuration flash, JTAG | dedicated configuration pins |

## Address space

| Region | Address | Size | Access |
| --- | --- | --- | --- |
| **Your design** | `0x90000000` | 2 KB (512 x 32-bit words) | Read and write, this is yours |
| Everything else | n/a | n/a | Off limits, reserved for the SoC |

## FPGA resources

Numbers below are from a real build: the LiteX SoC synthesized and placed
with a no-op placeholder in the user slot, so this is what the CPU, bus, and
networking cost before your design adds a single gate.

**Total available on the chip:**

```text
LUT       83,640
FF        83,640
BRAM         208
DSP          156
PLL            4
IO           365
```

**Used by the SoC (CPU, bus, networking), before your design:**

```text
LUT   [█▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒]   6%    5,348
FF    [█▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒]   3%    2,718
BRAM  [██▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒]  12%       25
DSP   [▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒]   2%        4
PLL   [█████▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒]  25%        1
IO    [█▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒]   4%       15
```

Each [user GPIO](#user-gpio) pin your design uses adds one IO.

**Left over for your design:**

```text
LUT   [███████████████████▒]  94%   78,292
FF    [███████████████████▒]  97%   80,922
BRAM  [██████████████████▒▒]  88%      183
DSP   [████████████████████]  98%      152
PLL   [███████████████▒▒▒▒▒]  75%        3
IO    [███████████████████▒]  96%      350
```

The [FFN accelerator example](../examples/ffn-accel.md) is a real design
sized against this same budget (3,437 LUT, 1,505 FF, 40 DSP, 6 BRAM), well
inside what's left over.

One PLL is already spent generating `cd_sys` and `cd_user`. A design that
needs its own independent clock domain has 3 PLLs left, not 4.
