;┌═══════════════════════════════════════════════════════════════════════════┐
;│▒▓█  TANDY3 & PCjr sound generator (TI SN 76496N) & DISNEY SS emulator  █▓▒│
;│▒▓█             for Covox Speech Thing|PC Squeaker & 386 CPU            █▓▒│
;│▒▓█          Version 3.03 (C)opyright 1993 by FRIENDS software          █▓▒│
;└═══════════════════════════════════════════════════════════════════════════┘

                .SALL
                .MODEL  TINY
                .386P
                .CODE
                SMART
                ORG     100h

DSSbufferSize   equ     128
DSSbufferMask   equ     DSSbufferSize-1
PortHandler     equ     <t386port.asm>
StartFreq       equ     050h

Start:          jmp     Init

ScaleTable      db      16*256 dup ('·')

                include ../386pdef.asm          ; Definitions first
                include ../386pdata.asm         ; Then data segment
                include ../386plib.asm          ; PM library
                include ../386pint.asm          ; ISR's
                include ../386pdt.asm           ; Descriptor tables

IRQ0handler     proc    near
                push    ax
                push    bx
                push    dx
                push    si
                mov     ax,@gdData
                mov     ds,ax

;*** First channel - DSS or noise if exist (computed later) ***
                mov     bx,1234h
BuffStart       equ     word ptr $-2

                mov     ah,DSSbuffer[bx]

                cmp     bx,1234h
BuffEnd         equ     word ptr $-2
                je      @@DSSsilence

                add     DSSfreqbuff,1234h
DSSfrequence    equ     word ptr $-2
                adc     bx,0
                and     bx,DSSbufferMask
                mov     BuffStart,bx

@@DSSsilence:   add     word ptr NoiseAcc,1234h
NoiseInc        equ     word ptr $-2
                jnc     @@NoShift
                mov     dx,NoiseLFSR
                mov     al,dl
                and     al,002h
                jz      @@T1done
                mov     al,1
@@T1done:       cmp     NoiseWhite,0
                je      @@Feed
                test    dl,020h
                jnz     @@Feed
                xor     al,1
@@Feed:         shr     dx,1
                or      al,al
                jz      @@NoBit
                or      dx,08000h
@@NoBit:        mov     NoiseLFSR,dx

@@NoShift:      mov     si,0
Position4       equ     word ptr $-2

                mov     bx,Low offset ScaleTable
Volume4         equ     byte ptr $-1
                cmp     bh,1
                jbe     @@NoNoise
                mov     al,058h               ; amplitude 88: the LFSR's
                test    byte ptr NoiseLFSR,1    ; spectrum was already right;
                jnz     @@NHigh                 ; only its level was wrong
                mov     al,0A8h
@@NHigh:        xlat
                mov     ah,al


@@NoNoise:      mov     si,0
Position1       equ     word ptr $-2
                shr     si,8
                mov     al,MelodicSample[si]
                mov     bh,1
Volume1         equ     byte ptr $-1
                xlat
                add     ah,al

                mov     si,0
Position2       equ     word ptr $-2
                shr     si,8
                mov     al,MelodicSample[si]
                mov     bh,1
Volume2         equ     byte ptr $-1
                xlat
                add     ah,al

                mov     si,0
Position3       equ     word ptr $-2
                shr     si,8
                mov     al,MelodicSample[si]
                mov     bh,1
Volume3         equ     byte ptr $-1
                xlat
                add     al,ah

                xor     al,80h
PatchHere:      shr     al,1
                out     42h,al

                add     word ptr Position1,0200h
Freq1           equ     word ptr $-2
                add     word ptr Position2,0200h
Freq2           equ     word ptr $-2
                add     word ptr Position3,0200h
Freq3           equ     word ptr $-2
                add     word ptr Position4,0200h
Freq4           equ     word ptr $-2

                add     Counter,1234h
Int8Coeff       equ     word ptr $-2
                jc      @@DoOld
                mov     al,60h
                out     20h,al
                pop     si
                pop     dx
                pop     bx
                pop     ax
                iretd

@@DoOld:        pop     si
                pop     dx
                pop     bx
                cmp     Speaker,0
                je      @@NoRestore
                mov     ax,BuffStart
                cmp     ax,BuffEnd
                je      @@NoRestore
                mov     al,90h
                out     43h,al
                in      al,61h
                or      al,3
                out     61h,al
@@NoRestore:    mov     al,60h
                out     20h,al
                mov     ax,8                    ; Do old 8th interrupt
                mov     ss:FlagsMask,1111111011111111b
                jmp     IRQset
                endp

SetTimerFreq    proc    near
                mov     ss:TimerFreq,ax
                push    ax
                push    ax
                mov     al,36h
                out     43h,al
                pop     ax
                out     40h,al
                mov     al,ah
                out     40h,al
                cmp     cs:Speaker,0
                je      @@NoInit
                in      al,61h
                or      al,3
                out     61h,al
                mov     al,90h
                out     43h,al
