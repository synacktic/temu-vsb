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
                mov     edx,NoiseLFSR
                xor     al,al
                test    dl,002h                 ; tap 1
NoiseTap1       equ     byte ptr $-1
                jz      @@T1done
                inc     al
@@T1done:       cmp     NoiseWhite,0            ; periodic uses tap 1 alone, on
                je      @@Feed                  ; both chips
                test    dl,020h                 ; tap 2
NoiseTap2       equ     byte ptr $-1
                jz      @@T2done
                xor     al,1
@@T2done:       xor     al,1                    ; NCR feeds back XNOR, the TI
NoiseInvert     equ     byte ptr $-1            ; parts XOR - one inversion apart
@@Feed:         shr     edx,1
                test    al,1
                jz      @@NoBit
                or      edx,000008000h          ; feedback bit: 8000h on the NCR
NoiseFbMask     equ     dword ptr $-4           ; 10000h on the SN76496
@@NoBit:        mov     NoiseLFSR,edx

@@NoShift:      mov     si,0
Position4       equ     word ptr $-2

                mov     bx,Low offset ScaleTable
Volume4         equ     byte ptr $-1
                cmp     bh,1
                jbe     @@NoNoise
                cmp     NoiseImpl,0             ; /W selects the canned table
                jne     @@TableNoise
                mov     al,058h               ; amplitude 88: the LFSR's
                test    byte ptr NoiseLFSR,1    ; spectrum was already right;
                jnz     @@NHigh                 ; only its level was wrong
                mov     al,0A8h
@@NHigh:        xlat
                jmp     short @@NoiseDone
@@TableNoise:   shr     si,5                    ; si is Position4, advanced by
                mov     al,NoiseSample[si]      ; Freq4 below
                xlat
@@NoiseDone:    mov     ah,al
NoisePatch:     nop                             ; hybrid: jmp short MixDone -
                nop                             ; al already holds the noise
                nop
                nop

@@NoNoise:
TonePatch:      nop                             ; hybrid: xor al,al / jmp MixDone
                nop                             ; - the tones are on the OPL.
                nop                             ; A slot of its OWN: patching the
                nop                             ; instruction below would land on
                                                ; Position1, which the phase
                                                ; advance rewrites every tick.
;  The tone code below is still ASSEMBLED in the hybrid, and deliberately so:
;  Position1..3, Freq1..3 and Volume1..3 are all declared by it, with "equ ...
;  $-1" pointing INTO these instructions, and both the phase advance further
;  down and FMUpdate read them. It is jumped over, not removed.
                mov     si,0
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

MixDone:        xor     al,80h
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

IFDEF INSTR
                inc     SNWrites
ENDIF
                test    al,80h
                jz      @@CountData
IFDEF INSTR
                inc     SNLatch
ENDIF
                jmp     @@Counted
@@CountData:
IFDEF INSTR
                inc     SNData
ENDIF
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
                cmp     ChipIsSN,0              ; a TI part applies these
                jne     @@TakeData
                test    bl,2                    ; registers 1, 3, 5 and 7 -
                jnz     @@IgnoreData            ; LastReg is register*2, so the
                cmp     bl,12                   ; odd ones have bit 1 set
                je      @@IgnoreData            ; and register 6
@@TakeData:     jmp     [bx+offset DataTable]

;  An NCR8496 IGNORES a data byte - bit 7 clear - addressed to the volume
;  registers or to the noise control register. Only the tone periods take a
;  second byte, because only they need more than four bits. MAME has this rule
;  written down and switched OFF:
;
;     //if (m_ncr_style_psg && ((r & 1) || (r == 6)))
;     //  return; // NCR-style PSG ignores writes to regs 1, 3, 5, 6 and 7 with
;     //          // bit 7 clear; this behavior is not verified on hardware yet
;
;  Processing them instead is what made the noise buzz. Maniac Mansion latches
;  white noise, then sends data bytes that land on register 6; their low three
;  bits are almost always zero, which reads as mode 0 - periodic, divide by 512
;  - so every one of them silently flipped the noise from a hiss to a 466 Hz
;  pulse train. Peak-to-mean over the demo's noise passage, against DOSBox's
;  Tandy at 8 to 11:
;
;     processing them   20
;     ignoring them     11
;
;  and the level deficit closes with it, -0.8 dB to +0.1 overall.
;
;  This also explains three things that never added up. The crash at 12 s always
;  sounded right - it is set by a latch and no stray data byte follows it. The
;  canned sample table always sounded right - it ignores the mode bit entirely,
;  so there was nothing for the corruption to corrupt. And forcing white sounded
;  right - it was accidentally reconstructing the value the register should
;  still have held.
;
;  Narrowing this to register 6 alone measures the same, so it can be narrowed
;  if a game ever turns out to want the volume half. The wider rule is kept
;  because it is the one MAME actually states.
@@IgnoreData:   jmp     @@Exit

Register0:
IFDEF INSTR
                inc     SNTone
ENDIF
                      and     ax,0Fh
                mov     bx,VoiceFreq[0]
                and     bx,3F0h
                or      ax,bx
                mov     bl,0
                mov     VoiceFreq[0],ax
                call    Sound
                jmp     @@Exit
Register1:
IFDEF INSTR
                inc     SNVol
ENDIF
                      and     ax,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume1,al
                jmp     @@Exit
Register2:
IFDEF INSTR
                inc     SNTone
ENDIF
                      and     ax,0Fh
                mov     bx,VoiceFreq[2]
                and     bx,3F0h
                or      ax,bx
                mov     bl,2
                mov     VoiceFreq[2],ax
                call    Sound
                jmp     @@Exit
