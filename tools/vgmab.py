#!/usr/bin/env python3
"""Render a VGM through TEMU's pipeline (LEFT) and MAME/DOSBox's (RIGHT).

The right ear is authoritative: it is MAME's algorithm, which is literally the
code DOSBox vendors for Tandy sound. The left ear is a MODEL of TEMU's assembly
- same waveform tables, same constants, same 8-bit path - but it is a model, so
treat anything surprising as a hypothesis to confirm on the 386, not as proof.
"""
import gzip, struct, sys, json, argparse, statistics

SR_OUT   = 44100
PIT      = 1193182          # the real 8253 input clock
CHIPCLK  = 3579545          # SN76496/NCR7496 clock on a Tandy

T = json.load(open('temu_tables.json'))
MELODIC = T['MelodicSample']; NOISE_TBL = T['NoiseSample']
VOL_ORIG = [0,1,2,3,4,5,6,8,10,12,14,17,20,23,27,32]     # b6a835e / V2
VOL_2DB  = [0,1,2,2,3,3,4,5,6,8,10,13,16,20,25,32]       # the corrected curve

def s8(v): return v-256 if v > 127 else v

def parse(path):
    d = gzip.open(path,'rb').read() if path.endswith('.vgz') else open(path,'rb').read()
    assert d[:4]==b'Vgm ', 'not a VGM'
    ver = struct.unpack('<I', d[8:12])[0]
    off = 0x40
    if ver >= 0x150:
        rel = struct.unpack('<I', d[0x34:0x38])[0]
        if rel: off = 0x34+rel
    ev=[]; i=off; t=0
    while i < len(d):
        c=d[i]
        if   c==0x50: ev.append((t,d[i+1])); i+=2
        elif c==0x61: t+=struct.unpack('<H',d[i+1:i+3])[0]; i+=3
        elif c==0x62: t+=735; i+=1
        elif c==0x63: t+=882; i+=1
        elif c==0x66: break
        elif 0x70<=c<=0x7F: t+=(c&15)+1; i+=1
        elif c in (0x4F,0x30): i+=2
        else: i+=1
    return ev, t

def decode(ev):
    """VGM byte stream -> (time_in_44100_ticks, register, value) using MAME's rule."""
    out=[]; last=0; reg=[0]*8
    for t,b in ev:
        if b & 0x80:
            r=(b>>4)&7; last=r
            reg[r]=(reg[r] & 0x3f0) | (b & 0x0f)
        else:
            r=last
            if r in (0,2,4): reg[r]=(reg[r] & 0x0f) | ((b & 0x3f)<<4)
            else:            reg[r]=(reg[r] & 0x3f0) | (b & 0x0f)
        out.append((t, r, reg[r]))
    return out

# ----------------------------------------------------------------- MAME side
def render_mame(events, total, mask=0x8000, tap1=0x02, tap2=0x20, ncr=True, negate=True):
    csr = CHIPCLK//16                       # counter rate; toggle -> clock/(32n)
    vol=[0]*4
    vt=[0]*16
    o=8000.0
    for i in range(15): vt[i]=int(o); o/=1.258925412
    vt[15]=0
    period=[0x400,0x400,0x400,0]; count=[0]*4; outp=[0]*4
    RNG=mask; reg6=0
    #  Start SILENT. MAME's reset leaves every channel at attenuation 0 - i.e.
    #  loudest - with the noise period at 0, which reloads its counter to 1 and
    #  runs the LFSR at the full 223 kHz chip rate. In a real machine the driver
    #  writes volumes before anything is heard, but a VGM may not write for
    #  seconds (Maniac Mansion's first write is 4.5 s in), so rendering from
    #  MAME's literal reset state produces seconds of full-volume broadband
    #  garbage. Every VGM player starts the attenuators off instead.
    for i in range(4): vol[i]=vt[15]
    buf=bytearray(int(total/44100*SR_OUT+SR_OUT)*2)
    n=len(buf)//2
    ei=0; acc=0.0; step=csr/SR_OUT
    for smp in range(n):
        tick = smp*44100/SR_OUT
        while ei < len(events) and events[ei][0] <= tick:
            _,r,v = events[ei]; ei+=1
            c=r>>1
            if r in (0,2,4):
                period[c] = v if v!=0 else 0x400
                if r==4 and (reg6 & 3)==3: period[3]=period[2]<<1
            elif r in (1,3,5,7):
                vol[c]=vt[v & 15]
            elif r==6:
                if ncr and ((v & 4) != (reg6 & 4)): RNG=mask
                reg6=v
                period[3] = (period[2]<<1) if (v&3)==3 else (1<<(5+(v&3)))
                if not ncr: RNG=mask
        acc += step
        while acc >= 1.0:                   # clock the chip
            acc -= 1.0
            for i in range(3):
                count[i]-=1
                if count[i] <= 0:
                    outp[i]^=1; count[i]=period[i]
            count[3]-=1
            if count[3] <= 0:
                t1 = (RNG & tap1)!=0
                t2 = ((RNG & tap2) != (tap2 if ncr else 0)) and bool(reg6 & 4)
                RNG >>= 1
                if t1 != t2: RNG |= mask
                outp[3]=RNG & 1
                count[3]=period[3] if period[3] else 1
        v = sum(vol[i] for i in range(4) if outp[i])
        if negate: v = -v
        v = max(-32768, min(32767, v))
        struct.pack_into('<h', buf, smp*2, v)
    return buf, n

