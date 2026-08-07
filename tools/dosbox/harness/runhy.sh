#!/bin/bash
sed -e "s|^oplhy.com.*|$1|" -e "s|^vgmt\.com$|$2|" hy.conf > h.conf
rm -f h.raw
timeout 300 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=/tmp/dbx/h.raw dosbox -conf h.conf --exit >/dev/null 2>&1
cp h.raw opl_$3.raw; echo "  opl_$3.raw $(stat -c%s opl_$3.raw)"