Register3:
IFDEF INSTR
                inc     SNVol
ENDIF
                      and     al,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume2,al
                jmp     @@Exit
Register4:
IFDEF INSTR
                inc     SNTone
ENDIF
                      and     ax,0Fh
                mov     bx,VoiceFreq[4]
                and     bx,3F0h
                or      ax,bx
                mov     bl,4
                mov     VoiceFreq[4],ax
                call    Sound
                call    NoiseTracks             ; see NoiseFromTone2
                jmp     @@Exit
Register5:
IFDEF INSTR
                inc     SNVol
ENDIF
                      and     al,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume3,al
                jmp     @@Exit
Register6:
IFDEF INSTR
                inc     SNNoise
ENDIF
                mov     dl,al
                and     dl,07h
                cmp     ChipIsSN,0              ; the TI parts reset the shift
                jne     @@DoReset               ; register on any write here;
                mov     dh,NoiseReg             ; the NCR only when bit 2 of the
                xor     dh,dl                   ; mode actually changes
                test    dh,04h
                jz      @@SameMode
@@DoReset:
                mov     eax,NoiseResetVal
                mov     NoiseLFSR,eax
@@SameMode:     mov     NoiseReg,dl
                mov     al,dl
                and     al,03h                  ; the canned table runs off the
                mov     bl,al                   ; original phase increment, so
                xor     bh,bh                   ; keep Freq4 current for /W even
                shl     bx,1                    ; when the LFSR is in use
                mov     ax,[bx+offset NoiseFreq]
                mov     Freq4,ax
                mov     al,dl
                and     al,04h
                mov     NoiseWhite,al
                mov     al,dl
                and     al,03h
                cmp     al,3
                je      @@TrackTone2
                mov     bl,al                   ; one of the three fixed rates.
                xor     bh,bh                   ; Both its period and its phase
                shl     bx,1                    ; increment are known before the
                mov     ax,NoisePerTab[bx]      ; game ever runs, so this path
                mov     NoisePeriod,ax          ; needs no 32-bit divide at all -
                mov     ax,NoiseIncTab[bx]      ; it was costing 0.85us on every
                mov     NoiseInc,ax             ; write to the noise register
                jmp     @@Exit
@@TrackTone2:   call    NoiseFromTone2
                jmp     @@Exit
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
Register7:
IFDEF INSTR
                inc     SNVol
ENDIF
                      and     al,0Fh
                xor     al,0Fh
                inc     al
                mov     Volume4,al
@@Exit:         cmp     UseOPL,0        ; OPL or hybrid selected?
                je      @@NoFM
                call    FMUpdate        ; push the new state to the OPL
@@NoFM:         pop     cx
                ret

; Volume and noise data bytes reuse the latch handlers unchanged: for those
; registers the chip takes the value from the low nibble either way. Only the
; tone registers differ, because a latch carries the low 4 bits of the period
; and a data byte carries the high 6.
;  Noise mode 3 makes the noise rate FOLLOW tone channel 2, and MAME recomputes
;  it not just when the mode is set but on every write to tone 2's frequency:
;
;     if (r == 4) { if ((m_register[6] & 0x03) == 0x03)
;                       m_period[3] = m_period[2] << 1; }
;
;  This was missing. The rate was worked out once, when the mode was selected,
;  and then left alone however much the game retuned that channel - so the noise
;  ran at whatever rate happened to be current at the mode write. Measured on
;  the Maniac Mansion demo's noise passage it put the spectral centroid 1.40x
;  too high and cost 6 to 7 dB below 1 kHz, energy moved from low to high, which
;  is what a shift rate running fast does.
NoiseTracks     proc    near                    ; only if mode 3 is selected
                push    ax
                mov     al,NoiseReg
                and     al,03h
                cmp     al,03h
                jne     @@No
                call    NoiseFromTone2
@@No:           pop     ax
                ret
                endp

NoiseFromTone2  proc    near                    ; period = tone 2's period * 2
                push    ax
                push    cx
                push    dx
                mov     ax,VoiceFreq[4]
                or      ax,ax                   ; MAME keeps m_period at 400h for
                jnz     @@NotNil                ; a register of 0, and the noise
                mov     ax,400h                 ; follows m_period, not the
@@NotNil:       shl     ax,1                    ; register
                mov     NoisePeriod,ax
                or      ax,ax
                jz      @@Silent
                mov     cx,ax
                mov     ax,3000h
                mul     TimerFreq
                cmp     dx,cx
                jb      @@Safe
                mov     ax,0FFFFh
                jmp     short @@Store
@@Safe:         div     cx
@@Store:        mov     NoiseInc,ax
                jmp     short @@Done
@@Silent:       mov     word ptr NoiseInc,0
@@Done:         pop     dx
                pop     cx
                pop     ax
                ret
                endp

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
                push    bx                      ; Sound overwrites BX with a
                call    Sound                   ; FreqOffs pointer, so the
                pop     bx                      ; channel has to survive it -
                cmp     bl,4                    ; testing BL afterwards was
                jne     @@NoTrack               ; testing a table address, and
                call    NoiseTracks             ; tone 2's DATA bytes then never
@@NoTrack:      jmp     @@Exit

JumpTable:      dw      offset Register0,offset Register1
                dw      offset Register2,offset Register3
                dw      offset Register4,offset Register5
                dw      offset Register6,offset Register7
NoiseFreq       dw      0008h,000Ch,0010h,0018h
NoisePerTab     dw      32,64,128               ; the three fixed noise periods
NoiseIncTab     dw      3 dup(0)                ; their increments, built at init
NoiseLFSR       dd      08000h
NoiseResetVal   dd      08000h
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
IFDEF INSTR
                inc     SNZeroPeriod