@@NoInit:       push    dx
                mov     dx,ss:TimerFreq
                xor     ax,ax
                cmp     dx,ss:DSSbaseFreq
                jb      @@OK
                mov     ax,0FFFFh
                jmp     @@SetDSS
@@OK:           div     ss:DSSbaseFreq
@@SetDSS:       mov     ss:DSSfrequence,ax
                pop     dx
                pop     ax
                ret
                endp

SetVirtualIRQ   proc    near
                or      ax,ax
                jne     @@NoZero
                dec     ax
@@NoZero:       mov     ss:IRQ0freq,ax
                push    dx
                push    bx
                push    ax
                mov     bx,ax
                mov     dx,cs:TimerFreq
                xor     ax,ax
                cmp     dx,bx
                jae     @@Overflow
                div     bx
@@PutRes:       mov     ss:Int8Coeff,ax
                pop     ax
                pop     bx
                pop     dx
                ret
@@Overflow:     dec     ax
                jmp     @@PutRes
                ret
                endp

OutC0_AL        proc    near
                push    cx
                mov     bx,@gdData
                mov     ds,bx

                inc     SNWrites
                test    al,80h
                jz      @@CountData
                inc     SNLatch
                jmp     @@Counted
@@CountData:    inc     SNData
@@Counted:
                test    al,80h
                jz      @@SecondByte
                mov     bl,al
                mov     cl,3
                shr     bl,cl
                and     bx,0Eh
                mov     LastReg,bl              ; register*2, ANY type - see below
                jmp     [bx+offset JumpTable]

; A data byte (bit 7 clear) updates whichever register was latched last - of
; ANY type. MAME:
;     if (data & 0x80) { r = (data & 0x70) >> 4; m_last_register = r; }
;     else             { r = m_last_register; }
; This used to read LastChannel, which is only written inside Sound and so only
; ever names a TONE channel, and it always applied the byte as frequency high
; bits. A data byte following a volume or noise latch therefore corrupted a tone
; channel's period. Measured on real hardware during Maniac Mansion's intro: 670
; data bytes against only 465 tone latches, smallest period 1 where the music
; never goes below 110, and 319 channels silenced where the reference score
; predicts 3. Those were the missing notes.
@@SecondByte:   mov     bl,LastReg
                mov     bh,0
                jmp     [bx+offset DataTable]

Register0:      inc     SNTone
                      and     ax,0Fh
                mov     bx,VoiceFreq[0]
                and     bx,3F0h
                or      ax,bx
                mov     bl,0
                mov     VoiceFreq[0],ax
                call    Sound
                jmp     @@Exit
Register1:      inc     SNVol
                      and     ax,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume1,al
                jmp     @@Exit
Register2:      inc     SNTone
                      and     ax,0Fh
                mov     bx,VoiceFreq[2]
                and     bx,3F0h
                or      ax,bx
                mov     bl,2
                mov     VoiceFreq[2],ax
                call    Sound
                jmp     @@Exit
Register3:      inc     SNVol
                      and     al,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume2,al
                jmp     @@Exit
Register4:      inc     SNTone
                      and     ax,0Fh
                mov     bx,VoiceFreq[4]
                and     bx,3F0h
                or      ax,bx
                mov     bl,4
                mov     VoiceFreq[4],ax
                call    Sound
                jmp     @@Exit
Register5:      inc     SNVol
                      and     al,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume3,al
                jmp     @@Exit
Register6:      inc     SNNoise
                mov     dl,al
                and     dl,07h
                mov     dh,NoiseReg
                xor     dh,dl
                test    dh,04h
                jz      @@SameMode
                mov     word ptr NoiseLFSR,08000h
@@SameMode:     mov     NoiseReg,dl
                mov     al,dl
                and     al,04h
                mov     NoiseWhite,al
                mov     al,dl
                and     al,03h
                cmp     al,3
                je      @@TrackTone2
                mov     cl,al
                add     cl,5
                mov     ax,1
                shl     ax,cl
                jmp     @@GotPeriod
@@TrackTone2:   mov     ax,VoiceFreq[4]
                shl     ax,1
@@GotPeriod:    mov     NoisePeriod,ax
                or      ax,ax
                jz      @@NoiseSilent
                mov     cx,ax
                mov     ax,3000h
                mul     TimerFreq
                cmp     dx,cx
                jb      @@SafeDiv
                mov     ax,0FFFFh
                jmp     @@StoreInc
@@SafeDiv:      div     cx
@@StoreInc:     mov     NoiseInc,ax
                jmp     @@Exit
@@NoiseSilent:  mov     word ptr NoiseInc,0
                mov     word ptr NoisePeriod,0
                jmp     @@Exit
