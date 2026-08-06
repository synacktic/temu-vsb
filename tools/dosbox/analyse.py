import numpy as np, sys
def load(p='cap.raw'):
    a=np.frombuffer(open(p,'rb').read(),dtype='<f4')[0::2].astype(float)*32768.0
    return a, 48000
def report(label):
    L,SR=load()
    nz=np.nonzero(np.abs(L)>200)[0]
    if not len(nz): print(f"  {label:22} SILENT"); return
    s=min(nz[0]+SR//2, max(0,len(L)-SR))
    seg=L[s:s+SR//2]*np.hanning(SR//2); sp=np.abs(np.fft.rfft(seg)); f=np.fft.rfftfreq(SR//2,1/SR); sp[f<40]=0
    k=np.argmax(sp); t=sp[max(0,k-3):k+4].sum()/max(sp.sum(),1e-9)
    print(f"  {label:22} {len(L)/SR:5.1f}s  peak {f[k]:7.1f}Hz  tonality {t:.2f}  RMS {np.sqrt((L[s:s+SR]**2).mean()):6.0f}")
if __name__=='__main__': report(sys.argv[1])

def fundamental(label):
    L,SR=load()
    nz=np.nonzero(np.abs(L)>200)[0]
    if not len(nz): print(f"  {label:22} SILENT"); return
    s=min(nz[0]+SR//2, max(0,len(L)-SR)); seg=L[s:s+SR]
    seg=seg-seg.mean()
    ac=np.correlate(seg,seg,'full')[len(seg)-1:]
    lo,hi=int(SR/2000),int(SR/60)          # search 60..2000 Hz
    lag=lo+int(np.argmax(ac[lo:hi]))
    print(f"  {label:22} fundamental {SR/lag:7.1f} Hz   (target 223.7)   "
          f"error {100*(SR/lag/223.72-1):+6.1f}%")
