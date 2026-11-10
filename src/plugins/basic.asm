;=======================================================================================
; plugins/basic.asm - BASIC 65 programs as text.
;
;   Open BASIC Program      a tokenized PRG -> a new document: "10 PRINT ..."
;   Save as BASIC Program   the document -> a tokenized PRG at $2001
;
; The keywords come from the machine's own ROM, so they always match the BASIC it runs:
; three tables, each keyword with bit 7 set on its last character, found by their first
; keywords. Tokens the ROM doesn't list, and anything else with bit 7 set, pass through as
; they are, so a program comes back from a listing byte for byte.
;
; Saving tokenizes the longest keyword at each place (DOT is $FE $4C, not DO and T), except in
; quotes, after REM and in DATA up to a colon, as BASIC does. "?" is PRINT. The lines are saved
; in the order of their numbers, as BASIC would keep them; a number used twice is an error.
; For that, PLUGIN_ATTIC holds a map: for each line number, the document line + 1 (0 = none).
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/zp.asm"

; base page: any editor call may change these, so they're set up again after each one
rp      = ptr0                          ; 32-bit: the ROM
mp      = ptr1                          ; 32-bit: the line number map
bp      = tmp4                          ; the editor's line buffer, or KS_BUF
kp      = tmp6                          ; a keyword

T_REM   = $8F
T_DATA  = $83
T_PRINT = $99
MAXLINE = 250                           ; the most a tokenized line may hold
TB_SIZE = 1400                          ; room for each keyword table

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 2
        #PLUGIN_COMMAND bas_open
        #PLUGIN_COMMAND bas_save
        #PLUGIN_TEXT "&Open BASIC Program...", "Lists a BASIC 65 program (a PRG) as text"
        #PLUGIN_TEXT "&Save as BASIC Program...", "Tokenizes this text into a BASIC 65 program"

;---------------------------------------------------------------------------------------
; the editor's variables
;---------------------------------------------------------------------------------------
; Y = a PV_ entry - API_VARS: kp = the variable's address
pv:
        lda API_VARS,y
        sta kp
        lda API_VARS+1,y
        sta kp+1
        rts

; bp = the line buffer
ldbuf:
        lda PV_BUF
        sta bp
        lda PV_BUF+1
        sta bp+1
        rts

; A = a value for the byte variable at PV offset Y
setpv:
        pha
        jsr pv
        pla
        ldy #0
        sta (kp),y
        rts

; the byte variable at PV offset Y -> A
getpv:
        jsr pv
        ldy #0
        lda (kp),y
        rts

;---------------------------------------------------------------------------------------
; the keyword tables, from the ROM
;---------------------------------------------------------------------------------------
pat_main:       .byte 'G', 'O' | $80, 'R', 'G', 'R', 'A', 'P', 'H', 'I', 'C' | $80, 0
pat_start:      .byte 'E', 'N', 'D' | $80, 'F', 'O', 'R' | $80, 0
pat_ce:         .byte 'P', 'O', 'T' | $80, 'B', 'U', 'M', 'P' | $80, 0
pat_fe:         .byte 'B', 'A', 'N', 'K' | $80, 'F', 'I', 'L', 'T', 'E', 'R' | $80, 0
msg_norom:      .null "This ROM's BASIC keywords weren't found"

; compare the pattern in patbuf with the ROM at rp: carry clear if they match
match_bp:
        ldz #0
        ldx #0
-       lda patbuf,x
        beq +
        lda [rp],z
        cmp patbuf,x
        bne ++
        inz
        inx
        bra -
+       ldz #0
        clc
        rts
+       ldz #0
        sec
        rts

; A/X = a pattern -> patbuf
setpat:
        sta kp
        stx kp+1
        ldy #0
-       lda (kp),y
        sta patbuf,y
        beq +
        iny
        bra -
+       rts

; rp = the start of the ROM
rom_start:
        lda #0
        sta rp
        sta rp+1
        sta rp+3
        lda #2
        sta rp+2
        rts

; forward from rp to the pattern in patbuf: carry set if it isn't before $40000
find_fwd:
-       jsr match_bp
        bcc +
        inc rp
        bne -
        inc rp+1
        bne -
        inc rp+2
        lda rp+2
        cmp #4
        bcc -
        sec
+       rts

