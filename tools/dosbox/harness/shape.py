"""Compare spectral SHAPE against the reference, independent of level. A single
centroid figure can be matched by adding a pitched tone under hiss, which is not
the same sound at all - this scores the whole curve."""
import numpy as np
SR=48000
def spec(y):
    W=8192; acc=np.zeros(W//2+1)
    for i in range(0,max(1,len(y)-W),W//2): acc+=np.abs(np.fft.rfft(y[i:i+W]*np.hanning(W)))**2
    return acc, np.fft.rfftfreq(W,1/SR)
def curve(y,nb=40,lo=100,hi=12000):
    a,f=spec(y)
    edges=np.geomspace(lo,hi,nb+1); out=[]
    for i in range(nb):
        m=(f>=edges[i])&(f<edges[i+1])
        out.append(10*np.log10(max(a[m].sum(),1e-12)) if m.any() else -120)
    c=np.array(out); return c-c.mean()
def err(y,ref): 
    d=curve(y)-curve(ref); return float(np.sqrt((d**2).mean()))
def cent(y):
    a,f=spec(y); m=(f>100)&(f<16000)
    return (f[m]*a[m]).sum()/max(a[m].sum(),1e-9)
def phases(path,n,tstart=0.15):
    x=np.frombuffer(open(path,'rb').read(),dtype='<f4')[0::2].astype(float)*32768
    w=4800; fr=np.array([np.abs(x[i*w:(i+1)*w]).mean() for i in range(len(x)//w)])
    s=np.argmax(fr>fr.max()*tstart)*w
    return [x[s+int(k*0.99*SR)+2400:s+int(k*0.99*SR)+int(0.9*SR)] for k in range(n)]
