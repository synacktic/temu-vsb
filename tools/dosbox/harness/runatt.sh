#!/bin/bash
# $1 = temu binary (or REF for native tandy)
if [ "$1" = "REF" ]; then
  sed 's|^[a-z0-9]*\.com$|ASTIM.COM|' vgm_tandy.conf > /tmp/dbx/att.conf
else
  sed -e "s|^[a-z0-9]*\.com /B.*|$1.com /B /T12|" -e "s|^vgmt\.com$|ASTIM.COM|" vgm_temu.conf > /tmp/dbx/att.conf
fi
rm -f att.raw
timeout 300 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=/tmp/dbx/att.raw dosbox -conf att.conf --exit >/dev/null 2>&1
cp att.raw att_$1.raw
