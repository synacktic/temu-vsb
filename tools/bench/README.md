# BENCH.COM - what is TEMU actually costing?

Counts tight-loop iterations over a fixed 91-tick (~5 s) window. Whatever CPU a
resident TEMU takes shows up as a smaller count, so running it with and without
a TSR loaded gives the load directly. Build it with the DOSBox harness in
`tools/dosbox` (TASM `/m2`, TLINK `/3 /t /x`).

    BENCH.COM        loop only          - the interrupt handler's cost
    BENCH.COM /W     + tone writes      - cost of servicing a game's registers
    BENCH.COM /N     + noise-ctrl writes - the noise decode path specifically

The three modes matter because the costs are unrelated. The handler runs at a
fixed rate whatever the game does; the write paths only cost anything when a
game is writing. Measuring only the first hides a backend that is cheap per
interrupt and ruinous per write, which is exactly what the OPL build turned out
to be.

Load as a percentage is `(baseline - count) / baseline`. Per-write time is
`5e6 / (count * 128)` microseconds, minus the same figure for the baseline -
each outer iteration does 64 inner iterations of 2 writes.

## Measured (DOSBox, 386 @ 30000 fixed cycles, default rate)

Interrupt handler, idle:

    upstream            speaker   4.46%
    ours, canned noise  speaker   4.46%
    ours, LFSR noise    speaker   4.65%
    ours, canned noise  SB DAC    9.20%
    ours, LFSR noise    SB DAC    9.38%
    OPL3 tones only               3.00%     (/T12)
    hybrid                        6.94%     (/T12)
    SB full                       7.59%     (/T12)

Per trapped write:

                        tone reg          noise ctrl reg
    upstream            1.65 us           1.23 us
    ours, canned        2.14 us           1.48 us
    ours, LFSR          2.15 us           2.33 us
    OPL builds          ~69 to 84 us      -

Three things worth keeping in mind:

- The PC speaker path costs about HALF what the SB DAC path does, because
  SBOut polls the DSP status port before every write. Output device is a far
  bigger lever than anything in the mixer.
- The OPL builds are ~31x more expensive per trapped write, because FMUpdate
  reprograms every channel on every write and each OPL register write carries
  30 settling reads. At realistic game write rates it is still under 1% of the
  CPU, but it dwarfs everything else on the write path.
- Counts are bit-repeatable run to run, so differences of a few hundred are
  real. Anything at the level of one or two counts is not.

## After optimisation

Per trapped write, before and after:

    SB / speaker  tone           2.15 us -> 1.92 us   1.12x
    SB / speaker  noise ctrl     2.33 us -> 1.94 us   1.20x
    SB DAC        tone           2.30 us -> 2.06 us   1.12x
    SB DAC        noise ctrl     2.49 us -> 2.09 us   1.19x
    OPL3          tone          68.85 us -> 29.18 us  2.36x
    hybrid        tone          83.59 us -> 30.01 us  2.79x

Idle cost is unchanged in every case, because none of this touched the
interrupt handler. Reducing THAT means changing how samples reach the hardware -
the PC speaker path is already half the cost of the SB DAC path, and getting
below it would mean DMA rather than direct-DAC writes.

Build with `/dINSTR` to get the `/I` counters back; the default build no longer
carries them.

These are DOSBox cycles, not a real 386. Ordinary instruction work should carry
over reasonably; anything dominated by port I/O - SBOut's polling, the OPL
settling delays - is real ISA bus traffic and may cost relatively MORE on the
hardware, not less.