; back from rp, up to 8 KB, to the pattern in patbuf
find_back:
        lda #$20
        sta cnt+1
        lda #0
        sta cnt
fb_loop:
        jsr match_bp
        bcc fb_end
        ; rp - 1
        lda rp
        bne fb_lo
        lda rp+1
        bne fb_mid
        dec rp+2
fb_mid: dec rp+1
fb_lo:  dec rp
        ; and no further than 8 KB
        lda cnt
        bne fb_cnt
        dec cnt+1
        bmi fb_none
fb_cnt: dec cnt
        bra fb_loop
fb_none:
        sec
fb_end:
        rts

; the table at rp -> A/X, up to its 0. Carry set if it's too long for the room.
copy_table:
        sta kp
        stx kp+1
        lda #<TB_SIZE
        sta cnt
        lda #>TB_SIZE
        sta cnt+1
        ldz #0
ct_loop:
        ldy #0
        lda [rp],z
        sta (kp),y
        beq ct_done                     ; (the 0 at the end, copied too)
        inc rp
        bne ct_rp
        inc rp+1
        bne ct_rp
        inc rp+2
ct_rp:  inc kp
        bne ct_kp
        inc kp+1
ct_kp:  lda cnt
        bne ct_cnt
        dec cnt+1
        bmi ct_full
ct_cnt: dec cnt
        bra ct_loop
ct_done:
        clc
        rts
ct_full:
        sec
        rts

; all three tables. Carry set, with a message, if the ROM hasn't got them.
get_tables:
        jsr rom_start
        lda #<pat_main
        ldx #>pat_main
        jsr setpat
        jsr find_fwd
        bcs no_rom
        lda #<pat_start
        ldx #>pat_start
        jsr setpat
        jsr find_back
        bcs no_rom
        lda #<tb_main
        ldx #>tb_main
        jsr copy_table
        bcs no_rom
        jsr rom_start
        lda #<pat_ce
        ldx #>pat_ce
        jsr setpat
        jsr find_fwd
        bcs no_rom
        lda #<tb_ce
        ldx #>tb_ce
        jsr copy_table
        bcs no_rom
        jsr rom_start
        lda #<pat_fe
        ldx #>pat_fe
        jsr setpat
        jsr find_fwd
        bcs no_rom
        lda #<tb_fe
        ldx #>tb_fe
        jsr copy_table
        bcs no_rom
        clc
        rts
no_rom:
        lda #<msg_norom
        ldx #>msg_norom
        jsr say
        sec
        rts

; kp = a table, A = which keyword in it: kp = that keyword. Carry set if there's no such one,
; or it's a placeholder (an empty or one-space entry, where the ROM has a gap).
keyword:
        tax
        ldy #0
kw_next:
        cpx #0
        beq kw_here
        ; past this keyword
kw_skip:
        lda (kp),y
        beq kw_none
        inc kp
        bne kw_kp
        inc kp+1
kw_kp:  and #$80
        beq kw_skip
        dex
        bra kw_next
kw_here:
        lda (kp),y
        beq kw_none
        cmp #$80                        ; (empty)
        beq kw_none
        cmp #$A0                        ; (a space)
        beq kw_none
        clc
        rts
kw_none:
        sec
        rts

;---------------------------------------------------------------------------------------
; messages and numbers
;---------------------------------------------------------------------------------------
; A/X = text: a box with OK
say:
        ldy #0
        jmp API_MSGBOX

; num -> decimal at the end of the buffer at kp, its length in Y (from Y)
pow_lo:         .byte <10000, <1000, <100, <10, <1
pow_hi:         .byte >10000, >1000, >100, >10, >1
decimal:
        sty dec_y
        lda #0
        sta dec_lead
        ldx #0
dec_digit:
        lda #'0'
        sta dec_d
-       sec
        lda num
        sbc pow_lo,x
        pha
        lda num+1
        sbc pow_hi,x
        bcc +
        sta num+1
        pla
        sta num
        inc dec_d
        bra -
+       pla
        lda dec_d
        cmp #'0'
        bne +
        cpx #4
        beq +
        lda dec_lead
        beq dec_next
+       inc dec_lead
        ldy dec_y
        lda dec_d
        sta (kp),y
        inc dec_y
dec_next:
        inx
        cpx #5
        bne dec_digit
        ldy dec_y
        rts

