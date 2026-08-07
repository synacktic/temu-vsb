#!/bin/bash
# $1 = com file, $2 = raw out
sed -e "s|^oplfm.com.*|$1|" -e "s|^vgmt\.com$||" oplfm.conf > pr.conf
rm -f pr.raw
timeout 300 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=/tmp/dbx/pr.raw dosbox -conf pr.conf --exit >/dev/null 2>&1
cp pr.raw $2
