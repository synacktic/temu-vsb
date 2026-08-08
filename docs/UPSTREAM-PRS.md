# Sending this back upstream

Upstream is `volkertb/temu-vsb`; its tip when this fork started was `dec4656`.
The work here is 4891 added lines across 50 files, but two thirds of that is a
measurement harness that does not belong in the emulator. What upstream would
actually be reviewing is about 1600 lines in `temu/`, and the part that is pure
bug fix is **91 lines of code**.

Sizes below are lines of CODE, with comment lines counted separately, because
the commit messages and in-source notes here are deliberately long for our own
future reference and should be trimmed before sending. Move the measurements
into the PR description instead.

## Tier 1 - bug fixes. Send these first.

Each stands alone against `dec4656`, each is independently verifiable, and none
depends on another.

| # | PR | code | notes |
|---|----|-----:|-------|
| 1 | A data byte updates the last REGISTER, not the last channel | 25 | The missing notes. Largest audible fix |
| 2 | Correct tone pitch; a period of 0 means 1024, not silence | 9 | Was about 1.9 semitones flat |
| 3 | Volume table: a true 2 dB per step | 1 | One `db` line. Mid-range was up to 4 dB hot |
| 4 | Noise rate follows tone 2 when mode 3 is selected | 51 | Includes the BX-clobber fix it depends on |
| 5 | An NCR ignores data bytes to volume and noise registers | 5 | Five lines. The buzz |

**PR 5 needs an honest preamble.** MAME ships this rule commented out and marked
not-hardware-verified. The MiSTer Tandy core does not implement it at all - it
uses jotego's JT89, an SN76489AN clone, which keeps those bytes. DOSBox enables
it, and we follow DOSBox. The evidence is strong: it explains the crash sounding
right, the canned table sounding right, and forced-white sounding right, all at
once, and nothing else did. But it is an inference about an NCR8496 and nobody in
that chain has scoped one. Say so in the PR rather than letting a maintainer find
it.

## Tier 2 - features, in dependency order

| # | PR | code | depends on |
|---|----|-----:|-----------|
| 6 | Sound Blaster DAC output (`/B`) | 82 | - (includes the DSP desync fix, which only matters with /B) |
| 7 | LFSR noise generator | 68 | best after 1-5 |
| 8 | OPL/FM backend | 397 | 6 |
| 9 | Hybrid engine | 27 | 6, 8 |
| 10 | Merge into one binary, switches, `/C` chip select | 343 | all of the above |

## Do not send

| | code | why |
|---|-----:|-----|
| `/U` unload | 87 | Hard-hangs the machine. Unresolved |
| Instrumentation `/I` | 135 | Scaffolding for this investigation, not general value |
| Write-path optimisation | 93 | Mostly gating the instrumentation it depends on |
| Harness `tools/` | 2704 | A research tool. Its own repo, if anywhere |

## Why the OPL backend is the big one

It is not a modification, it is a second sound driver. The SN76496 and the OPL
have nothing in common beyond both making noise, so every quantity has to be
translated:

    FMInit            98   programs about 40 registers: four melodic channels,
                           the rhythm section, waveform select, the OPL3 NEW bit
    FMNoiseWhite      49   the OPL has no noise on melodic channels, so white
                           noise is rhythm-mode snare with its pitch mapped
    FMUpdate          49   per-channel dispatch off LastReg
    FMSetPitch        46   SN period -> fnum + block: a 32-bit divide and a
                           normalisation loop
    FMNoisePeriodic   22   periodic noise is not noise - a square on channel 3
    FMSetVol          21   4-bit attenuation at 2 dB -> 6-bit TL at 0.75 dB
    FMWrite           19   register write with settling delays
    FMSetBD            6   rhythm trigger, written only when it changes

Roughly 310 lines of that, plus OPL2 compatibility, three noise sub-modes
(parked, rate-tracking, frozen) and their switches. 158 of the region's 426
lines are comment, recording what was measured and which approaches failed.

A maintainer could reasonably take tiers 1 and 2 up to PR 7 and stop. The OPL
work is the most interesting part of this fork and the least likely to be wanted
in a program whose name is "Tandy emulator for PC speaker and Covox".