Register7:      inc     SNVol
                      and     al,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume4,al
@@Exit:
IFDEF FMOUT
                call    FMUpdate        ; push the new state to the OPL3
ENDIF
                pop     cx
                ret

; Volume and noise data bytes reuse the latch handlers unchanged: for those
; registers the chip takes the value from the low nibble either way. Only the
; tone registers differ, because a latch carries the low 4 bits of the period
; and a data byte carries the high 6.
DataTable:      dw      offset DToneA,   offset Register1
                dw      offset DToneB,   offset Register3
                dw      offset DToneC,   offset Register5
                dw      offset Register6,offset Register7

DToneA:         mov     bl,0
                jmp     short DTone
DToneB:         mov     bl,2
                jmp     short DTone
DToneC:         mov     bl,4
DTone:          mov     bh,0
                mov     ah,0
                mov     cl,4
                shl     ax,cl                   ; data<<4 = the high 6 bits
                mov     dl,[bx+offset VoiceFreq]
                and     dl,15                   ; keep the latched low nibble
                or      al,dl
                and     ax,3FFh
                mov     word ptr [bx+offset VoiceFreq],ax
                call    Sound
                jmp     @@Exit

JumpTable:      dw      offset Register0,offset Register1
                dw      offset Register2,offset Register3
                dw      offset Register4,offset Register5
                dw      offset Register6,offset Register7
NoiseFreq       dw      0008h,000Ch,0010h,0018h
NoiseLFSR       dw      08000h
NoiseAcc        dw      0
NoiseWhite      db      0
NoiseReg        db      0
NoisePeriod     dw      0
OutC0_AL        endp

Sound           proc    near
;Function ->    Compute frequence for given channel # (0-2)
;In       ->    ax = 10-bit frequence
;               bl = channel (0-2)
;Out      ->    ax = 16-bit-style frequence
                mov     bh,0
                mov     LastChannel,bx
                mov     bx,[bx+offset FreqOffs]

;  A period register written as 0 means 1024 - the LOWEST note the chip can
;  make - not silence. MAME: "if ((m_register[r] != 0) || m_sega_style_psg)
;  m_period[c] = m_register[r]; else m_period[c] = 0x400;". Falling through to
;  the MinFreq test below silenced it instead, which simply lost those notes.
                or      ax,ax
                jnz     @@NotZero
                inc     SNZeroPeriod
                mov     ax,400h
@@NotZero:      cmp     ax,SNMinPeriod
                jae     @@NotMin
                mov     SNMinPeriod,ax
@@NotMin:       cmp     ax,SNMaxPeriod
                jbe     @@NotMax
                mov     SNMaxPeriod,ax
@@NotMax:
                cmp     ax,13
MinFreq         equ     word ptr $-2
                ja      @@Compute
                jmp     @@Zero
@@Compute:      mov     cx,ax
                mov     ax,1800h
                mul     TimerFreq
                div     cx
                mov     [bx],ax
                retn
@@Zero:         inc     SNSilenced
                xor     ax,ax
                mov     [bx],ax
                retn
Sound           endp

Int15entry      proc
                cmp     ah,0C0h
                jne     @@NotC0
                push    cs
                pop     es
                mov     bx,offset ROMtable
                clc
                retf    2
@@NotC0:        cmp     ah,087h
                jne     @@DoOld
                push    ecx
                push    esi
                push    edi
                mov     edi,es:[si+26]
                mov     esi,es:[si+18]
                shl     esi,8
                shr     esi,8
                shl     edi,8
                shr     edi,8
                movzx   ecx,cx
                int     3

                pop     edi
                pop     esi
                pop     ecx
                clc
                retf    2
@@DoOld:        db      0EAh
Old15           dd      0
Int15entry      endp

ROMtable        dw      8
                db      0FCh
                db      00Bh
                db      000h
                db      070h
                dd      0

FlipFlop        db      0
Speaker         db      0
SBmode          db      0
Counter         dw      0
DSSfreqbuff     dw      0
IRQ0freq        dw      0FFFFh
DSSbaseFreq     dw      070h
DSSbuffer       db      DSSbufferSize dup (?)
FreqOffs        dw      Freq1,Freq2,Freq3,Freq4
TimerFreq       dw      StartFreq
LastChannel     dw      0
VoiceFreq       dw      0,0,0,0

                include Samples.asm

;=============================================================================
;  Sound Blaster direct-DAC output   (added: /B switch)
;=============================================================================
;  Sends the mixed sample to the SB DSP in direct DAC mode instead of to the
;  PC speaker or a Covox. The SN76496 emulation itself is untouched - this is
;  the same faithful synthesis, just delivered through a real DAC.
;
;  Called from PatchHere, so it MUST be resident: it lives above LastByte.
;
;  The ISR preserves only ax, bx, dx and si, so cx is pushed here. Both status
;  polls are BOUNDED - an unbounded poll inside an interrupt handler is how you
;  hang a machine with no way back but the power switch.
;=============================================================================

