"""Generate a VGM replayer that CALIBRATES ITSELF instead of trusting a constant.

The earlier replayer timed with a fixed busy loop, tuned once against one DOSBox
at fixed cycles. Move it to any other machine - a real 386, a different cycle
count - and it plays at whatever speed that machine happens to give. This one
measures the machine at startup against the BIOS tick and works out its own
delay, so it runs at the right speed anywhere.

  python3 mkplayer.py <in.vgz> <out.asm> [--drums] [--seconds N]

--drums forces the three tone channels to attenuation 15, leaving the noise
channel alone, WITHOUT removing any writes - the write count has to stay the
same or the trap load changes and with it the timing.
"""
import gzip, struct, sys

def parse(path, seconds):
    d = gzip.open(path, 'rb').read()
    rel = struct.unpack('<I', d[0x34:0x38])[0]; off = 0x34 + rel
    ev = []; i = off; t = 0
    while i < len(d):
        c = d[i]
        if   c == 0x50: ev.append((t, d[i+1])); i += 2
        elif c == 0x61: t += struct.unpack('<H', d[i+1:i+3])[0]; i += 3
        elif c == 0x62: t += 735; i += 1
        elif c == 0x63: t += 882; i += 1
        elif c == 0x66: break
        elif 0x70 <= c <= 0x7F: t += (c & 15) + 1; i += 1
        elif c in (0x4F, 0x30): i += 2
        else: i += 1
    return [e for e in ev if e[0] <= seconds * 44100]

def emit(vgm, out, drums=False, seconds=13.0):
    ev = parse(vgm, seconds)
    items = []; prev = 0
    for t, v in ev:
        items.append((min(t - prev, 65000), v)); prev = t
    if drums:
        last = None; fixed = []
        for d, v in items:
            if v & 0x80:
                last = (v & 0x70) >> 4
                if last in (1, 3, 5): v = (v & 0xF0) | 0x0F
            elif last in (1, 3, 5):
                v = 0x0F
            fixed.append((d, v))
        items = fixed
    lines = []
    for k in range(0, len(items), 8):
        chunk = items[k:k+8]
        lines.append("                dw      " + ",".join(str(d) for d, _ in chunk))
        lines.append("                db      " + ",".join(str(v) for _, v in chunk))
    body = "\n".join(lines)
    open(out, 'w').write(TEMPLATE.replace('@DATA@', body).replace('@COUNT@', str(len(items))))
    print(f"{out}: {len(items)} writes, {'drums only' if drums else 'full'}, from {vgm}")

TEMPLATE = r'''
;  VGM replayer for the Tandy port, self-calibrating.
;
;  Timing is the whole point here. Counting a fixed number of busy-loop passes
;  per VGM tick only works on the machine the count was measured on; anywhere
;  else the music runs fast or slow. This measures how many loop passes fit in
;  one BIOS tick at startup and divides down, so it plays at the right speed on
;  a 386, in DOSBox, at any cycle count, with or without a TSR stealing time.
;
;  It reads 0040:006Ch, which is memory rather than a port, so a resident TEMU
;  does not trap it - and TEMU keeps the guest's tick at 18.2 Hz even after
;  reprogramming the timer for itself.
                .386
CODE            segment use16
                assume  cs:CODE, ds:CODE
                org     100h
Start:          jmp     Begin

TICKHZ          equ     2422            ; VGM ticks (44100 Hz) per BIOS tick
BLOCK           equ     1024            ; calibration granularity
Inner           dw      100             ; passes per VGM tick - measured below
Msg             db      'Playing. Inner=$'
CRLF            db      13,10,'$'

Begin:          cld
                xor     ax,ax
                mov     es,ax

;  ---- measure this machine ----
                mov     bx,es:[46Ch]
@@Edge:         cmp     bx,es:[46Ch]            ; start on a tick boundary
                je      @@Edge
                mov     bx,es:[46Ch]
                xor     edi,edi
@@Cal:          mov     cx,BLOCK
@@CalI:         loop    @@CalI
                inc     edi
                mov     ax,es:[46Ch]
                cmp     ax,bx
                je      @@Cal

                mov     eax,edi                 ; passes per tick = edi * BLOCK
                shl     eax,10
                xor     edx,edx
                mov     ecx,TICKHZ
                div     ecx
                or      ax,ax
                jnz     @@Have
                inc     ax                      ; never zero, however slow
@@Have:         mov     Inner,ax

                mov     dx,offset Msg
                mov     ah,9
                int     21h
                movzx   eax,Inner
                call    PrintDec
                mov     dx,offset CRLF
                mov     ah,9
                int     21h

;  ---- play ----
                mov     si,offset Data
                mov     bp,@COUNT@
@@Next:         or      bp,bp
                jz      @@Done
                dec     bp
                lodsw                           ; delay, in VGM ticks
                or      ax,ax
                jz      @@NoWait
                mov     di,ax
@@Wait:         mov     cx,Inner
@@WaitI:        loop    @@WaitI
                dec     di
                jnz     @@Wait
@@NoWait:       lodsb
                mov     dx,0C0h
                out     dx,al
                mov     ah,0Bh                  ; a keypress stops it
                int     21h
                or      al,al
                jz      @@Next
                mov     ah,8
                int     21h
@@Done:         mov     al,09Fh                 ; silence all four channels
                mov     dx,0C0h
                out     dx,al
                mov     al,0BFh
                out     dx,al
                mov     al,0DFh
                out     dx,al
                mov     al,0FFh
                out     dx,al
                mov     ax,4C00h
                int     21h

PrintDec        proc    near
                mov     ecx,10
                xor     bx,bx
@@Split:        xor     edx,edx
                div     ecx
                add     dl,'0'
                push    dx
                inc     bx
                or      eax,eax
                jnz     @@Split
@@Emit:         pop     dx
                mov     ah,2
                int     21h
                dec     bx
                jnz     @@Emit
                ret
                endp

Data            label   byte
@DATA@
CODE            ends
                end     Start
'''

if __name__ == '__main__':
    a = sys.argv[1:]
    drums = '--drums' in a; a = [x for x in a if x != '--drums']
    sec = 13.0
    if '--seconds' in a:
        i = a.index('--seconds'); sec = float(a[i+1]); a = a[:i] + a[i+2:]
    emit(a[0], a[1], drums, sec)
