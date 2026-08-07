#!/bin/bash
# capgame.sh <seconds> <tag:tsr-command> [tag:tsr-command ...]
#
# Capture the game through several backends AT ONCE, and stop each after N
# seconds rather than waiting for the program to end. Serial full-length runs
# were costing minutes per build for a passage that is over by 20 seconds.
# Pass "-" as the command for a no-TSR reference run.
SECS=$1; shift
GAME=${GAME:-MDT.EXE}
# PRE runs before the game - e.g. PRE='autotype -w 6 -p 1 esc' to skip an intro
DIR=${DIR:-$HOME/Games/md}
WORK=${WORK:-/tmp/dbx}
pids=()
for spec in "$@"; do
  tag="${spec%%:*}"; cmd="${spec##*:}"
  [ "$cmd" = "-" ] && { mach=tandy; tand=on; line="rem reference"; } || { mach=svga_s3; tand=off; line="$cmd"; }
  cat > $WORK/cap_$tag.conf <<CONF
[dosbox]
machine=$mach
[cpu]
core=normal
cputype=386
cycles=fixed 30000
[sblaster]
sbtype=sbpro2
sbbase=220
irq=7
dma=1
oplmode=opl3
[mixer]
rate=48000
[speaker]
pcspeaker=none
tandy=$tand
[autoexec]
mount c $DIR
c:
${PRE:-rem no pre-command}
$line
$GAME
CONF
  rm -f $WORK/cap_$tag.raw
  ( timeout -s KILL $SECS env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk \
      SDL_DISKAUDIOFILE=$WORK/cap_$tag.raw dosbox -conf $WORK/cap_$tag.conf >/dev/null 2>&1 ) &
  pids+=($!)
done
wait "${pids[@]}" 2>/dev/null
for spec in "$@"; do
  tag="${spec%%:*}"
  printf "  %-10s %s bytes\n" "$tag" "$(stat -c%s $WORK/cap_$tag.raw 2>/dev/null || echo 0)"
done