; "Line N: " + A/X's text -> msgbuf, shown, with the cursor on the line. N is the document's
; line, from 1. A % in the text is the number in pnum (the other line, for a duplicate).
line_error:
        sta bp
        stx bp+1
        lda bp
        pha
        lda bp+1
        pha
        lda li
        ldx li+1
        ldy #0
        jsr API_GOTO
        pla
        sta bp+1
        pla
        sta bp
        lda #<msgbuf
        sta kp
        lda #>msgbuf
        sta kp+1
        ldy #0
-       lda msg_line,y
        beq +
        sta (kp),y
        iny
        bra -
+       clc
        lda li
        adc #1
        sta num
        lda li+1
        adc #0
        sta num+1
        jsr decimal
        lda #':'
        sta (kp),y
        iny
        lda #' '
        sta (kp),y
        iny
        ldz #0
le_char:
        lda (bp),z
        cmp #'%'
        bne +
        ; the other line's number, from 1
        phz
        lda pnum
        sta num
        lda pnum+1
        sta num+1
        jsr decimal
        plz
        inz
        bra le_char
+       sta (kp),y
        cmp #0                          ; (the end: the flags were the % test's)
        beq +
        iny
        inz
        bra le_char
+       ldz #0
        lda #<msgbuf
        ldx #>msgbuf
        jmp say
msg_line:       .null "Line "

;---------------------------------------------------------------------------------------
; Open BASIC Program
;---------------------------------------------------------------------------------------
msg_discard:    .null "Discard the unsaved changes to this document?"
msg_notprg:     .null "That isn't a BASIC program"
msg_long:       .null "A line is too long to list: it's been cut short"
msg_mem:        .null "Out of memory: the listing stops there"
msg_listing:    .null " Listing..."
s_pr:           .null ",P,R"

bas_open:
        ldy #PV_MODIFIED - API_VARS
        jsr getpv
        beq +
        lda #<msg_discard
        ldx #>msg_discard
        ldy #2
        jsr API_MSGBOX
        cmp #1
        beq +
        rts
+       lda #0
        jsr API_FILE_DIALOG
        cmp #1
        beq +
        rts
+       jsr get_tables
        bcc +
        rts
+       lda #<msg_listing
        ldx #>msg_listing
        jsr API_STATUS
        ; open it
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        lda kp
        ldx kp+1
        ldy #0
        jsr API_NAME
        lda #<s_pr
        ldx #>s_pr
        jsr API_NAME_RAW
        tya
        pha
        lda #2
        ldy #PV_KST_SA - API_VARS
        jsr setpv
        pla
        jsr API_OPEN
        bcs op_notprg
        jsr API_REWIND
        ; the load address
        jsr API_GETC
        bcs op_notprg
        jsr API_GETC
        bcs op_notprg
        ; it's a file: the document goes
        jsr API_NEW_DOC
        lda #1
        ldy #PV_DOC_PET - API_VARS
        jsr setpv
        lda #1
        ldy #PV_DOC_EOL - API_VARS
        jsr setpv
        lda #0
        sta li
        sta li+1
        sta trunc
op_line:
        ; the link: 0 is the end
        jsr API_GETC
        bcs op_end
        sta lnk
        jsr API_GETC
        bcs op_end
        ora lnk
        beq op_end
        jsr API_GETC
        bcs op_end
        sta num
        jsr API_GETC
        bcs op_end
        sta num+1
        lda #<(obuf + 1)
        sta kp
        lda #>(obuf + 1)
        sta kp+1
        ldy #0
        jsr decimal
        lda #' '
        sta obuf+1,y
        iny
        sty oln
        lda #0
        sta inq
        sta inrem
        sta indata
op_byte:
        jsr API_GETC
        bcs op_last                     ; (cut short: keep what there is)
        cmp #0
        beq op_store
        sta b
        jsr detok
        bra op_byte
op_last:
        jsr store_line
        bra op_end
op_store:
        jsr store_line
        bcs op_end
        inc li
        bne op_line
        inc li+1
        bra op_line
op_end:
        jsr API_CLOSE
        lda #0
        tax
        tay
        jsr API_GOTO
        lda trunc
        beq +
        lda #<msg_long
        ldx #>msg_long
        jmp say
+       rts
op_notprg:
        jsr API_CLOSE
        lda #<msg_notprg
        ldx #>msg_notprg
        jmp say

