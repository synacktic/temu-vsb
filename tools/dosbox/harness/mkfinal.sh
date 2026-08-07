#!/bin/bash
v=$1; out=$2
sed -i "s|^[a-z0-9]*\.com /B.*|$v.com /B /T12|" vgm_temu.conf
rm -f cap.raw; timeout 300 env SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=/tmp/dbx/cap.raw dosbox -conf vgm_temu.conf --exit >/dev/null 2>&1
python3 - "$out" <<'PY'
import numpy as np, struct, sys
SR=48000
def load(p):
    L=np.frombuffer(open(p,'rb').read(),dtype='<f4')[0::2].astype(float)*32768
    nz=np.nonzero(np.abs(L)>200)[0]; return L[nz[0]:] if len(nz) else L
a=load('cap.raw'); b=load('cap_final_ref.raw')
def env(x,w=2400): return np.array([np.abs(x[k*w:(k+1)*w]).mean() for k in range(len(x)//w)])
ea,eb=env(a),env(b); best=(-2,0)
for L in range(-40,41):
    s=max(0,L); t=max(0,-L); m=min(len(ea)-t,len(eb)-s)
    if m<50: continue
    c=np.corrcoef(ea[t:t+m],eb[s:s+m])[0,1]
    if c>best[0]: best=(c,L)
c,L=best
if L>0: b=b[L*2400:]
elif L<0: a=a[-L*2400:]
m=min(len(a),len(b)); a=a[:m]; b=b[:m]
g=28000/max(np.abs(a).max(),np.abs(b).max(),1)
st=np.empty(m*2,dtype='<i2'); st[0::2]=np.clip(a*g,-32768,32767); st[1::2]=np.clip(b*g,-32768,32767)
d=st.tobytes()
open('/home/synacktic/Games/'+sys.argv[1],'wb').write(
  b'RIFF'+struct.pack('<I',36+len(d))+b'WAVEfmt '+struct.pack('<IHHIIHH',16,1,2,SR,SR*4,4,16)
  +b'data'+struct.pack('<I',len(d))+d)
print(f"  {sys.argv[1]:36} sync {c:.2f}  {m/SR:.1f}s")
PY