SBOut           proc    near
                push    cx
                mov     ah,al                   ; keep the sample
                mov     dx,022Ch
SBcmdPort       equ     word ptr $-2            ; SB base + 0Ch
                mov     cx,64
@@Wait1:        in      al,dx                   ; bit 7 set = DSP busy
                test    al,80h
                jz      @@Cmd
                dec     cx
                jnz     @@Wait1
                pop     cx                      ; gave up - drop this sample
                ret
@@Cmd:          mov     al,10h                  ; DSP command: direct DAC write
                out     dx,al
                mov     cx,64
@@Wait2:        in      al,dx
                test    al,80h
                jz      @@Data
                dec     cx
                jnz     @@Wait2
;  Falls THROUGH on timeout, deliberately. The command byte is already out, so
;  the DSP is waiting for its data byte - returning here left it waiting and the
;  next sample's 10h command got swallowed as this sample's data, after which
;  the command stream ran permanently one byte out of step and 10h played as a
;  sample value. Audible as bursts of garbage on loud fast content, and
;  impossible on /S, which never reaches this routine.
@@Data:         mov     al,ah
                out     dx,al
                pop     cx
                ret
                endp

IFDEF FMOUT
;=============================================================================
;  OPL3 output   (TEMUFM build - assemble with TASM /dFMOUT)
;=============================================================================
;  Instead of synthesising samples, translate the SN76496's state into OPL3
;  register writes. The FM chip then produces the tone itself, so this build
;  needs no sample clock at all - the ISR's output is patched to NOPs and the
;  only work happens when a game writes a Tandy register.
;
;  Tones map cleanly. OPL3 waveform 6 is a genuine square wave, which is what
;  an SN76496 tone channel produces, and the pitch conversion is accurate to
;  0.14% across the range the OPL3 can reach (a semitone is 5.9%).
;
;  NOISE DOES NOT MAP. The OPL3 has no noise generator; channel 3 here is a
;  high-multiplier modulator producing inharmonic hash, which tracks pitch and
;  volume in the right direction but has spectral peaks where LFSR noise is
;  flat. It will read as metallic rather than hissy. THIS IS THE TUNING TARGET.
;=============================================================================

OPLidx          equ     388h            ; primary bank: index / data
OPLdat          equ     389h
OPLidx2         equ     38Ah            ; secondary bank, for register 105h
OPLdat2         equ     38Bh

; Operator offset for each of the first four channels
OPLop           db      0,1,2,8

; Volume 0..16 (16 = loudest) -> OPL Total Level (0 = loudest, 63 = silent).
; SN steps are 2 dB, OPL steps 0.75 dB.
OPLvol          db      63,40,37,35,32,29,27,24,21,19,16,13,11,8,5,3,0

; Channel 3 is an approximation of the SN76496 noise generator, and it is OFF
; unless /N is given. With modulator TL 0 and feedback 7 it did not sound like
; noise at all - high OPL feedback goes chaotic and produces strong LOW
; frequency content, a loud slow rumble that buried the three tone channels and
; retriggered on every write to the noise register. Tones are faithful; this is
; not, so it no longer spoils them by default.
NoiseOn         db      0



;--- write al -> OPL index, ah -> OPL data (primary bank), with settling delay
FMWrite         proc    near
                push    dx
                push    cx
                mov     dx,OPLidx
                out     dx,al
                mov     cx,6                    ; index settling
@@d1:           in      al,dx
                loop    @@d1
                inc     dx
                mov     al,ah
                out     dx,al
                dec     dx
                mov     cx,24                   ; data settling
@@d2:          in      al,dx
                loop    @@d2
                pop     cx
                pop     dx
                ret
                endp

;--- bl = channel 0..3, cx = 10-bit divider -> program A0/B0 for that channel
FMSetPitch      proc    near
                push    eax
                push    edx
                push    ecx
                push    bx

                movzx   ecx,cx
                or      ecx,ecx
                jz      @@Off
                cmp     cx,13                   ; TEMU's own silence threshold
                jb      @@Off

                mov     eax,2359296             ; = 111861 * 2^20 / 49716
                xor     edx,edx
                div     ecx                     ; eax = fnum at block 0
                xor     ch,ch                   ; ch will hold the block
@@Shrink:       cmp     eax,1023
                jbe     @@Have
                cmp     ch,7
                jae     @@Clamp
                shr     eax,1                   ; halve fnum, raise block:
                inc     ch                      ; the frequency is unchanged
                jmp     @@Shrink
