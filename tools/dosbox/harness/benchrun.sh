#!/bin/bash
# $1 = TSR command line (empty for baseline), $2 = bench args, $3 = tag
cat > bconf.conf <<CONF
[dosbox]
machine=svga_s3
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
tandy=off
[autoexec]
mount c /tmp/dbx
c:
$1
BENCH.COM $2 > BOUT.TXT
exit
CONF
rm -f BOUT.TXT bout.txt
timeout 300 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy dosbox -conf bconf.conf --exit >/dev/null 2>&1
R=$(cat BOUT.TXT 2>/dev/null || cat bout.txt 2>/dev/null)
echo "$3|$R"
