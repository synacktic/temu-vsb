# Headless DOSBox test harness

Measures what TEMU actually produces, with no 386, no game and no ears.

    rm -f cap.raw
    SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=$PWD/cap.raw \
      dosbox -conf temu-sb.conf --exit
    python3 -c "import analyse; analyse.fundamental('TEMU /B')"

`mkstim.py` hand-assembles `STIM.COM`, a DOS program that drives the Tandy chip
through steady test signals - tones, white noise, periodic noise - by writing
port C0h directly. Steady signals are used deliberately: a spectrum is far more
diagnostic than an A/B, and unlike a game it needs no input and exits cleanly.
It waits on the BIOS tick at 0040:006C, which is memory rather than a port and
so is not one of the things TEMU traps.

`reference-tandy.conf` runs DOSBox's own Tandy emulation, which vendors MAME's
sn76496 - the authoritative reference. `temu-sb.conf` runs TEMU instead.

Validated: the reference measures 223.3 Hz against a target of 223.7 (-0.2%),
and TEMU measures 198.3 Hz (-11.3%), independently rediscovering the pitch bug
fixed in 67aa0b9 - which the b6a835e-based builds do not contain.

## Two traps that cost hours here, both mine

**The capture is float32 stereo, not int16.** SDL2 negotiates float, and reading
it as int16 and de-interleaving gives random-looking values in correlated pairs
that are extremely convincing as "garbage audio". Every wrong conclusion in the
first pass came from this. If output looks like noise, check the format before
believing anything.

**DOS writes files in UPPERCASE.** `cat help.txt` finds nothing while HELP.TXT
sits there; on a case-sensitive filesystem this reads as "the program produced no
output".

And one that was not mine: a stray `00` byte in the stimulus is a DATA byte, so
after a volume latch it sets that channel's attenuation to 0 - full volume. An
accidental one made the noise channel blast for an entire run. Which was at
least a neat confirmation that the data-byte decode fix works as MAME specifies.