@@Clamp:        mov     eax,1023                ; above the OPL3 ceiling
@@Have:         mov     dl,al                   ; fnum low 8
                mov     dh,ah
                and     dh,3                    ; fnum high 2
                shl     ch,2
                or      dh,ch                   ; | block<<2
                or      dh,20h                  ; | key-on

                mov     al,0A0h
                add     al,bl
                mov     ah,dl
                call    FMWrite
                mov     al,0B0h
                add     al,bl
                mov     ah,dh
                call    FMWrite
                jmp     @@Done

@@Off:          mov     al,0B0h                 ; key-off, leave the pitch be
                add     al,bl
                xor     ah,ah
                call    FMWrite
@@Done:         pop     bx
                pop     ecx
                pop     edx
                pop     eax
                ret
                endp

;--- bl = channel 0..3, al = volume 0..16 -> carrier Total Level
FMSetVol        proc    near
                push    bx
                push    ax
                movzx   bx,al
                cmp     bl,16
                jbe     @@InRange
                mov     bl,16
@@InRange:      mov     ah,OPLvol[bx]           ; TL, no key scaling
                pop     bx                      ; (bl back to the channel)
                push    bx
                movzx   bx,bl
                mov     al,OPLop[bx]
                add     al,3                    ; the carrier operator
                add     al,40h                  ; reg 40h+op = KSL/TL
                call    FMWrite
                pop     bx
                pop     bx
                ret
                endp

;--- refresh every channel from the emulated chip state
FMUpdate        proc    near
                push    ax
                push    bx
                push    cx

                xor     bl,bl                   ; channel 0
                mov     cx,VoiceFreq[0]
                call    FMSetPitch
                mov     al,Volume1
                xor     bl,bl
                call    FMSetVol

                mov     bl,1
                mov     cx,VoiceFreq[2]
                call    FMSetPitch
                mov     al,Volume2
                mov     bl,1
                call    FMSetVol

                mov     bl,2
                mov     cx,VoiceFreq[4]
                call    FMSetPitch
                mov     al,Volume3
                mov     bl,2
                call    FMSetVol

                ; channel 3 - the noise approximation, only if /N was given
                cmp     NoiseOn,0
                je      @@NoNoiseCh
                mov     bl,3
                mov     cx,Freq4
                call    FMSetPitch
                mov     al,Volume4
                mov     bl,3
                call    FMSetVol
@@NoNoiseCh:

                pop     cx
                pop     bx
                pop     ax
                ret
                endp
ENDIF

;=============================================================================
;  Instrumentation. Read out with "TEMUSB /I" while the resident copy is still
;  loaded - it asks the supervisor for its segment and reads these directly.
;  The point is to tell "TEMU is dropping notes" apart from "the game never
;  asked for them", which no amount of listening can settle.
;=============================================================================
LastReg         db      0               ; last latched register * 2
SNWrites        dw      0               ; bytes written to port C0h
SNLatch         dw      0               ; latch bytes (bit 7 set)
SNData          dw      0               ; data bytes (bit 7 clear)
SNTone          dw      0               ; tone period writes
SNVol           dw      0               ; volume writes
SNNoise         dw      0               ; noise-control writes
SNSilenced      dw      0               ; times Sound() forced a channel silent
SNZeroPeriod    dw      0               ; periods written as 0 (now -> 1024)
SNMinPeriod     dw      0FFFFh          ; smallest period seen
SNMaxPeriod     dw      0               ; largest period seen

LastByte        label   near

; Channel amplitude per SN76496 attenuation step. Index is 15-attenuation,
; because Register1 stores 16-attenuation and that byte becomes the high byte
; of the ScaleTable index (page = Volume-1).
;
; The SN76496 attenuator is a flat 2 dB per step. The original table was not:
; its top steps were about 1.5 dB and its bottom ones 2.5, 3.5 and 6 dB, which
; left the middle of the range up to 4 dB TOO LOUD and compressed the music's
; dynamics. This is 32*10^(-2*att/20), rounded.
VolumeTable     db      00,01,02,02,03,03,04,05,06,08,10,13,16,20,25,32

CovoxPatch:     mov     dx,5FE0h
DACport         equ     word ptr $-2
                out     dx,al

; The 4 bytes copied over PatchHere for /B. Hand-encoded deliberately: a near
; call's displacement is relative to its OWN address, so an assembled
; "call SBOut" sitting here would point somewhere else entirely once copied to
; PatchHere. This computes the displacement for where it will actually run.
IFDEF FMOUT
; In the FM build the ISR produces no samples at all - its output becomes NOPs.
; (The ISR still runs and still advances its phase counters; silencing it
; entirely is the obvious next optimisation, but this is the safe wiring-up.)
FMPatch:        db      090h,090h,090h,090h

FMInit          proc    near
                mov     dx,OPLidx2              ; register 105h: OPL3 NEW bit,
                mov     al,05h                  ; without which waveforms 4-7
                out     dx,al                   ; (and 6 = square) do not exist
                mov     cx,6
