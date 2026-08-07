#!/bin/bash
# bldrev.sh <commit> <outname>
cd /home/synacktic/uhome/Source/temu-vsb
git worktree remove --force /tmp/wtb 2>/dev/null
git worktree add -q --detach /tmp/wtb $1
cp /tmp/wtb/*.asm /tmp/dbxb/SRC/ && cp /tmp/wtb/temu/*.asm /tmp/dbxb/SRC/TEMU/
sed -e "s|@OUT@|$2.com|" /tmp/dbxb/build.tmpl > /tmp/dbxb/b.conf
rm -f /tmp/dbxb/SRC/TEMU/${2^^}.COM /tmp/dbxb/SRC/TEMU/$2.com
timeout 180 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy dosbox -conf /tmp/dbxb/b.conf --exit >/dev/null 2>&1
F=$(ls /tmp/dbxb/SRC/TEMU/ | grep -i "^$2\.com$")
if [ -n "$F" ]; then cp /tmp/dbxb/SRC/TEMU/$F /tmp/dbx/$2.com; echo "  $2.com  $(stat -c%s /tmp/dbx/$2.com) bytes  ($1)"
else echo "  $2 FAILED ($1)"; grep -ai error /tmp/dbxb/SRC/TEMU/ASMLOG.TXT|head -3; fi
git worktree remove --force /tmp/wtb 2>/dev/null