ENDIF
                mov     ax,400h
@@NotZero:
IFDEF INSTR
                cmp     ax,SNMinPeriod
                jae     @@NotMin
                mov     SNMinPeriod,ax
@@NotMin:       cmp     ax,SNMaxPeriod
                jbe     @@NotMax
                mov     SNMaxPeriod,ax
@@NotMax:
ENDIF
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
@@Zero:
IFDEF INSTR
                inc     SNSilenced
ENDIF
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

;  One binary, one engine chosen at run time. OUT_OPL and above use the FM chip,
;  which is what UseOPL gates - the trap handler must not push register writes at
;  an OPL that is not in use.
OUT_SPKR        equ     0
OUT_SB          equ     1
OUT_COVOX       equ     2
OUT_OPL         equ     3
OUT_HYBRID      equ     4
OutMode         db      OUT_SB                  ; /S /B /L# /O /Y
UseOPL          db      0                       ; set at install for OPL, hybrid
NoiseImpl       db      0                       ; 0 = LFSR, 1 = canned table (/W)
ChipIsSN        db      0                       ; 0 = NCR8496, 1 = SN76496 (/C)
Reconfig        db      0                       ; /Z - retune a resident copy
SBBase          dw      0220h                   ; /B, /Bxxx, or the BLASTER var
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


;=============================================================================
;  OPL output   (TEMUFM build - assemble with TASM /dFMOUT)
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
; Index 1 is SN attenuation 15. On this chip that is SILENCE, not a quiet note,
; and it used to map to TL 40 - about -30 dB, plainly audible. Three channels
; idling at -30 dB is a constant background mush under everything. Index 1 is
; now 63, fully off; 2..16 still step 2.64 TL units = 1.98 dB, matching the
; SN76496's flat 2 dB attenuator.
OPLvol          db      63,63,42,40,37,34,32,29,26,24,21,18,16,13,10,8,5

; The noise channel is OFF unless /N is given. The first attempt at it put a
; MULT-15 modulator against channel 3's carrier: high OPL feedback goes chaotic
; and produces strong LOW frequency content, a slow rumble that buried the three
; tone channels. That is gone. See FMNoiseWhite for what replaced it.
NoiseOn         db      0

; /A restricts output to what an OPL2 can do: no NEW bit, no second register
; bank, waveform 3 instead of 6, and no stereo bits in the Cx registers - on an
; OPL2 those bits are feedback, so writing 30h there would misconfigure the
; channel rather than being ignored.
OPL2Mode        db      0
TrackNoise      db      0                       ; /R - see FMNoiseWhite
;  /F. Freezing channel 7's phase means rm_hh_bit8 never toggles, and the snare
;  formula then yields only +max or 0 - it goes unipolar and drops 6 dB. Every
;  measurement here says that is a loss, and by ear on a real tune it is not:
;  it was picked out immediately as much the closest of the OPL options. Turning
;  the bipolar snare down by the same 6 dB does NOT reproduce it, so the level
;  is not the explanation and the waveform itself is doing something none of
;  the metrics used here capture. Left as a switch rather than a default until
;  that is understood, because shipping a thing that measures worse on every
;  axis needs a better reason than one listener on one tune.
FreezeNoise     db      0
WaveNum         db      6                       ; 6 = square (OPL3), 3 on OPL2
CxVal           db      030h                    ; feedback 0, FM, both speakers
RhythmState     db      0FFh                    ; last value written to BDh

; Added to every Total Level before it is written. The three OPL voices used
; here do not sit at the same output level, so one table cannot serve all of
; them: measured against the reference the melodic channels were +3.6 dB, the
; snare +7.9, and channel 3 playing the periodic buzz +12.0. The first 3.6 came
; out of OPLvol itself; these are what is left. The buzz needs the most because
; an OPL square is a 50% duty wave while the SN76496's periodic noise is a
; one-in-fifteen pulse train, which carries far less energy.
TLbias          db      0
SnareBias       db      3       ; a variable: /A shifts it
BuzzBias        equ     8



;--- write al -> OPL index, ah -> OPL data (primary bank), with settling delay
FMWrite         proc    near
                push    dx
                push    cx
                mov     dx,OPLidx
                out     dx,al
                mov     cx,6                    ; index settling
IdxDelay        equ     word ptr $-2
@@d1:           in      al,dx
                loop    @@d1
                inc     dx
                mov     al,ah
                out     dx,al
                dec     dx
                mov     cx,24                   ; data settling
DatDelay        equ     word ptr $-2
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
KeyOnBit        equ     byte ptr $-1            ; 0 for the rhythm channels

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
; bl = channel 0..3, al = volume 0..16 -> carrier Total Level.
; The saves used to be "push bx / push ax", and the pop below then recovered AX,
; not BX - so bl held the VOLUME where the code wanted the channel. OPLop has
; four entries; indexing it with a volume of up to 16 ran off the end into the
; volume table, and the Total Level was written to whatever register that
; happened to name. The carriers were therefore never given a TL at all and sat
; at 0 - every note at full blast, no dynamics anywhere, for every build of this
; backend so far.
FMSetVol        proc    near
                push    ax
                push    bx
                movzx   bx,al
                cmp     bl,16
                jbe     @@InRange
                mov     bl,16
@@InRange:      mov     ah,OPLvol[bx]           ; TL, no key scaling
                add     ah,TLbias
                cmp     ah,63
                jbe     @@TLok
                mov     ah,63
