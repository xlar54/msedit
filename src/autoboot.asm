;=======================================================================================
; autoboot.asm - AUTOBOOT.C65: one line of BASIC 65 that runs the editor.
;
;   1 RUN"MSEDIT"
;
; A MEGA65 runs AUTOBOOT.C65 from the disk in drive 8 when it starts. RUN with a name loads
; that program from the disk and runs it, so the editor is on the disk only once. The name
; is in upper case: c1541 writes the lower case "msedit" as PETSCII "MSEDIT".
;=======================================================================================
T_RUN   = $8A                           ; BASIC's RUN token

        * = $2001
        .word l_end                     ; the link to the next line
        .word 1                         ; the line number
        .byte T_RUN
        .text '"MSEDIT"'
        .byte 0                         ; the end of the line
l_end:  .word 0                         ; the end of the program