; obuf -> document line li. Carry set if there's no room.
store_line:
        jsr ldbuf
        lda oln
        sta obuf
        ldy #0
-       lda obuf,y
        sta (bp),y
        cpy oln
        beq +
        iny
        bra -
+       lda li
        ora li+1
        bne +
        lda #0
        tax
        jmp API_WRITE_LINE
+       lda li
        ldx li+1
        jsr API_INSERT_LINE
        bcc +
        lda #<msg_mem
        ldx #>msg_mem
        jsr say
        sec
+       rts

; A = a byte of the line, b: onto obuf as text
emit:
        ldx oln
        cpx #255
        bne +
        lda #1
        sta trunc
        rts
+       sta obuf+1,x
        inc oln
        rts

detok:
        lda b
        ldx inq
        beq +
        cmp #'"'
        bne emit
        dec inq
        bra emit
+       ldx inrem
        bne emit
        cmp #'"'
        bne +
        inc inq
        bra emit
+       ldx indata
        beq +
        cmp #':'
        bne emit
        dec indata
        bra emit
+       cmp #$80
        bcc emit
        cmp #$FF                        ; (pi)
        beq emit
        cmp #$CE
        beq dt_ext
        cmp #$FE
        beq dt_ext
        ; a single-byte token
        lda #<tb_main
        sta kp
        lda #>tb_main
        sta kp+1
        lda b
        sec
        sbc #$80
        jsr keyword
        bcc +
        lda b
        bra emit
+       jsr emit_kw
        lda b
        cmp #T_REM
        bne +
        inc inrem
+       cmp #T_DATA
        bne +
        inc indata
+       rts
dt_ext:
        jsr API_GETC
        sta b2
        lda b
        cmp #$CE
        bne +
        lda #<tb_ce
        sta kp
        lda #>tb_ce
        sta kp+1
        bra ++
+       lda #<tb_fe
        sta kp
        lda #>tb_fe
        sta kp+1
+       lda b2
        sec
        sbc #2
        bcc dt_raw
        jsr keyword
        bcs dt_raw
        jmp emit_kw
dt_raw:
        lda b
        jsr emit
        lda b2
        jmp emit

; the keyword at kp -> obuf
emit_kw:
        ldy #0
-       lda (kp),y
        pha
        and #$7F
        phy
        jsr emit
        ply
        pla
        bmi +
        iny
        bra -
+       rts

;---------------------------------------------------------------------------------------
; Save as BASIC Program
;---------------------------------------------------------------------------------------
msg_nonum:      .null "this line has no line number"
msg_bignum:     .null "line numbers go up to 63999"
msg_twice:      .null "this line number is on line % too"
msg_toolong:    .null "this line is too long, tokenized"
msg_saving:     .null " Saving..."
msg_saved:      .null " Saved"
msg_writeerr:   .null "Couldn't write the program"
s_at:           .null "@0:"
s_pw:           .null ",P,W"

bas_save:
        jsr get_tables
        bcc +
        rts
+       ; pass 1: is every line right?
        jsr check_all
        bcc +
        rts
+       lda #1
        jsr API_FILE_DIALOG
        cmp #1
        beq +
        rts
+       lda #<msg_saving
        ldx #>msg_saving
        jsr API_STATUS
        lda #<s_at
        ldx #>s_at
        ldy #0
        jsr API_NAME_RAW
        phy
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        ply
        lda kp
        ldx kp+1
        jsr API_NAME
        lda #<s_pw
        ldx #>s_pw
        jsr API_NAME_RAW
        tya
        pha
        lda #2
        ldy #PV_KST_SA - API_VARS
        jsr setpv
        pla
        jsr API_OPEN
        bcc +
        jsr API_CLOSE
        jmp sv_error
+       lda #0
        sta wpos
        sta werr
        ; the load address, then each line
        lda #$01
        jsr put
        lda #$20
        jsr put
        lda #$01
        sta addr
        lda #$20
        sta addr+1
        lda #0
        sta lnum
        sta lnum+1
sv_line:
        ; the next line number with a line
        lda lnum+1
        cmp #>64000
        bne +
        lda lnum
        cmp #<64000
+       bcc +
        jmp sv_end