@@TLok:         pop     bx                      ; bl back to the channel
                push    bx
                movzx   bx,bl
                mov     al,OPLop[bx]
                add     al,3                    ; the carrier operator
                add     al,40h                  ; reg 40h+op = KSL/TL
                call    FMWrite
                pop     bx
                pop     ax
                ret
                endp

;--- write ah to the rhythm register BDh, but only when it actually changes.
;    Every write to BD retriggers whatever is enabled, so writing it on each
;    register poke would restart the hi-hat continuously - a machine-gun rattle
;    rather than a hiss.
FMSetBD         proc    near
                cmp     ah,RhythmState
                je      @@Same
                mov     RhythmState,ah
                mov     al,0BDh
                call    FMWrite
@@Same:         ret
                endp

;--- WHITE noise, via the OPL's RHYTHM mode - the only place the chip has a
;    real pseudo-random source. Which of the five rhythm voices to use was
;    measured, not assumed. Driving each one at a fixed pitch and comparing its
;    spectral centroid against the reference (white period 32 = 1780 Hz):
;
;      hi-hat       5466   far too bright
;      top cymbal   1259   a misreading - see below
;      snare        2307   close, and at full level
;
;    and, decisively, only the SNARE tracks pitch. Its output is noise mixed
;    with a square at channel 7's frequency, so sweeping that frequency moves
;    the centroid smoothly - 57 Hz gave 1568, 228 Hz gave 2007, 2731 Hz gave
;    4913, at a level flat to 1 dB throughout. The hi-hat does not: its centroid
;    against frequency went 6893, 3591, 6443, 6161, 2829, 5216, 9793, 3268, with
;    no usable relationship at all, because its noise clock is fixed.
;
;    So: snare drum, with channel 7 pitched at 25 times the SN76496's noise
;    period. That factor puts period 32 on 137 Hz, which measures 1780.
;
;    The top cymbal figure above was wrong twice over. Its 34 dB deficit was
;    an operator it needed left unconfigured, and once that was fixed it proved
;    loud AND bright, not dark - the 1259 had been a noise floor. And it does
;    not use the noise generator at ALL. From the chip's own algorithm:
;
;      hi-hat   pg_phase_out = rm_xor << 9
;               | ((rm_xor ^ (noise & 1)) ? 0D0h : 034h)
;      snare    pg_phase_out = (rm_hh_bit8 << 9)
;               | ((rm_hh_bit8 ^ (noise & 1)) << 8)
;      cymbal   pg_phase_out = (rm_xor << 9) | 080h        <- no noise term
;
;    Only the hi-hat and the snare touch it. The cymbal is pure phase bits, a
;    metallic tone rather than noise, which is why it measured bright.
;
;    That snare formula also explains the spike exactly. rm_hh_bit8 is bit 8 of
;    a TEN bit phase, so it toggles twice per cycle - the peak lands on 2x
;    channel 7's frequency, which is where it was measured. And it settles the
;    rolloff question for good: the noise term is a 23-bit LFSR advancing once
;    per sample at a rate fixed by the master clock, and every other term is a
;    product with it. White in, white out. No arrangement of registers filters
;    it, so this is a chip limit and not a tuning problem.
;
;    Freezing the phase outright (fnum 0) was tried, since bit 8 then never
;    toggles and the spike cannot exist. It measures WORSE - 9.38 against 9.26 -
;    and 5.6 dB quieter, because a frozen bit 8 leaves the snare emitting only
;    +max or 0. It goes unipolar and loses half its swing. The slow toggle below
;    keeps it bipolar, and puts the residual peak near 70 Hz where nothing hears
;    it. Also tried: maximum frequency, to push the peak to 12.4 kHz above the
;    reference's content - marginally better on period 32, worse on the others,
;    and very bright. Both lost to what is already here.
;
;    CHANNEL 7 IS PARKED LOW AND DOES NOT TRACK THE NOISE RATE. It used to, at
;    25 times the period, chosen to make the spectral CENTROID match. That was
;    the wrong target. Comparing the whole spectrum against the reference rather
;    than one summary number shows the snare has two separate faults:
;
;      - a tonal spike at twice channel 7's frequency, +19.8 dB at 277 Hz for
;        period 32 and +18.4 dB at 135 Hz for period 128. Real noise has no
;        such peak. This is the snare's square half, and tracking the rate is
;        what puts the spike somewhere audible.
;      - no rolloff. Above 4 kHz the OPL sits flat where the reference has
;        fallen 12 to 19 dB, because its noise generator runs at a FIXED clock.
;
;    Taking channel 7 low enough drops the square component below hearing and
;    the spike goes with it. Scored as RMS error across the whole spectrum, in
;    dB, against each reference mode:
;
;                        period 32   period 64   period 128
;      tracking, as was     9.86        11.70       12.51
;      parked at 35 Hz      9.12        10.93       11.91
;
;    Better on every mode, even though parking it means all three now sound
;    alike - the spike cost more than the tracking ever bought.
;
;    LIMIT, and it is a hard one: the LFSR in the sample-based build scores 3.77,
;    3.21 and 2.29 on that same measure. The OPL is further from real SN76496
;    noise than the reference's own period 32 and period 128 are from EACH OTHER
;    (7.07). The rolloff is why, and the OPL has no filter to fix it. Everything
;    else was tried and measured: operator multipliers, the hi-hat, the top
;    cymbal, tom and bass drum blended underneath, and high-feedback FM on a
;    melodic channel. The best of those beat this by about 1 dB while costing
;    7 dB of level it had no headroom to give back. If you want noise that is
;    actually right, that is what the hybrid build is for.
FMNoiseWhite    proc    near
                push    ax
                push    bx
                push    cx
                cmp     FreezeNoise,0           ; /F freezes channel 7 outright
                je      @@NotFrozen
                mov     ax,000A7h               ; fnum 0, block 0, written
                call    FMWrite                 ; straight to the registers -
                mov     ax,000B7h               ; FMSetPitch cannot reach fnum 0,
                call    FMWrite                 ; since 2359296/cx with cx maxing
                jmp     short @@PitchDone       ; at 65535 bottoms out at 36
