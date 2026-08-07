import numpy as np, sys, json
SR=48000
def stats(path,n):
    x=np.frombuffer(open(path,'rb').read(),dtype='<f4')[0::2].astype(float)*32768
    w=4800; fr=np.array([np.abs(x[i*w:(i+1)*w]).mean() for i in range(len(x)//w)])
    s=np.argmax(fr>fr.max()*0.15)*w
    out=[]
    for k in range(n):
        y=x[s+int(k*0.99*SR)+2400:s+int(k*0.99*SR)+int(0.9*SR)]
        W=8192; acc=np.zeros(W//2+1)
        for i in range(0,max(1,len(y)-W),W//2): acc+=np.abs(np.fft.rfft(y[i:i+W]*np.hanning(W)))**2
        f=np.fft.rfftfreq(W,1/SR); m=(f>100)&(f<16000)
        cen=(f[m]*acc[m]).sum()/max(acc[m].sum(),1e-9)
        lvl=20*np.log10(max(np.sqrt((y**2).mean()),1e-9))
        out.append((cen,lvl))
    return out