+       jsr map_at
        ldz #0
        lda [mp],z
        sta li
        inz
        lda [mp],z
        sta li+1
        ldz #0
        ora li
        beq sv_next
        lda li
        bne +
        dec li+1
+       dec li
        jsr tok_line
        ; the link: this line's address + 2 + 2 + its length + 1
        clc
        lda addr
        adc tln
        sta addr
        bcc +
        inc addr+1
+       clc
        lda addr
        adc #5
        sta addr
        bcc +
        inc addr+1
+       lda addr
        jsr put
        lda addr+1
        jsr put
        lda lnum
        jsr put
        lda lnum+1
        jsr put
        ldx #0
-       cpx tln
        beq +
        lda tbuf,x
        phx
        jsr put
        plx
        inx
        bra -
+       lda #0
        jsr put
sv_next:
        inc lnum
        bne +
        inc lnum+1
+       jmp sv_line
sv_end:
        lda #0
        jsr put
        lda #0
        jsr put
        jsr flush
        jsr API_CLOSE
        lda werr
        bne sv_error
        jsr API_DOS_STATUS
        cmp #20
        bcs sv_dos
        lda #<msg_saved
        ldx #>msg_saved
        jmp API_STATUS
sv_dos:
        ldy #PV_KS_BUF - API_VARS
        jsr pv
        lda kp
        ldx kp+1
        jmp say
sv_error:
        lda #<msg_writeerr
        ldx #>msg_writeerr
        jmp say

; carry set once li is past the document's last line
line_count:
        ldy #PV_LINES - API_VARS
        jsr pv
        ldy #1
        lda li+1
        cmp (kp),y
        bne +
        dey
        lda li
        cmp (kp),y
+       rts

; every line: a number, not too long, and each number once. Carry set, and said (with the
; cursor on the line), if one isn't. The map then gives the lines in the order of their numbers.
check_all:
        jsr map_clear
        lda #0
        sta li
        sta li+1
ca_loop:
        jsr line_count
        bcs ca_ok
        jsr tok_line
        bcc +
        lda terr
        beq ca_next                     ; (blank)
        jmp ca_err
+       ; this number's slot: used already?
        jsr map_at
        ldz #0
        lda [mp],z
        sta pnum
        inz
        lda [mp],z
        sta pnum+1
        ora pnum
        bne ca_twice
        ; the document line + 1
        clc
        lda li
        adc #1
        sta [mp],z                      ; (z = 1: the high byte after)
        php
        dez
        sta [mp],z
        plp
        lda li+1
        adc #0
        inz
        sta [mp],z
        ldz #0
ca_next:
        inc li
        bne ca_loop
        inc li+1
        bra ca_loop
ca_ok:
        clc
        rts
ca_twice:
        ldz #0
        lda #<msg_twice
        ldx #>msg_twice
        bra +
ca_err:
        lda terr_lo
        ldx terr_hi
+       jsr line_error
        sec
        rts

; mp = the map's slot for line number lnum: PLUGIN_ATTIC + lnum * 2
map_at:
        lda lnum
        asl
        sta mp
        lda lnum+1
        rol
        sta mp+1
        lda #0
        rol
        clc
        adc #(PLUGIN_ATTIC >> 16) & $FF
        sta mp+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta mp+3
        rts

; the map: all 0 (128 KB: four DMA fills of 32 KB)
map_clear:
        lda #0
        sta mc_n
-       ldx mc_n
        lda mc_addr,x
        sta mc_dst
        lda mc_bank,x
        sta mc_dst+1
        lda #0
        sta $D702
        sta $D704
        lda #>mc_list
        sta $D701
        lda #<mc_list
        sta $D705
        inc mc_n
        lda mc_n
        cmp #4
        bne -
        rts
mc_addr:        .byte $00, $80, $00, $80
mc_bank:        .byte (PLUGIN_ATTIC >> 16) & $0F, (PLUGIN_ATTIC >> 16) & $0F
                .byte ((PLUGIN_ATTIC >> 16) & $0F) + 1, ((PLUGIN_ATTIC >> 16) & $0F) + 1
mc_list:
        .byte $0B                       ; F018B
        .byte $81, PLUGIN_ATTIC >> 20   ; the destination's megabyte
        .byte $00
        .byte $03                       ; fill
        .word $8000
        .word $0000                     ; with 0
        .byte $00
        .byte $00
