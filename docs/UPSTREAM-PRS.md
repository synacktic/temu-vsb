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

### Evidence for PR 1, from the SN76489 reference

SMS Power's SN76489 documentation names this exact bug as a known
inaccurate-emulator pattern, with a game and a symptom:

> There were a couple of ways to handle SN76489 writes in older, inaccurate
> emulators:
> - Latch only the tone registers, and leave them latched when other types of
>   data (volume, noise) are written. This gives a "squawk" effect on SMS Micro
>   Machines' title screen, which drowns out the "eek".
> - Latch tone registers, and "unlatch" when other types are written. When a
>   data byte is written with it unlatched, the data is discarded. This fixes
>   the "squawk" but leaves the "eek".

The first is what TEMU did: LastChannel is only ever written inside Sound, so it
only ever names a TONE channel. The correct rule is stated plainly in the same
document - "The latched register is NEVER cleared by a data byte" - which is
what LastReg implements. Worth quoting in the PR; it is independent of anything
measured here.

The same document settles the SN half of the chip question. A data byte DOES
reach the 4-bit registers on a TI part: "If a data byte is written, the low 4
bits of DDDDDD update the 4-bit volume value. However, this is unnecessary", and
for the noise register "its low 3 bits update the shift rate and mode in the
same way". So the two chips genuinely differ, and it is not possible that both
ignore the byte.

Note the irony for PR 5: the NCR's reported hardware behaviour - discard the
data byte for those registers - is listed above as the SECOND wrong way to
emulate a TI chip. What the SN76489 world calls an emulator inaccuracy appears
to be what the clone actually does.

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

---

# Branch layout

The fork is `synacktic/temu-vsb`, whose default branch is `enhanced` so the
repository page shows the work rather than an unchanged copy of upstream.

    upstream        volkertb/temu-vsb        the original
    origin          synacktic/temu-vsb       the fork

    main            tracks upstream/main, clean. PR branches fork from here
    enhanced        everything. Releases are built from this
    fix/*           one branch per PR, each off main, each self-contained

Do NOT branch a PR off `enhanced` - it carries thirty commits upstream has never
seen, and a PR from it would ask a maintainer to take all of them.

## The four PR branches, ready to send

| branch | commit | state |
|--------|--------|-------|
| `fix/volume-table` | 2747d37 | cherry-picked clean |
| `fix/tone-pitch` | 3fdc578 | cherry-picked clean |
| `fix/data-byte-register` | ab800d9 | hand-authored against upstream |
| `fix/ncr-data-byte` | ec9d622 | stacked on the one above |

The last two would not cherry-pick: the data-byte fix was originally written
after the instrumentation commit, and the NCR rule sits on top of it. Both were
written fresh against `dec4656`, and both assemble.

`fix/ncr-data-byte` is stacked deliberately - it cannot exist without the
register-dispatch fix beneath it, so send them in that order or squash them.

STILL UNVERIFIED: the hand-authored data-byte fix assembles and produces the
right size, but has not been A/B'd against unmodified upstream. Upstream predates
/B, so it has to be tested through the PC speaker or a Covox, and the first
attempt at that came back silent from both builds - the test rig, not the fix.
Do that before sending.

## The noise-rate fix is NOT here, and why

`f9b7ecc` (the rate following tone 2 in mode 3) will not cherry-pick either, and
unlike the other two it cannot simply be rewritten. It operates on NoiseInc,
which only exists once the LFSR is in. Upstream drives its noise from Freq4 out
of the NoiseFreq table, whose fourth entry is a fixed 0018h - upstream never
implemented tracked mode at all. Worse, the noise phase runs on a different
scale from the tones (a 2048-entry table indexed by position>>5 against 256 by
>>8), so the conversion needs working out rather than transcribing.

It is a real MAME conformance gap and worth sending eventually, but as new work
against the table-based noise, with its own testing.

# The SN/NCR question

Selectable chip behaviour costs about 30 lines, but it lands in four places and
three of them are inside PRs above:

| site | code | lands in |
|------|-----:|----------|
| `SetChipType`, the parameter table | 18 | new |
| ISR LFSR - taps, mask, invert made patchable | 12 | the LFSR PR |
| `Register6` - reset-rule branch | 2 | the LFSR PR |
| `OutC0_AL` - data-byte branch | 2 | `fix/ncr-data-byte` |
| `/C` switch, variable, reconfig entry | 6 | new |

Plus one thing that is not a line count: the shift register had to widen from 16
to 32 bits, because the TI feedback mask is 17 bits (10000h). That changes the
ISR's inner loop for BOTH chips, in a path that runs 12000 times a second.

**If upstream defaults to NCR** and SN is a later patch: the LFSR PR stays at 68
lines with the constants folded in, the register stays 16-bit, and
`fix/ncr-data-byte` stays at 5 lines. The SN patch afterwards costs ~30 lines
plus the widening, and reopens both files.

**If upstream defaults to SN** and NCR is a later patch: the 32-bit register is
needed anyway, so that saving is not available. But `fix/ncr-data-byte`
disappears entirely - the SN's behaviour IS "apply the byte", so there is
nothing to fix. The NCR patch afterwards costs ~35 lines and reintroduces that
logic as a branch.

So the honest framing changes with the default. Under SN, the NCR rule is not a
bug fix at all; it is an optional compatibility feature, and given MAME ships it
disabled and MiSTer's Tandy core does not implement it, a maintainer could
reasonably take that view.

WHAT WOULD SETTLE IT: how many Tandy titles actually send a stray data byte to
register 6. If most do, NCR is plainly the right default. If Maniac Mansion is
unusual, it is a compatibility option. The probe already exists - it is the
build that gates the noise on one bit of the noise register at a time - so
pointing it at a batch of games is cheap.
