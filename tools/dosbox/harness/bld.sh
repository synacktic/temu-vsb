#!/bin/bash
# bld.sh <outname> [extra TASM defines, e.g. /dFMOUT]
OUT=$1; shift; DEF="$*"
R=/home/synacktic/uhome/Source/temu-vsb
cp $R/*.asm /tmp/dbxb/SRC/ && cp $R/temu/*.asm /tmp/dbxb/SRC/TEMU/
sed -e "s|@OUT@|$OUT.com|" -e "s|tasm /m2 temu.asm|tasm /m2 $DEF temu.asm|" /tmp/dbxb/build.tmpl > /tmp/dbxb/b.conf
rm -f /tmp/dbxb/SRC/TEMU/${OUT^^}.COM /tmp/dbxb/SRC/TEMU/$OUT.com
timeout 180 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy dosbox -conf /tmp/dbxb/b.conf --exit >/dev/null 2>&1
F=$(ls /tmp/dbxb/SRC/TEMU/ | grep -i "^$OUT\.com$")
if [ -n "$F" ]; then cp /tmp/dbxb/SRC/TEMU/$F /tmp/dbx/$OUT.com; echo "  $OUT.com  $(stat -c%s /tmp/dbx/$OUT.com) bytes  [$DEF]"
else echo "  $OUT BUILD FAILED [$DEF]"; grep -ai "error\|warning" /tmp/dbxb/SRC/TEMU/ASMLOG.TXT | head -8; fi