@@NotFrozen:    mov     cx,3200                 ; ~35 Hz, deliberately. See above
                cmp     TrackNoise,0            ; /R puts the old rate-tracking
                je      @@PitchSet              ; behaviour back, for comparison
                mov     ax,NoisePeriod
                mov     cx,ax
                shl     ax,1
                add     ax,cx                   ; 3P
                shl     ax,3                    ; 24P
                add     ax,cx                   ; 25P
                cmp     ax,1700
                jbe     @@PitchOK
                mov     ax,1700
@@PitchOK:      mov     cx,ax
@@PitchSet:
                mov     KeyOnBit,0              ; BDh does the keying here; a
                mov     bl,7                    ; stray Bx key-on would fight it
                call    FMSetPitch
                mov     KeyOnBit,20h
@@PitchDone:
                movzx   bx,Volume4
                cmp     bl,16
                jbe     @@InRange
                mov     bl,16
@@InRange:      mov     ah,OPLvol[bx]
                add     ah,SnareBias
                cmp     ah,63
                jbe     @@TLok
                mov     ah,63
@@TLok:         mov     al,054h                 ; 40h+14h = snare drum level
                call    FMWrite

                mov     ah,020h                 ; rhythm mode on
                cmp     Volume4,1               ; 1 = SN attenuation 15 = off
                jbe     @@Quiet
                or      ah,008h                 ; + snare drum
@@Quiet:        call    FMSetBD
                pop     cx
                pop     bx
                pop     ax
                ret
                endp

;--- PERIODIC noise is not noise at all. The LFSR repeats every 15 shifts, so
;    the chip emits a pulse train one fifteenth of the shift rate - a buzz with
;    a definite pitch. A plain square channel reproduces that far better than
;    any noise source, so channel 3 plays it as a tone. The shift rate is twice
;    the tone rate for the same period, hence period * 15/2.
FMNoisePeriodic proc    near
                push    ax
                push    bx
                push    cx
                mov     ah,020h                 ; rhythm on, nothing triggered
                call    FMSetBD
                mov     ax,NoisePeriod
                mov     cx,ax
                shl     ax,4
                sub     ax,cx                   ; * 15
                shr     ax,1                    ; / 2
                mov     cx,ax
                mov     bl,3
                call    FMSetPitch
                mov     TLbias,BuzzBias
                mov     al,Volume4
                mov     bl,3
                call    FMSetVol
                mov     TLbias,0
                pop     cx
                pop     bx
                pop     ax
                ret
                endp

;--- push the emulated chip state to the OPL. Only the channel the write
;    actually touched: LastReg is the register number doubled, and the registers
;    pair up as (tone, volume) per channel, so LastReg shifted right twice IS
;    the channel - 0, 1, 2, or 3 for noise. Reprogramming all four on every
;    write meant about a dozen OPL register writes, each carrying its settling
;    delay, to service one byte from the game.
FMUpdate        proc    near
                push    ax
                push    bx
                push    cx
                mov     bl,LastReg
                shr     bl,2
                xor     bh,bh
                cmp     bl,1
                je      @@Ch1
                cmp     bl,2
                je      @@Ch2
                ja      @@Noise

                xor     bl,bl                   ; channel 0
                mov     cx,VoiceFreq[0]
                call    FMSetPitch
                mov     al,Volume1
                xor     bl,bl
                call    FMSetVol
                jmp     @@NoNoiseCh

@@Ch1:          mov     bl,1
                mov     cx,VoiceFreq[2]
                call    FMSetPitch
                mov     al,Volume2
                mov     bl,1
                call    FMSetVol
                jmp     @@NoNoiseCh

@@Ch2:          mov     bl,2
                mov     cx,VoiceFreq[4]
                call    FMSetPitch
                mov     al,Volume3
                mov     bl,2
                call    FMSetVol
                jmp     @@NoNoiseCh

@@Noise:        cmp     OutMode,OUT_HYBRID      ; in the hybrid the DAC has it
                je      @@NoNoiseCh
                ; the noise channel, only if /N was given
                cmp     NoiseOn,0
                je      @@NoNoiseCh
                cmp     NoiseWhite,0
                jne     @@White
                call    FMNoisePeriodic
                jmp     short @@NoNoiseCh
@@White:        xor     cx,cx                   ; channel 3 carries the periodic
                mov     bl,3                    ; buzz only - key it off here
                call    FMSetPitch
                call    FMNoiseWhite
@@NoNoiseCh:

                pop     cx
                pop     bx
                pop     ax
                ret
                endp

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
; With OPL output the ISR produces no samples at all - its output becomes NOPs.
; (The ISR still runs and still advances its phase counters; silencing it
; entirely is the obvious next optimisation, but this is the safe wiring-up.)
FMPatch:        db      090h,090h,090h,090h

FMInit          proc    near
                cmp     OPL2Mode,0
                je      @@IsOPL3
                mov     bx,offset OPLvol+2      ; a half-sine is about 8 dB
                mov     cx,15                   ; quieter than the OPL3 square,
