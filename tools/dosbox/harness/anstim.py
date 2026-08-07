import numpy as np, sys
SR=48000
NAMES=["tone p500","tone p100","white p32","white p128","periodic p32"]
def load(p): return np.frombuffer(open(p,'rb').read(),dtype='<f4')[0::2].astype(float)*32768
def phases(x):
    e=np.abs(x); w=4800
    fr=np.array([e[i*w:(i+1)*w].mean() for i in range(len(e)//w)])
    s=np.argmax(fr>fr.max()*0.15)*w
    return [x[s+int(k*0.99*SR)+2400:s+int(k*0.99*SR)+int(0.9*SR)] for k in range(5)]
def spec(x):
    w=8192; acc=np.zeros(w//2+1)
    for i in range(0,max(1,len(x)-w),w//2): acc+=np.abs(np.fft.rfft(x[i:i+w]*np.hanning(w)))**2
    return acc, np.fft.rfftfreq(w,1/SR)
def peak(x):
    a,f=spec(x); m=f>50; return f[m][np.argmax(a[m])]
def cent(x):
    a,f=spec(x); m=(f>100)&(f<16000); return (f[m]*a[m]).sum()/max(a[m].sum(),1e-9)
def rms(x): return 20*np.log10(max(np.sqrt((x**2).mean()),1e-9))
ref=phases(load('sref.raw')); tst=phases(load(sys.argv[1]))
print(f"{'phase':13} {'ref':>9} {'test':>9} {'err':>9}   {'lvl dB':>7}")
for i,n in enumerate(NAMES):
    if i<2:
        a,b=peak(ref[i]),peak(tst[i])
        print(f"{n:13} {a:>8.0f}H {b:>8.0f}H {100*(b-a)/a:>+8.1f}%  {rms(tst[i])-rms(ref[i]):>+7.1f}")
    else:
        a,b=cent(ref[i]),cent(tst[i])
        print(f"{n:13} {a:>8.0f}c {b:>8.0f}c {b/a:>8.2f}x  {rms(tst[i])-rms(ref[i]):>+7.1f}")