@@w1:           in      al,dx
                loop    @@w1
                mov     dx,OPLdat2
                mov     al,01h
                out     dx,al

                mov     ax,2001h                ; reg 01h = WSE, waveform select
                call    FMWrite

                xor     bl,bl                   ; four channels
@@Chan:         movzx   bx,bl
                mov     al,OPLop[bx]
                push    ax
                mov     ah,001h                 ; modulator: MULT 1, no tremolo
                add     al,20h
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,03Fh                 ; modulator SILENT (TL 63) so the
                add     al,40h                  ; carrier plays unmodulated
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,0F0h                 ; modulator AR fast, DR none
                add     al,60h
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,00Fh                 ; SL 0, RR fast
                add     al,80h
                call    FMWrite
                pop     ax

                add     al,3                    ; ---- the carrier ----
                push    ax
                mov     ah,021h                 ; EG-type sustaining, MULT 1
                add     al,20h
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,0F0h                 ; AR fastest, DR none: a gated
                add     al,60h                  ; tone, like a PSG
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,00Fh                 ; SL 0 (hold full), RR fastest
                add     al,80h
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,006h                 ; WAVEFORM 6 = square
                add     al,0E0h
                call    FMWrite
                pop     ax

                mov     al,0C0h                 ; feedback 0, connection FM, and
                add     al,bl                   ; BOTH stereo bits - in OPL3 mode
                mov     ah,030h                 ; a channel with neither is mute
                call    FMWrite

                inc     bl
                cmp     bl,4
                jb      @@Chan

                ; channel 3 is the noise approximation: a high modulator
                ; multiple against the carrier gives inharmonic hash. TUNE HERE.
                mov     bx,3
                mov     al,OPLop[bx]
                push    ax
                mov     ah,00Fh                 ; modulator MULT 15
                add     al,20h
                call    FMWrite
                pop     ax
                push    ax
                mov     ah,012h                 ; modulator at a MODERATE level.
                add     al,40h                  ; TL 0 here was far too much
                call    FMWrite
                pop     ax
                mov     al,0C3h                 ; feedback 3 + stereo. Feedback 7
                mov     ah,036h                 ; was chaotic, not hissy
                call    FMWrite
                ret
                endp
ENDIF

SBPatch:        db      0E8h                    ; call near
                dw      offset SBOut - (offset PatchHere + 3)
                db      090h                    ; nop, filling the 4 bytes

; Reset the DSP and enable its output. A16INIT deliberately leaves the SB
; speaker OFF (right when nothing is playing digital audio), and direct DAC
; output stays inaudible until D1h turns it back on.
SBInit          proc    near
                mov     dx,0226h                ; base + 6 = reset
                mov     al,1
                out     dx,al
                mov     cx,400
@@Delay:        in      al,80h                  ; ~1us apiece
                loop    @@Delay
                xor     al,al
                out     dx,al

                mov     dx,022Ah                ; base + Ah = read data
                mov     cx,0FFFFh
@@AwaitAA:      in      al,dx
                cmp     al,0AAh
                je      @@Ready
                dec     cx
                jnz     @@AwaitAA
                mov     dx,offset NoSB
                jmp     PrintAndExit

@@Ready:        mov     dx,SBcmdPort
                mov     cx,0FFFFh
@@AwaitIdle:    in      al,dx
                test    al,80h
                jz      @@Speak
                dec     cx
                jnz     @@AwaitIdle
                mov     dx,offset NoSB
                jmp     PrintAndExit
@@Speak:        mov     al,0D1h                 ; speaker (DAC output) ON
                out     dx,al
                ret
                endp

; Look for /U before anything else touches the CPU. CheckCPU refuses to run
; when the processor is already in protected mode - it assumes EMM386 or QEMM -
; but a RESIDENT TEMU puts the CPU in exactly that state, so leaving the check
; ahead of this made an unload impossible for as long as there was something to
; unload. Nothing here depends on the CPU type, so it is safe this early.
CheckUnload     proc    near
                cld
                mov     si,81h
@@Next:         lodsb
                cmp     al,13
                je      @@None
                cmp     al,'/'
                jne     @@Next
                lodsb
                cmp     al,13
                je      @@None
                and     al,0DFh
                cmp     al,'U'
                je      DoUnloadRequest         ; never returns
                cmp     al,'I'
                je      DoStatsRequest          ; never returns
                jmp     @@Next
@@None:         ret
                endp

