# Board peripherals

Some boards have extra hardware wired to one of their headers, such as an
MPU-6050 IMU on I2C. You can ask for a board that has a given peripheral.

!!! note "Coming in the SDK release after 0.5.2"
    `peripherals=`, `--peripheral` and `mrg peripherals` need that release
    and a matching server.

## See what there is

```bash
mrg peripherals          # or: mrg peripherals --json
```

For each peripheral this shows:

- its name, which is what you ask for (for example `mpu6050`);
- its kind and bus, and its bus address if it has one;
- the I/O voltage and where each signal is wired, as an FPGA ball and a
  header pin;
- how many boards have it, and how many of those are free now.

Every board with a given name has it wired the same way, so these pins hold
whichever of those boards you get.

The listing also shows what every board has, such as the LAN8720 Ethernet
module on J40. That is standard equipment, not a peripheral: you don't need
to ask for it, and asking for it changes nothing.

## Ask for one

```python
app = mrg.App("imu_test", design="design.py", peripherals=["mpu6050"])
```

or on the command line:

```bash
mrg run imu_app.py --peripheral mpu6050
```

- You get a board that has every peripheral you asked for, never one that
  lacks one.
- If you ask for none, you get a board with none when one is free. If none
  is free, you may get an idle board that has a peripheral, but only when no
  waiting build asked for that peripheral. `mrg status` shows the
  peripherals on your session's board.
- If every board with the peripheral is busy, your build waits for one, the
  same way any build waits for a free board.
- A name no board has, or one whose boards are all out of service, is
  refused before anything is built. If the last board with it goes out of
  service while your build waits, the build fails and says why.
- Peripherals don't change what a build costs.

!!! warning "The pins aren't reachable from your design yet"
    Asking for a peripheral reserves a board that has it. Your design only
    reaches the board through its Wishbone window
    ([Hardware & SoC](../reference/hardware.md)), so it can't drive the
    peripheral's pins yet. That needs user GPIO, which isn't available yet.
