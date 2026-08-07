import numpy as np, struct, sys
SR=48000
def load(p):
    return np.frombuffer(open(p,'rb').read(),dtype='<f4')[0::2].astype(float)*32768
def onset(x):
    w=4800; fr=np.array([np.abs(x[i*w:(i+1)*w]).mean() for i in range(len(x)//w)])
    return max(0,(np.argmax(fr>fr.max()*0.15)*w)-int(0.4*SR))
def build(ours,ref,out):
    a,b=load(ours),load(ref)
    a=a[onset(a):]; b=b[onset(b):]
    n=min(len(a),len(b),int(4.2*SR)); a,b=a[:n],b[:n]
    g=27000/max(np.abs(a).max(),np.abs(b).max(),1)
    st=np.empty(n*2,dtype='<i2')
    st[0::2]=np.clip(a*g,-32768,32767); st[1::2]=np.clip(b*g,-32768,32767)
    d=st.tobytes()
    open('/home/synacktic/Games/'+out,'wb').write(
      b'RIFF'+struct.pack('<I',36+len(d))+b'WAVEfmt '+
      struct.pack('<IHHIIHH',16,1,2,SR,SR*4,4,16)+b'data'+struct.pack('<I',len(d))+d)
    print(f"  {out:44} {n/SR:.1f}s")
for ours,out in [('opl_chk2.raw','NOISE_A_opl_tracking_vs_tandy.wav'),
                 ('opl_chk1.raw','NOISE_B_opl_parked_vs_tandy.wav'),
                 ('opl_hyw.raw','NOISE_C_hybrid_LFSR_vs_tandy.wav')]:
    build(ours,'wref.raw',out)