; Print the resident copy's counters. Like /U this must run before CheckCPU,
; which refuses to proceed when the CPU is already in protected mode - exactly
; the state a resident TEMU creates.
DoStatsRequest  proc    near
                mov     ax,HyperQueryAX
                mov     bx,HyperMagicBX
                int     2Fh
                cmp     ax,HyperHereAX
                jne     @@NotRes
                push    cs
                pop     ds
                mov     es,bx                   ; the resident copy
                mov     dx,offset StatsHdr
                mov     ah,9
                int     21h
                mov     si,offset LblWrites
                mov     ax,es:SNWrites
                call    PutStat
                mov     si,offset LblLatch
                mov     ax,es:SNLatch
                call    PutStat
                mov     si,offset LblData
                mov     ax,es:SNData
                call    PutStat
                mov     si,offset LblTone
                mov     ax,es:SNTone
                call    PutStat
                mov     si,offset LblVol
                mov     ax,es:SNVol
                call    PutStat
                mov     si,offset LblNoise
                mov     ax,es:SNNoise
                call    PutStat
                mov     si,offset LblSilenced
                mov     ax,es:SNSilenced
                call    PutStat
                mov     si,offset LblZero
                mov     ax,es:SNZeroPeriod
                call    PutStat
                mov     si,offset LblMin
                mov     ax,es:SNMinPeriod
                call    PutStat
                mov     si,offset LblMax
                mov     ax,es:SNMaxPeriod
                call    PutStat
                mov     ax,4C00h
                int     21h
@@NotRes:       mov     dx,offset NotLoaded
                jmp     PrintAndExit
                endp

; ds:si -> a $-terminated caption, ax = value. Prints "caption HHHH".
PutStat         proc    near
                push    ax
                mov     dx,si
                mov     ah,9
                int     21h
                pop     ax
                mov     di,offset HexBuf
                mov     cx,4
@@Digit:        rol     ax,4
                push    ax
                and     al,0Fh
                add     al,'0'
                cmp     al,'9'
                jbe     @@Store
                add     al,7
@@Store:        mov     [di],al
                inc     di
                pop     ax
                loop    @@Digit
                mov     dx,offset HexBuf
                mov     ah,9
                int     21h
                ret
                endp

StatsHdr        db      0Dh,0Ah,'TEMU counters (hex), since it was loaded:',0Dh,0Ah,'$'
LblWrites       db      '  writes to port C0h .. $'
LblLatch        db      '  latch bytes ........ $'
LblData         db      '  data bytes ......... $'
LblTone         db      '  tone period writes . $'
LblVol          db      '  volume writes ...... $'
LblNoise        db      '  noise ctrl writes .. $'
LblSilenced     db      '  CHANNELS SILENCED .. $'
LblZero         db      '  period 0 written ... $'
LblMin          db      '  smallest period .... $'
LblMax          db      '  largest period ..... $'
HexBuf          db      '0000',0Dh,0Ah,'$'

; Ask a resident supervisor to unload. With none there the INT 2Fh simply
; travels the ordinary multiplex chain and AX comes back unchanged.
DoUnloadRequest proc    near
                mov     ax,HyperQueryAX
                mov     bx,HyperMagicBX
                int     2Fh
                cmp     ax,HyperHereAX
                jne     @@NotResident
                mov     ax,HyperUnloadAX
                mov     bx,HyperMagicBX
                int     2Fh
;  We come back here IN REAL MODE, resumed by the supervisor, with AX holding
;  the segment of its now-orphaned block. Releasing it is our job because we are
;  not the memory being released.
                push    cs                      ;the supervisor did not preserve
                pop     ds                      ; our segment registers
                mov     es,ax
                mov     ah,49h
                int     21h
                jc      @@FreeFailed
                mov     dx,offset Unloaded
                jmp     PrintAndExit
@@FreeFailed:   mov     dx,offset FreeFailed
                jmp     PrintAndExit
@@NotResident:  mov     dx,offset NotLoaded
                jmp     PrintAndExit
                endp

CheckCmdLine    proc    near
                cld
                mov     si,81h
@@NextChar:     lodsb
                cmp     al,' '
                je      @@NextChar
                cmp     al,13
                je      @@EndCmdLine
                cmp     al,'/'
                jne     @@BadOption
                lodsb
                and     al,0DFh
                cmp     al,'H'
                je      @@PrintHelp
                cmp     al,1Fh
                je      @@PrintHelp
                cmp     al,'S'
                je      @@Speaker
                cmp     al,'L'
                je      @@Covox
                cmp     al,'T'
                je      @@IRQ0freq
                cmp     al,'B'
                je      @@Blaster
                cmp     al,'U'
                je      @@Unload
IFDEF FMOUT
                cmp     al,'N'
                je      @@Noise
ENDIF
@@BadOption:    mov     dx,offset BadOption
                jmp     PrintAndExit

@@PrintHelp:    mov     dx,offset HelpText
                jmp     PrintAndExit

@@Speaker:      inc     Speaker
                jmp     @@NextChar

@@Blaster:      mov     SBmode,1
                mov     Speaker,0               ; no speaker gating in SB mode
                jmp     @@NextChar

