#!/bin/bash
# runopl.sh <binary+args> <stimulus com> <outtag>
sed -e "s|^oplfm.com.*|$1|" -e "s|^vgmt\.com$|$2|" oplfm.conf > /tmp/dbx/o.conf
rm -f o.raw
timeout 300 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=/tmp/dbx/o.raw dosbox -conf o.conf --exit >/dev/null 2>&1
cp o.raw opl_$3.raw; echo "  opl_$3.raw $(stat -c%s opl_$3.raw)"
