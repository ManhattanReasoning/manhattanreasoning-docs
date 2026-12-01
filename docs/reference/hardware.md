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

Twenty FPGA pins are yours to drive and read: the signal pins of the 2x20
header **J39**. Add any of these ports next to the Wishbone ones, all the
same width `W` (1 to 20); bit `n` is GPIO pin `n`:

```text
input  [W-1:0] gpio_i    level on the pad, synchronised into your clock (2 flops)
output [W-1:0] gpio_o    level to drive
output [W-1:0] gpio_oe   1 = drive gpio_o onto the pad, 0 = release it
```

- **Direction is per pin, at run time**: `gpio_oe[n]` turns pin `n`'s driver
  on and off, so a pin can be an output, an input, or bidirectional. For
  open-drain lines such as I2C, keep `gpio_o` at 0 and use `gpio_oe` to pull
  low. `gpio_o` and `gpio_oe` come as a pair; with only `gpio_i` the design
  is input-only and gets input buffers only.
- **`gpio_i` is always live**, even while the pin drives, so reading it back
  shows the level actually on the pad.
- **`gpio_i` lags the pad by two clock cycles** (the synchroniser).
- **Only the first `W` pins get buffers.** The others stay unused, so to
  reach bit 13 a design needs `W` of at least 14.

| GPIO bit | J39 pin | FPGA ball | Bank | Level | I/O standard |
| --- | --- | --- | --- | --- | --- |
| 0 | 4 | D15 | 1 | 2.5 V | LVCMOS25 |
| 1 | 5 | B15 | 1 | 2.5 V | LVCMOS25 |
| 2 | 6 | C15 | 1 | 2.5 V | LVCMOS25 |
| 3 | 7 | B13 | 1 | 2.5 V | LVCMOS25 |
| 4 | 8 | B20 | 1 | 2.5 V | LVCMOS25 |
| 5 | 9 | D11 | 1 | 2.5 V | LVCMOS25 |
| 6 | 10 | E11 | 1 | 2.5 V | LVCMOS25 |
| 7 | 11 | B12 | 1 | 2.5 V | LVCMOS25 |
| 8 | 12 | C12 | 1 | 2.5 V | LVCMOS25 |
| 9 | 13 | D12 | 1 | 2.5 V | LVCMOS25 |
| 10 | 14 | E12 | 1 | 2.5 V | LVCMOS25 |
| 11 | 15 | C13 | 1 | 2.5 V | LVCMOS25 |
| 12 | 16 | D13 | 1 | 2.5 V | LVCMOS25 |
| 13 | 17 | E13 | 1 | 2.5 V | LVCMOS25 |
| 14 | 18 | A14 | 1 | 2.5 V | LVCMOS25 |
| 15 | 19 | A9 | 0 | 3.3 V | LVCMOS33 |
| 16 | 20 | B10 | 0 | 3.3 V | LVCMOS33 |
| 17 | 29 | E7 | 0 | 3.3 V | LVCMOS33 |
| 18 | 31 | A11 | 0 | 3.3 V | LVCMOS33 |
| 19 | 33 | A19 | 1 | 2.5 V | LVCMOS25 |

J39's other pins:

| J39 pins | What |
| --- | --- |
| 25, 27, 35, 37, 39 | 3.3 V |
| 3, 23 | 2.5 V |
| 21 | 5 V |
| 1, 22, 24, 26, 28, 30, 32, 34, 36, 38, 40 | GND |
| 2 | not connected |

The I/O standard follows the bank voltage, so it's per pin and not
configurable.

!!! warning "2.5 V and 3.3 V pins"
    Bank 1 pins drive a 2.5 V high. They accept inputs up to 3.6 V, so a
    3.3 V peripheral's open-drain lines with pull-ups to 3.3 V (I2C) work
    on them. A 2.5 V high may be too low for a 3.3 V push-pull input, though:
    put those signals on the bank 0 pins (bits 15-18). No pin is 5 V
    tolerant.

### Pull resistors

Each pin has a weak internal pull resistor, chosen at build time with the
`mrg_gpio_pull` attribute on any of the GPIO ports. Give it one of `UP`,
`DOWN` or `NONE` for every pin, or one value per pin, separated by spaces,
bit 0 first. Without it every pin pulls **down**, so a released, unconnected
pin reads 0. Use `NONE` on lines a peripheral pulls up itself.

=== "Amaranth"

    ```python
    self.gpio_i  = Signal(14, attrs={"mrg_gpio_pull": " ".join(["DOWN"] * 12 + ["NONE"] * 2)})
    self.gpio_o  = Signal(14)
    self.gpio_oe = Signal(14)
    ```

=== "Verilog"

    ```verilog
    (* mrg_gpio_pull = "UP" *)
    input  wire [7:0] gpio_i,
    output wire [7:0] gpio_o,
    output wire [7:0] gpio_oe,
    ```

The build fails with a message naming the problem if a GPIO port has the
wrong direction or width, if `gpio_o` comes without `gpio_oe`, or if the pull
value isn't valid. In Amaranth, a `gpio_oe` your design never drives is
exported as an input, which is also an error: drive it, even with a constant.

### Peripherals in the lab

One board has a GY-521 (MPU-6050 accelerometer and gyro) on J39: SCL on pin
17 (bit 13), SDA on pin 16 (bit 12), I2C address 0x68. The
[MPU-6050 example](https://github.com/ManhattanReasoning/manhattan-reasoning-sdk/tree/main/examples/mpu6050)
reads it with an open-drain I2C design. On a board without the module, that
example reports that no device answers. The other boards have nothing on
J39.

!!! note "Before you drive a pin"
    A board may have a peripheral on J39. Read a pin with its driver off
    before you enable it, and never drive a line a peripheral drives.

### Pins the SoC uses

These are never available to your design:

| Function | FPGA balls |
| --- | --- |
| 12 MHz clock | A10 |
| Ethernet PHY (RMII, on header J40; J40 is not exposed) | J4, K2, M5, J5, G1, N5, L5, L4, K4 |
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