;  /U asks the ALREADY RESIDENT copy to unload. This instance is an ordinary
;  real-mode program at this point - CheckCmdLine runs before SwitchToPM - and
;  under a resident supervisor it is a VM86 guest, so the INT 2Fh below faults
;  to the supervisor rather than reaching the real IVT. If no supervisor is
;  loaded the interrupt just travels the normal INT 2Fh chain and AX comes back
;  unchanged, which is the "not loaded" case.
@@Unload:       jmp     DoUnloadRequest

IFDEF FMOUT
@@Noise:        mov     NoiseOn,1
                jmp     @@NextChar
ENDIF

@@Covox:        lodsb
                sub     al,'1'
                jc      @@BadOption
                cmp     al,4
                jae     @@BadOption
                push    es
                push    0
                pop     es
                movzx   bx,al
                shl     bx,1
                mov     ax,es:[bx+408h]
                mov     DACport,ax
                mov     Speaker,0
                pop     es
                jmp     @@NextChar

@@IRQ0freq:     xor     bx,bx
@@ReadNumber:   lodsb
                cmp     al,' '
                jbe     @@NumberEnd
                sub     al,'0'
                jc      @@BadOption
                cmp     al,9
                ja      @@BadOption
                cbw
                xchg    ax,bx
                mov     cl,10
                mul     cl
                add     bx,ax
                jmp     @@ReadNumber
@@NumberEnd:    cmp     bx,44
                ja      @@BadOption
                cmp     bx,12
                jb      @@BadOption
                mov     ax,1000
                mul     bx
                xchg    ax,bx
                mov     dx,00012h               ; 1,193,182 = the real PIT rate
                mov     ax,034DEh               ; (14.31818 MHz / 12). Was
                div     bx                      ; 1,331,000, so /T under-set the
                                                ; rate by 10.4% as well
                mov     TimerFreq,ax
                dec     si
                jmp     @@NextChar

@@EndCmdLine:   retn
                endp

SetupRoutines   proc    near
                mov     ax,3515h
                int     21h
                mov     word ptr Old15,bx
                mov     word ptr Old15+2,es
                mov     dx,offset Int15entry
                mov     ah,25h
                int     21h
                push    cs
                pop     es
                mov     al,48h
                out     61h,al
IFDEF FMOUT
                call    FMInit
                mov     si,offset FMPatch
                mov     di,offset PatchHere
                mov     cx,4
                rep     movsb
                jmp     @@NoChange
ENDIF
                cmp     SBmode,0
                je      @@NotSB
                call    SBInit
                mov     si,offset SBPatch
                mov     di,offset PatchHere
                mov     cx,4
                rep     movsb
                jmp     @@NoChange
@@NotSB:        cmp     Speaker,0
                jne     @@NoChange
                mov     si,offset CovoxPatch
                mov     di,offset PatchHere
                mov     cx,4
                rep     movsb
@@NoChange:     mov     idInt32.SegLimit,offset IRQ0handler
                mov     ax,IRQ0freq
                call    SetVirtualIRQ
                mov     ax,TimerFreq
                call    SetTimerFreq
                mov     IOportMap[040h/8],00001001b  ;Ports 040h & 043h
                mov     IOportMap[0C0h/8],00000011b  ;Ports 0C0h & 0C1h
                mov     IOportMap[1E0h/8],00000011b  ;Ports 1E0h & 1E1h
                mov     IOportMap[205h/8],00100000b  ;Port  205h
                mov     IOportMap[378h/8],00000011b  ;Ports 378h & 379h

                xor     ax,ax
                mov     BuffStart,ax
                mov     BuffEnd,ax
                inc     al
                mov     Volume4,al
                mov     al,18h
                mov     Freq1,ax
                mov     Freq2,ax
                mov     Freq3,ax
                mov     Freq4,ax

                mov     ax,1800h
                mul     TimerFreq
                inc     dx
                shl     dx,1
                mov     MinFreq,dx
;░▒▓█ Compute volume scaling table █▓▒░
                mov     bx,offset VolumeTable
                push    cs
                pop     es
                mov     di,offset ScaleTable
                cld
@@L00:          mov     cx,256
@@L01:          mov     ax,256
                sub     ax,cx
                sar     al,2
                mov     ah,[bx]
                imul    ah
                sar     ax,5
                stosb
                loop    @@L01
                inc     bx
                cmp     bx,offset VolumeTable+16
                jb      @@L00
                retn
                endp

Init:           call    CheckUnload             ; before CheckCPU: see below
                call    CheckCPU
                call    CheckCmdLine
                call    SetupRoutines
                call    SwitchToPM
                call    SwitchToVM86

                mov     ah,9                    ; Now running in VM86 mode
                mov     dx,offset Header
                int     21h
                mov     dx,offset LastByte
                int     27h                     ; Stay resident

                include ../386rdata.asm         ; Real-mode data
                include ../386preal.asm         ; Then real-mode subroutines
                include t386data.asm

                end     Start
