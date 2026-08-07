# The measurement harness

Everything here was written to answer questions that listening could not settle,
and it lives in the repository rather than in /tmp because most of it took
longer to get right than the code it was measuring.

Nothing here needs the 386. DOSBox builds TEMU byte-identically (see
../BUILDING.md) and its Tandy emulation is the reference these tools compare
against - it vendors MAME's SN76496 core, so "matches DOSBox" means "matches
MAME".

## Paths

The scripts assume a working directory holding the built .COM files and a build
sandbox with TASM/TLINK. Set them at the top of the scripts:

    WORK=/tmp/dbx       captures, stimuli, built binaries
    SANDBOX=/tmp/dbxb   BIN/ (TASM, TLINK), SRC/, SRC/TEMU/

Those are scratch by design - they are rebuildable. The SOURCES are not, which
is why the generators are here.

## Building

    bld.sh <name> [defines]          build from the repo working tree
    bldfrom.sh <srcdir> <name> [d]   build from a modified copy, for experiments
    bldrev.sh <commit> <name>        build any historical revision

`bldfrom.sh` is the one to reach for when trying something out: copy the tree,
patch it, build it, measure it, and only bring it back here if it wins. DOS
writes uppercase filenames - the scripts allow for it, which cost an hour once.

## Stimuli

    mkstim.py       hand-assembled .COM that drives the SN76496 through steady
                    states. Tones, white noise at each rate, periodic noise.
                    Waits on the BIOS tick at 0040:006C, which is memory rather
                    than a port and so is not something TEMU traps.
    mkvgm2.py       VGM -> .COM replayer. INNER is a calibration knob; each
                    engine runs at its own speed, so calibrate per build or the
                    tracks drift apart. calfm.py binary-searches it.
    oplprobe.py     programs the OPL3 rhythm section directly and holds each
                    configuration for a second. This is how the rhythm voices
                    were characterised - do not guess at them, measure.

Build stimuli with GAPS between phases. A stimulus with phases back to back is
one continuous wash that cannot be judged by ear, and the mode boundaries are
invisible.

## Measuring

    shape.py        RMS error across the whole spectrum, level-independent.
    anstim.py       per-phase pitch, centroid and level against a reference.
    oplan.py        centroid and level for probe captures.
    benchrun.sh     CPU load, with ../..(/tools/bench)/bench.asm

CALIBRATION, without which the numbers mean nothing:

    the sample-based LFSR         2.3 to 3.8 dB   (sounds right)
    the OPL rhythm snare          9 to 12 dB      (does not)
    reference period 32 vs 128    7.07 dB         (the chip's own extremes)

Anything scoring near the first is good; near the second is not; and a change
smaller than the third is smaller than the difference between two noise modes.

## What the metrics cannot see

Learned the hard way, in this order:

- CENTROID alone is worthless. A bright peak plus a flat tail averages to the
  right answer while sounding nothing like noise. Both the canned sample table
  and the rate-tracking OPL snare scored well on it and were audibly wrong.
- SHAPE error is better but is not the whole story either. It is computed
  level-independent, so it cannot see that a wrong-sounding noise gets more
  acceptable as it gets quieter.
- WHOLE-MIX band error drowns the noise channel entirely. The OPL build's +12 dB
  at 7-12 kHz is square-wave harmonics from the TONE channels; it reads the same
  whatever the noise is doing.

The frozen-phase snare (/F) measures worse on every one of those and was picked
out immediately by ear as the closest of the OPL options. That is not yet
explained. Do not trust a number here without listening, and do not trust
listening without a number.