@@Louder:       sub     byte ptr [bx],5         ; so give the whole table back
                inc     bx                      ; what headroom it has. TL 0 is
                loop    @@Louder                ; the ceiling, so this recovers
                                                ; 3.75 of the 8 dB and no more.
                add     SnareBias,5             ; the snare plays through that
                                                ; same table but is not a
                                                ; half-sine, so undo it there
                                                ; the delays stay at their OPL2
                                                ; values in this mode
                mov     WaveNum,1               ; half-sine. Waveform 3 looks
                                                ; more square-like, but it
                                                ; repeats TWICE per cycle, so
                                                ; its fundamental is an octave
                                                ; up - measured at exactly
                                                ; +100.0% on both test tones.
                                                ; Waveform 1 keeps the pitch.
                mov     CxVal,000h              ; no stereo bits on an OPL2 -
                jmp     short @@Waves           ; those bits are feedback there
@@IsOPL3:       mov     IdxDelay,2              ; The 6 and 24 reads these start
                mov     DatDelay,2              ; at are OPL2 settling times -
                                                ; 3.3us after an index and 23us
                                                ; after data, which at roughly
                                                ; 1us per ISA access is what they
                                                ; buy. An OPL3 specifies about
                                                ; 0.28us for both, so 2 reads is
                                                ; still an order of magnitude of
                                                ; margin and cuts 30 bus cycles
                                                ; per register write to 4.
                                                ; NOTE: DOSBox has no settling
                                                ; requirement whatever, so it
                                                ; CANNOT validate this. It needs
                                                ; checking on real hardware.
                mov     dx,OPLidx2              ; register 105h: OPL3 NEW bit,
                mov     al,05h                  ; without which waveforms 4-7
                out     dx,al                   ; (and 6 = square) do not exist
                mov     cx,6
@@w1:           in      al,dx
                loop    @@w1
                mov     dx,OPLdat2
                mov     al,01h
                out     dx,al

@@Waves:        mov     ax,2001h                ; reg 01h = WSE, waveform select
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
                mov     ah,WaveNum              ; 6 = square, 3 on an OPL2
                add     al,0E0h
                call    FMWrite
                pop     ax

                mov     al,0C0h                 ; feedback 0, connection FM, and
                add     al,bl                   ; BOTH stereo bits - in OPL3 mode
                mov     ah,CxVal                ; a channel with neither is mute
                call    FMWrite

                inc     bl
                cmp     bl,4
                jb      @@Chan

                ; ---- rhythm mode, for the white-noise channel ----
                ; Operator 14h is the snare drum. Configure it as a gated,
                ; non-decaying voice so its level is set purely by TL and it
                ; holds for as long as BDh keeps it enabled - a PSG noise
                ; channel behaves that way, an actual snare does not.
                mov     ax,02131h               ; 20h+11h: the snare takes its
                call    FMWrite                 ; PHASE from operator 13, so 11h
                mov     ax,0F071h               ; must be set up even though the
                call    FMWrite                 ; hi-hat itself is never keyed -
                mov     ax,00F91h               ; leaving it at MULT 0.5 made the
                call    FMWrite                 ; snare measurably brighter
                mov     ax,03F51h
                call    FMWrite
                mov     ax,02134h               ; 20h+14h: sustaining EG, MULT 1
                call    FMWrite
                mov     ax,03F54h               ; 40h+14h: start silent
                call    FMWrite
                mov     ax,0F074h               ; 60h+14h: AR fastest, DR none
                call    FMWrite
                mov     ax,00F94h               ; 80h+14h: SL 0 (hold), RR fast
                call    FMWrite

                mov     al,0C7h                 ; channel 7 must be audible in
                mov     ah,CxVal                ; its own right
                call    FMWrite

                mov     ah,020h                 ; rhythm mode on, nothing
                call    FMSetBD                 ; triggered yet
                ret
                endp

;  The two hybrid slots. Hand-encoded for the same reason SBPatch is: a short
;  jump's displacement is relative to its own address, so it has to be computed
;  for where the bytes will actually run, not where they are assembled.
HybNoise:       db      0EBh                            ; jmp short MixDone
                db      offset MixDone - (offset NoisePatch + 2)
                db      090h,090h
HybTone:        db      030h,0C0h                       ; xor al,al
                db      0EBh                            ; jmp short MixDone
                db      offset MixDone - (offset TonePatch + 4)

SBPatch:        db      0E8h                    ; call near
                dw      offset SBOut - (offset PatchHere + 3)
                db      090h                    ; nop, filling the 4 bytes

; Reset the DSP and enable its output. A16INIT deliberately leaves the SB
; speaker OFF (right when nothing is playing digital audio), and direct DAC
; output stays inaudible until D1h turns it back on.
;  The DSP lives at three offsets from the base, so one variable drives all of
;  them. 220h unless /B gave a base or BLASTER named one.
;  Everything that differs between the NCR8496 in a Tandy and the TI SN76496 in
;  a PCjr, from MAME's device tables:
;
;                feedback   tap1  tap2  feedback fn   data bytes   LFSR reset
;    NCR8496      8000h      02h   20h    XNOR         ignored      on bit 2 change
;    SN76496     10000h      04h   08h    XOR          applied      every reg 6 write
;
;  The reset value is the feedback mask on both, so one variable serves for both.
;  Bring the hardware up for the selected engine and patch the ISR's output to
;  match. Shared by the install path and by /Z, which reconfigures a resident
;  copy - so this must leave everything the resident image needs in OUR image,
;  ready to be copied across.
ApplyOutput     proc    near
                push    cs
                pop     es
                call    SetChipType             ; NCR8496 unless /C
                call    SetSBPorts              ; SBBase -> the three port sites
                mov     UseOPL,0
                mov     si,offset NoPatch       ; start from "unpatched"
                mov     di,offset NoisePatch
                mov     cx,4
                rep     movsb
                mov     si,offset NoPatch
                mov     di,offset TonePatch
                mov     cx,4
                rep     movsb
                cmp     OutMode,OUT_OPL
                jb      @@NotFM
                call    FMInit
                mov     UseOPL,1
                cmp     OutMode,OUT_HYBRID
                je      @@Hyb
                mov     si,offset FMPatch       ; pure OPL: the ISR emits nothing
                jmp     short @@Patch
