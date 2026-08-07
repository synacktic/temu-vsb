;  Count tight-loop iterations over a fixed wall-clock window, so whatever CPU
;  a resident TEMU is taking shows up as a smaller count. /W adds SN76496
;  register writes to the loop, which trap to the supervisor - that separates
;  the cost of the interrupt handler from the cost of servicing a game's writes.
                .386
CODE            segment use16
                assume  cs:CODE, ds:CODE
                org     100h
Start:          jmp     Begin

WriteMode       db      0
TICKS           equ     91                      ; ~5 seconds at 18.2 Hz
Msg             db      'count=$'
CRLF            db      13,10,'$'

Begin:          cld
                mov     si,81h                  ; look for /W
@@Scan:         lodsb
                cmp     al,13
                je      @@Scanned
                and     al,0DFh
                cmp     al,'W'
                je      @@IsW
                cmp     al,'N'
                jne     @@Scan
                mov     WriteMode,2
                jmp     @@Scan
@@IsW:          mov     WriteMode,1
@@Scanned:
                xor     ax,ax
                mov     es,ax
                mov     bx,es:[46Ch]            ; sync to a tick boundary
@@Sync:         cmp     bx,es:[46Ch]
                je      @@Sync
                mov     bx,es:[46Ch]
                xor     esi,esi                 ; iteration counter
                mov     dx,0C0h
                cmp     WriteMode,2
                je      @@OuterN
                cmp     WriteMode,0
                jne     @@OuterW

@@Outer:        mov     cx,64
@@Inner:        nop
                nop
                loop    @@Inner
                inc     esi
                mov     ax,es:[46Ch]
                sub     ax,bx
                cmp     ax,TICKS
                jb      @@Outer
                jmp     @@Done

@@OuterW:       mov     cx,64
@@InnerW:       mov     al,80h                  ; latch ch0 period low
                out     dx,al
                mov     al,020h                 ; data byte: period high
                out     dx,al
                loop    @@InnerW
                inc     esi
                mov     ax,es:[46Ch]
                sub     ax,bx
                cmp     ax,TICKS
                jb      @@OuterW

@@OuterN:       mov     cx,64
@@InnerN:       mov     al,0E4h                 ; noise control: white, period 32
                out     dx,al
                mov     al,0E6h                 ; white, period 128 - a MODE
                out     dx,al                   ; change, the expensive path
                loop    @@InnerN
                inc     esi
                mov     ax,es:[46Ch]
                sub     ax,bx
                cmp     ax,TICKS
                jb      @@OuterN

@@Done:         mov     dx,offset Msg
                mov     ah,9
                int     21h
                mov     eax,esi
                call    PrintDec
                mov     dx,offset CRLF
                mov     ah,9
                int     21h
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
CODE            ends
                end     Start