# ----------------------------------------------------------------- TEMU side
def render_temu(events, total, timerfreq=80, coeff=5507, voltable=None,
                period0_is_1024=False, noise='canned'):
    voltable = voltable or VOL_ORIG
    SR = PIT/timerfreq
    minfreq = (((coeff*timerfreq) >> 16)+1)*2
    scale=[[0]*256 for _ in range(16)]
    for v in range(16):
        for s in range(256):
            scale[v][s] = ((s8(s) >> 2) * voltable[v]) >> 5
    inc=[0,0,0]; pos=[0,0,0]; vol=[1,1,1]; vol4=1
    nacc=0; ninc=0; RNG=0x8000; nwhite=0; nreg=0; nhist=0
    npos=0; nfreq_old=8; nfix=15
    LV=[-117,-93,0,93,117]
    per=[0,0,0]
    nsamp=int(total/44100*SR)+int(SR)
    buf=bytearray(nsamp*2)
    ei=0
    for smp in range(nsamp):
        tick = smp*44100/SR
        while ei < len(events) and events[ei][0] <= tick:
            _,r,v = events[ei]; ei+=1
            c=r>>1
            if r in (0,2,4):
                per[c]=v
                p = v
                if p==0: p = 0x400 if period0_is_1024 else 0
                inc[c] = 0 if (p==0 or p<=minfreq) else (coeff*timerfreq)//p
            elif r in (1,3,5):
                vol[c]=16-(v & 15)
            elif r==7:
                vol4=16-(v & 15)
            elif r==6:
                if (v & 4)!=(nreg & 4): RNG=0x8000
                nreg=v; nwhite=v & 4
                p = (per[2]<<1) if (v&3)==3 else (1<<(5+(v&3)))
                ninc = 0 if p==0 else min(0xFFFF, (12288*timerfreq)//p)
                nfreq_old = [8,12,16,24][v & 3]
                nfix = max(1, (6*timerfreq)//p) if p else 1
        # ---- noise ----
        nb = 0
        if noise=='canned':
            npos = (npos + nfreq_old) & 0xFFFF
            nb = NOISE_TBL[(npos >> 5) & 2047]
        elif noise=='cannedfix':
            #  The canned multi-level waveform this pipeline demonstrably handles,
            #  stepped at MAME's CORRECT rate. The table index advances by
            #  Freq4/32 per sample, and we want it to advance at the chip's shift
            #  rate (clock/16)/period, so Freq4 = 6*TimerFreq/period.
            #  Old values were 8/12/16 - too SLOW for period 32 and 4x too FAST
            #  for period 128, wrong in opposite directions.
            npos = (npos + nfix) & 0xFFFF
            idx = (npos >> 5) & 2047
            if not nwhite: idx &= 31        # periodic: short repeat -> tonal buzz
            nb = NOISE_TBL[idx]
        else:
            nacc += ninc
            if nacc > 0xFFFF:
                nacc &= 0xFFFF
                t1 = (RNG & 0x02)!=0
                t2 = ((RNG & 0x20) != 0x20) and bool(nwhite)
                RNG >>= 1
                if t1 != t2: RNG |= 0x8000
                nhist = ((nhist<<1) | (RNG & 1)) & 0x0F
            if noise=='lfsr':      nb = 0x7C if (RNG & 1) else 0x84
            elif noise=='boxcar':  nb = LV[bin(nhist).count('1')] & 0xFF
        acc = scale[vol4-1][nb] if vol4>1 else 0
        # ---- three tones ----
        for c in range(3):
            pos[c]=(pos[c]+inc[c]) & 0xFFFF
            acc += scale[vol[c]-1][MELODIC[pos[c]>>8]]
        acc = ((acc + 128) & 0xFF) - 128          # the asm sums signed bytes: it WRAPS
        struct.pack_into('<h', buf, smp*2, acc*256)
    return buf, nsamp, SR

def sbpro_stage(buf, n, filter_on):
    """DOSBox's Sound Blaster Pro output stage, from sblaster.cpp:

        chan->SetSlewFreq(23000 * chan->freq_d_orig);
        if (mixer.filter_bypass) chan->SetLowpassFreq(23000);
        else                     chan->SetLowpassFreq(3800);

    The 3800 Hz figure is not documented by Creative - it is DOSBox's, matched by
    ear against a real CT1600. This is the stage the model was missing entirely,
    and it is a brick wall right where Maniac Mansion's noise lives (period 32 is
    about 3.5 kHz), so leaving it out flattered everything.

    Caveat worth keeping in view: the target card is an OPTi/CS4231 EMULATING a
    Pro, not a CT1600, so these numbers are a different chip's analogue stage.
    """
    import math
    cut = 3800.0 if filter_on else 23000.0
    # three cascaded one-poles ~ a gentle higher-order roll-off
    a = 1.0 - math.exp(-2.0*math.pi*cut/SR_OUT)
    z = [0.0, 0.0, 0.0]
    slew = 23000.0 * 2.0 * 32768.0 / SR_OUT      # max change per sample
    prev = 0.0
    for i in range(n):
        v = float(struct.unpack_from('<h', buf, i*2)[0])
        for k in range(3):
            z[k] += a*(v - z[k]); v = z[k]
        d = v - prev                              # slew-rate limit, as SetSlewFreq models
        if   d >  slew: v = prev + slew
        elif d < -slew: v = prev - slew
        prev = v
        struct.pack_into('<h', buf, i*2, max(-32768, min(32767, int(v))))

def resample_hold(buf, n, sr_in, n_out):
    out=bytearray(n_out*2)
    for i in range(n_out):
        j=int(i*sr_in/SR_OUT)
        if j>=n: j=n-1
        struct.pack_into('<h', out, i*2, struct.unpack_from('<h', buf, j*2)[0])
    return out

def dcblock(buf, n):
    """Remove the DC offset. MAME's mix is UNIPOLAR - each channel contributes
    vol or 0 - so it carries a large offset that real hardware AC-couples away.
    Leaving it in makes an RMS comparison meaningless and would swamp one ear."""
    vals=[struct.unpack_from('<h',buf,i*2)[0] for i in range(n)]
    m=sum(vals)/len(vals)
    for i,v in enumerate(vals):
        struct.pack_into('<h', buf, i*2, max(-32768, min(32767, int(v-m))))
    return m

def rms(buf,n):
    return statistics.mean([struct.unpack_from('<h',buf,i*2)[0]**2 for i in range(0,n,7)])**0.5

ap=argparse.ArgumentParser()
ap.add_argument('vgm'); ap.add_argument('out')
ap.add_argument('--noise', default='canned', choices=['canned','lfsr','boxcar','cannedfix'])
ap.add_argument('--coeff', type=int, default=5507, help='5507 = V2/flat, 6144 = fixed')
ap.add_argument('--voltable', default='orig', choices=['orig','2db'])
ap.add_argument('--sbfilter', action='store_true', help="model the SB Pro 3800 Hz filter (SB_FILTER=on)")
ap.add_argument('--period0', action='store_true', help='period 0 means 1024')
ap.add_argument('--T', type=int, default=80, help='TimerFreq (80 = default ~15 kHz)')
a=ap.parse_args()

ev,total = parse(a.vgm)
dec = decode(ev)
mb, mn = render_mame(dec, total)
tb, tn, tsr = render_temu(dec, total, timerfreq=a.T, coeff=a.coeff,
                          voltable=(VOL_2DB if a.voltable=='2db' else VOL_ORIG),
                          period0_is_1024=a.period0, noise=a.noise)
tb2 = resample_hold(tb, tn, tsr, mn)
sbpro_stage(tb2, mn, a.sbfilter)   # the SB path is on the TEMU ear only
dcm = dcblock(mb, mn); dct = dcblock(tb2, mn)
print(f"  DC removed: TEMU {dct:+.0f}, MAME {dcm:+.0f} (MAME's mix is unipolar)")
print(f"TEMU  model: {tsr:.0f} Hz, noise={a.noise}, coeff={a.coeff}, "
      f"voltable={a.voltable}, period0->{'1024' if a.period0 else 'silence'}")
print(f"  RMS  LEFT (TEMU) = {rms(tb2,mn):8.1f}")
print(f"  RMS RIGHT (MAME) = {rms(mb,mn):8.1f}")
st=bytearray(mn*4)
for i in range(mn):
    st[i*4:i*4+2]=tb2[i*2:i*2+2]
    st[i*4+2:i*4+4]=mb[i*2:i*2+2]
with open(a.out,'wb') as f:
    f.write(b'RIFF'+struct.pack('<I',36+len(st))+b'WAVEfmt '
            +struct.pack('<IHHIIHH',16,1,2,SR_OUT,SR_OUT*4,4,16)
            +b'data'+struct.pack('<I',len(st))+bytes(st))
print(f"wrote {a.out}  ({mn/SR_OUT:.1f}s stereo: LEFT=TEMU  RIGHT=MAME/DOSBox)")