@@Hyb:          call    SBInit                  ; both chips: OPL for the tones,
                mov     si,offset HybNoise      ; the DAC for the noise alone
                mov     di,offset NoisePatch
                mov     cx,4
                rep     movsb
                mov     si,offset HybTone
                mov     di,offset TonePatch
                mov     cx,4
                rep     movsb
                mov     si,offset SBPatch
                jmp     short @@Patch
@@NotFM:        cmp     OutMode,OUT_SB
                jne     @@NotSB
                call    SBInit
                mov     si,offset SBPatch
                jmp     short @@Patch
@@NotSB:        cmp     Speaker,0
                je      @@Covox
                ret                             ; speaker: leave the ISR alone
@@Covox:        mov     si,offset CovoxPatch
@@Patch:        mov     di,offset PatchHere
                mov     cx,4
                rep     movsb
                ret
                endp

NoPatch         db      090h,090h,090h,090h

;  /Z hands a resident copy a new configuration rather than loading a second
;  one. Unloading still hangs the machine, so this is the way to change engines
;  without a reboot: configure OUR image, bring the hardware up, then copy the
;  bytes that differ into the resident one.
;
;  Only what ApplyOutput and SetChipType touch is copied. The sample rate, the
;  SB base and OPL2 mode are fixed when the supervisor installs and are NOT
;  reconfigurable - changing those still needs a reload.
ReconfList      dw      offset PatchHere,4
                dw      offset NoisePatch,4
                dw      offset TonePatch,4
                dw      offset OutMode,1
                dw      offset UseOPL,1
                dw      offset NoiseImpl,1
                dw      offset ChipIsSN,1
                dw      offset NoiseOn,1
                dw      offset TrackNoise,1
                dw      offset FreezeNoise,1
                dw      offset NoiseLFSR,4
                dw      offset NoiseResetVal,4
                dw      0,0

DoReconfig      proc    near
                mov     ax,HyperQueryAX
                mov     bx,HyperMagicBX
                int     2Fh
                cmp     ax,HyperHereAX
                jne     @@NotRes
                push    bx                      ; resident segment
                call    ApplyOutput             ; hardware + our own image
                pop     es
                mov     si,offset ReconfList
                cld
@@Item:         lodsw
                or      ax,ax
                jz      @@Done
                mov     di,ax
                mov     bx,ax
                lodsw
                mov     cx,ax
                push    si
                mov     si,bx
                rep     movsb
                pop     si
                jmp     @@Item
@@Done:         mov     dx,offset ReconfOK
                jmp     PrintAndExit
@@NotRes:       mov     dx,offset NoResident
                jmp     PrintAndExit
                endp

SetChipType     proc    near
                cmp     ChipIsSN,0
                jne     @@SN
                mov     NoiseTap1,002h
                mov     NoiseTap2,020h
                mov     NoiseInvert,1
                mov     dword ptr NoiseFbMask,000008000h
                mov     dword ptr NoiseResetVal,000008000h
                jmp     short @@Done
@@SN:           mov     NoiseTap1,004h
                mov     NoiseTap2,008h
                mov     NoiseInvert,0
                mov     dword ptr NoiseFbMask,000010000h
                mov     dword ptr NoiseResetVal,000010000h
@@Done:         mov     eax,NoiseResetVal
                mov     NoiseLFSR,eax
                ret
                endp

SetSBPorts      proc    near
                mov     ax,SBBase
                add     ax,6
                mov     SBResetPort,ax
                mov     ax,SBBase
                add     ax,0Ah
                mov     SBDataPort,ax
                mov     ax,SBBase
                add     ax,0Ch
                mov     SBcmdPort,ax
                ret
                endp

;  al -> its hex value, carry set if it is not a hex digit. Digits are tested
;  before the case fold, because 0DFh maps '0' to 10h rather than to itself.
HexDigit        proc    near
                cmp     al,'0'
                jb      @@Bad
                cmp     al,'9'
                ja      @@Alpha
                sub     al,'0'
                clc
                ret
@@Alpha:        and     al,0DFh
                cmp     al,'A'
                jb      @@Bad
                cmp     al,'F'
                ja      @@Bad
                sub     al,'A'-10
                clc
                ret
@@Bad:          stc
                ret
                endp

;  ds:si -> up to four hex digits in ax. Carry set when there were none, which
;  is how "/B" alone is told apart from "/B240".
ParseHexSI      proc    near
                push    bx
                push    cx
                xor     bx,bx
                xor     cx,cx
@@L:            mov     al,[si]
                call    HexDigit
                jc      @@Done
                inc     si
                shl     bx,4
                or      bl,al
                inc     cx
                cmp     cx,4
                jb      @@L
@@Done:         mov     ax,bx
                or      cx,cx                   ; also clears carry
                jnz     @@Ok
                stc
@@Ok:           pop     cx
                pop     bx
                ret
                endp