mc_dst = *                              ; (the destination's high byte, then its bank)
        .byte $00, $00
        .byte $00
        .word $0000

; byte A -> the output, through KS_BUF a block at a time
put:
        pha
        ldy #PV_KS_BUF - API_VARS
        jsr pv
        ldy wpos
        pla
        sta (kp),y
        inc wpos
        lda wpos
        cmp #254
        bne +
        jsr flush
+       rts
flush:
        lda wpos
        beq +
        ldy #PV_KST_COUNT - API_VARS
        jsr setpv
        jsr API_WRITE
        lda #0
        sta wpos
        ldy #PV_KST_ST - API_VARS
        jsr getpv
        and #$BF
        beq +
        sta werr
+       rts

; document line li -> tbuf (tln bytes) and lnum. Carry set if it's blank (terr = 0) or wrong
; (terr = 1, terr_lo/hi = what's wrong).
tok_line:
        lda li
        ldx li+1
        jsr API_READ_LINE
        ; a copy, in PETSCII: an ASCII document's letters are converted, keywords either case
        jsr ldbuf
        ldy #0
        lda (bp),y
        sta iln
        ldy #PV_DOC_PET - API_VARS
        jsr getpv
        sta ispet
        jsr ldbuf
        lda #0
        sta inq
        ldy #0
-       cpy iln
        beq tl_copied
        iny
        lda (bp),y
        dey
        ldx ispet
        bne +
        jsr to_pet
+       sta ibuf,y
        cmp #'"'
        bne +
        lda inq
        eor #1
        sta inq
+       iny
        bra -
tl_copied:
        lda #0
        sta terr
        ldx #0
        ; leading spaces
-       cpx iln
        beq tl_blank
        lda ibuf,x
        cmp #' '
        bne +
        inx
        bra -
+       ; the line number
        jsr is_digit
        bcs tl_nonum
        lda #0
        sta lnum
        sta lnum+1
-       cpx iln
        beq tl_body
        lda ibuf,x
        jsr is_digit
        bcs tl_body
        ; lnum = lnum * 10 + digit
        pha
        lda lnum
        sta num
        lda lnum+1
        sta num+1
        asl lnum
        rol lnum+1
        asl lnum
        rol lnum+1
        clc
        lda lnum
        adc num
        sta lnum
        lda lnum+1
        adc num+1
        sta lnum+1
        asl lnum
        rol lnum+1
        pla
        sec
        sbc #'0'
        clc
        adc lnum
        sta lnum
        bcc +
        inc lnum+1
+       lda lnum+1
        cmp #>64000
        bcc +
        bne tl_bignum
        lda lnum
        cmp #<64000
        bcs tl_bignum
+       inx
        bra -
tl_body:
        ; one space after the number is the listing's
        cpx iln
        beq +
        lda ibuf,x
        cmp #' '
        bne +
        inx
+       stx ip
        lda #0
        sta tln
        sta inq
        sta inrem
        sta indata
tl_char:
        ldx ip
        cpx iln
        bne +
        clc
        rts
+       lda ibuf,x
        sta b
        lda inq
        ora inrem
        beq +
        ; in quotes, or after REM: as it is
        lda b
        cmp #'"'
        bne tl_copy
        lda inrem
        bne tl_copy
        lda #0
        sta inq
        bra tl_copy
+       lda b
        cmp #'"'
        bne +
        inc inq
        bra tl_copy
+       ldx indata
        beq +
        cmp #':'
        bne tl_copy
        dec indata
        bra tl_copy
+       cmp #$80
        bcs tl_copy
        cmp #'?'
        bne +
        lda #T_PRINT
        jsr tl_out
        inc ip
        bra tl_char
+       jsr longest
        lda best_len
        beq tl_copy
        ; the token
        lda best_t
        jsr tl_out
        lda best_t
        cmp #$CE
        beq +
        cmp #$FE
        bne ++
+       lda best_i
        jsr tl_out
+       clc
        lda ip
        adc best_len
        sta ip
        lda best_t
        cmp #T_REM
        bne +
        inc inrem
+       cmp #T_DATA
        bne +
        inc indata
+       bra tl_char
tl_copy:
        lda b
        jsr tl_out
        inc ip
        bra tl_char
tl_blank:
        sec
        rts
tl_nonum:
        lda #<msg_nonum
        ldx #>msg_nonum
        bra tl_wrong
tl_bignum:
        lda #<msg_bignum
        ldx #>msg_bignum
tl_wrong:
        sta terr_lo
        stx terr_hi
        lda #1
        sta terr
        sec
        rts

; A -> tbuf. Too long: it's an error, through the stack (tl_char's caller gets carry set).
tl_out:
        ldx tln
        cpx #MAXLINE
        bcs +
        sta tbuf,x
        inc tln
        rts
+       pla
        pla
        lda #<msg_toolong
        ldx #>msg_toolong
        bra tl_wrong

is_digit:
        cmp #'0'
        bcc +
        cmp #'9' + 1
        bcs +
        clc
        rts
+       sec
        rts

; ASCII -> PETSCII for tokenizing: lower case letters stay lower case ($41-$5A); capitals do
; too outside quotes, so that keywords can be typed either way, and are $C1-$DA in quotes
to_pet:
        cmp #'a'
        bcc +
        cmp #'z' + 1
        bcs +
        sbc #$1F                        ; (carry clear: -$20)
        rts
+       cmp #'A'
        bcc +
        cmp #'Z' + 1
        bcs +
        ldx inq
        beq +
        ora #$80
+       rts

; the longest keyword at ibuf + ip, in any table: best_len (0 = none), best_t, best_i
longest:
        lda #0
        sta best_len
        lda #<tb_main
        ldx #>tb_main
        ldy #$80
        jsr scan_table
        lda #<tb_ce
        ldx #>tb_ce
        ldy #$CE
        jsr scan_table
        lda #<tb_fe
        ldx #>tb_fe
        ldy #$FE
        ; (falls into scan_table)

; one table at A/X, Y = $80 for single-byte tokens or the prefix
scan_table:
        sta kp
        stx kp+1
        sty st_t
        lda #0
        sta st_i
st_entry:
        ldy #0
        lda (kp),y
        bne +
        rts                             ; (the end)
+       ; a placeholder?
        cmp #$80
        beq st_skip
        cmp #$A0
        beq st_skip
        ; compare: entry bytes against ibuf from ip
        ldx ip
        ldy #0
-       cpx iln
        beq st_skip
        lda (kp),y
        and #$7F
        cmp ibuf,x
        bne st_skip
        lda (kp),y
        bmi st_match
        iny
        inx
        bra -
st_match:
        iny
        cpy best_len
        bcc st_skip
        beq st_skip
        sty best_len
        lda st_t
        cmp #$80
        bne +
        clc
        adc st_i
        sta best_t
        bra st_skip
+       sta best_t
        clc
        lda st_i
        adc #2
        sta best_i
st_skip:
        ; past this entry
        ldy #0
-       lda (kp),y
        inc kp
        bne +
        inc kp+1
+       and #$80
        beq -
        inc st_i
        bra st_entry

;---------------------------------------------------------------------------------------
; variables
;---------------------------------------------------------------------------------------
li:             .word 0                 ; the document line
lnk:            .byte 0
num:            .word 0
lnum:           .word 0
pnum:           .word 0
mc_n:           .byte 0
addr:           .word 0
cnt:            .word 0
dec_y:          .byte 0
dec_d:          .byte 0
dec_lead:       .byte 0
b:              .byte 0
b2:             .byte 0
inq:            .byte 0
inrem:          .byte 0
indata:         .byte 0
oln:            .byte 0
trunc:          .byte 0
iln:            .byte 0
ispet:          .byte 0
ip:             .byte 0
tln:            .byte 0
terr:           .byte 0
terr_lo:        .byte 0
terr_hi:        .byte 0
wpos:           .byte 0
werr:           .byte 0
best_len:       .byte 0
best_t:         .byte 0
best_i:         .byte 0
st_t:           .byte 0
st_i:           .byte 0

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        ; buffers: after the code, not in the file
        .virtual *
patbuf:         .fill 16
msgbuf:         .fill 96
obuf:           .fill 257               ; a line being listed: length, then text
ibuf:           .fill 256               ; a line being tokenized, in PETSCII
tbuf:           .fill 256               ; its tokens
tb_main:        .fill TB_SIZE
tb_ce:          .fill TB_SIZE
tb_fe:          .fill TB_SIZE
        .cerror * > PLUGIN_END + 1, "the plugin's buffers don't fit"
        .endv