;  Look for BLASTER in the environment and take its A parameter as the base.
;  The PSP holds the environment segment at 2Ch. An explicit /Bxxx wins, so this
;  runs BEFORE the command line is parsed.
BlastName       db      'BLASTER='
ReadBlaster     proc    near
                push    ds
                push    es
                mov     ax,ds:[2Ch]
                or      ax,ax
                jz      @@Out
                mov     es,ax
                xor     di,di
@@NextVar:      cmp     byte ptr es:[di],0      ; a bare NUL ends the block
                je      @@Out
                push    di
                mov     si,offset BlastName
                mov     cx,8
                cld
                repe    cmpsb
                pop     di
                je      @@Found
@@ToEnd:        cmp     byte ptr es:[di],0
                je      @@Next
                inc     di
                jmp     @@ToEnd
@@Next:         inc     di
                jmp     @@NextVar
@@Found:        add     di,8
@@ScanA:        mov     al,es:[di]
                or      al,al
                jz      @@Out
                inc     di
                and     al,0DFh
                cmp     al,'A'
                jne     @@ScanA
                xor     bx,bx
                xor     cx,cx
@@Hex:          mov     al,es:[di]
                call    HexDigit
                jc      @@Store
                inc     di
                shl     bx,4
                or      bl,al
                inc     cx
                cmp     cx,4
                jb      @@Hex
@@Store:        or      cx,cx
                jz      @@Out
                mov     SBBase,bx
@@Out:          pop     es
                pop     ds
                ret
                endp

SBInit          proc    near
                mov     dx,0226h                ; base + 6 = reset
SBResetPort     equ     word ptr $-2
                mov     al,1
                out     dx,al
                mov     cx,400
@@Delay:        in      al,80h                  ; ~1us apiece
                loop    @@Delay
                xor     al,al
                out     dx,al

                mov     dx,022Ah                ; base + Ah = read data
SBDataPort      equ     word ptr $-2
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
                cmp     al,'Z'
                je      @@GoReconf              ; never returns
                jmp     @@Next
@@None:         ret
;  /Z has to read the REST of the command line before it can act, but it must
;  still happen out here, ahead of CheckCPU - a resident TEMU has the CPU in V86
;  mode and CheckCPU refuses to run in it, the same reason /U and /I sit here.
@@GoReconf:     call    CheckCmdLine
                jmp     DoReconfig              ; never returns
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
                cmp     al,'N'
                je      @@Noise
                cmp     al,'A'
                je      @@AdLib
                cmp     al,'R'
                je      @@RateTrack
                cmp     al,'F'
                je      @@FreezeN
                cmp     al,'P'
                je      @@ParkN
                cmp     al,'O'
                je      @@OPLout
                cmp     al,'Y'
                je      @@Hybrid
                cmp     al,'W'
                je      @@WaveTab
                cmp     al,'C'
                je      @@ChipSN
                cmp     al,'Z'
                je      @@Reconf
@@BadOption:    mov     dx,offset BadOption
                jmp     PrintAndExit

@@PrintHelp:    mov     dx,offset HelpText
                jmp     PrintAndExit

@@Speaker:      inc     Speaker
                mov     OutMode,OUT_SPKR
                jmp     @@NextChar

@@Blaster:      mov     SBmode,1
                mov     OutMode,OUT_SB
                mov     Speaker,0               ; no speaker gating in SB mode
                call    ParseHexSI              ; /B240 overrides the default
                jc      @@NextChar
                mov     SBBase,ax
                jmp     @@NextChar

;  /U asks the ALREADY RESIDENT copy to unload. This instance is an ordinary
;  real-mode program at this point - CheckCmdLine runs before SwitchToPM - and
;  under a resident supervisor it is a VM86 guest, so the INT 2Fh below faults
;  to the supervisor rather than reaching the real IVT. If no supervisor is
;  loaded the interrupt just travels the normal INT 2Fh chain and AX comes back
;  unchanged, which is the "not loaded" case.
@@Unload:       jmp     DoUnloadRequest

@@Noise:        mov     NoiseOn,1
                jmp     @@NextChar
@@AdLib:        mov     OPL2Mode,1
                jmp     @@NextChar
@@RateTrack:    mov     TrackNoise,1
                mov     FreezeNoise,0
                jmp     @@NextChar
@@FreezeN:      mov     FreezeNoise,1
                mov     TrackNoise,0
                jmp     @@NextChar
@@ParkN:        mov     FreezeNoise,0           ; parked: neither of the above
                mov     TrackNoise,0
                jmp     @@NextChar
@@OPLout:       mov     OutMode,OUT_OPL
                mov     NoiseOn,1
                jmp     @@NextChar
@@Hybrid:       mov     OutMode,OUT_HYBRID
                jmp     @@NextChar
@@WaveTab:      mov     NoiseImpl,1
                jmp     @@NextChar
@@ChipSN:       mov     ChipIsSN,1
                jmp     @@NextChar
@@Reconf:       mov     Reconfig,1
                jmp     @@NextChar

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
                mov     OutMode,OUT_COVOX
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
                call    ApplyOutput
                mov     idInt32.SegLimit,offset IRQ0handler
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

                xor     bx,bx                   ; phase increments for the three
                mov     cx,32                   ; fixed noise rates. TimerFreq is
@@NoiseTab:     mov     ax,3000h                ; fixed by now, so these never
                mul     TimerFreq               ; change and Register6 can just
                cmp     dx,cx                   ; look them up
                jb      @@NTSafe
                mov     ax,0FFFFh
                jmp     short @@NTStore
@@NTSafe:       div     cx
@@NTStore:      mov     NoiseIncTab[bx],ax
                shl     cx,1
                add     bx,2
                cmp     bx,6
                jb      @@NoiseTab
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
                call    ReadBlaster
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
