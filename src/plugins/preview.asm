;=======================================================================================
; plugins/preview.asm - a file, to read in a box, without opening it.
;
;   Preview File   a file -> a box with its text, to scroll through with the cursor keys,
;                  F9 and F11, the mouse or the scroll bar. The document isn't touched.
;
; ASCII or PETSCII is judged from the file's first block, as the editor judges it when it
; opens one: PETSCII's capitals and graphics count for PETSCII, ASCII's lower case, line
; feeds and tabs against. ASCII splits lines at CR, LF or CR+LF and turns tabs into spaces;
; PETSCII splits at CR. The text is kept as ASCII, with a . for what can't be shown, and a
; line wider than the box goes on over the next rows.
;
; Memory, in PLUGIN_ATTIC: the text (64 KB), then where each row starts. A bigger file shows
; as much as fits, and says so.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/tui/tui_dialog.inc"
        .include "lib/zp.asm"

ap      = ptr0                          ; 32-bit: attic
wp      = tmp4
wq      = tmp6

A_TEXT  = (PLUGIN_ATTIC >> 16) & $FF    ; $78: the text
A_ROWS  = A_TEXT + 1                    ; $79: where each row starts, 2 bytes each
MAXROWS = 32768
WRAP    = 72                            ; a row's width, in the list

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 1
        #PLUGIN_COMMAND preview
        #PLUGIN_TEXT "Pre&view File...", "Shows a file's text in a box, without opening it"

dlg:
        #DLG 23, 78, title, 0
        #DLG_LABEL 1, 2, info
        #DLG_LIST 3, 2, 74, 15, item, lstate   ; (its frame takes the rows round it)
        #DLG_HLINE 19
        #DLG_BUTTON 20, DLG_AUTO, t_close, 0, 1
        #DLG_END
t_close:        .null "Close"
t_preview:      .null "Preview: "
s_rows:         .null " rows, "
s_row:          .null " row, "
s_ascii:        .null "ASCII"
s_pet:          .null "PETSCII"
s_cut:          .null ". Only the first 64 KB fits."
msg_noread:     .null "That file couldn't be read"
msg_working:    .null " Reading..."
s_sr:           .null ",S,R"
s_pr:           .null ",P,R"

preview:
        lda #0
        jsr API_FILE_DIALOG
        cmp #1
        beq +
        rts
+       lda #<msg_working
        ldx #>msg_working
        jsr API_STATUS
        jsr load_file
        bcc +
        rts
+       jsr make_titles
        lda nrows
        sta lstate
        lda nrows+1
        sta lstate+1
        lda #0
        sta lstate+2
        sta lstate+3
        sta lstate+4
        sta lstate+5
        lda #<dlg
        ldx #>dlg
        jmp API_DIALOG

;---------------------------------------------------------------------------------------
; reading it
;---------------------------------------------------------------------------------------
; PV_FILE_NAME -> rows in attic: nrows. Carry set (said) if it can't be read.
load_file:
        lda #<s_sr
        ldx #>s_sr
        jsr open_as
        bcc lf_open
        cmp #64                         ; a type mismatch: maybe a PRG
        bne lf_bad
        lda #<s_pr
        ldx #>s_pr
        jsr open_as
        bcs lf_bad
lf_open:
        lda #0
        sta nrows
        sta nrows+1
        sta tpos
        sta tpos+1
        sta full
        sta llen
        sta lastcr
        sta hpos
        sta cut
        sta col
        sta wrapped
        ; (open_as has read the first block, to judge the format by)
        jsr judge
lf_loop:
        ; the next byte: from the first block, then from the file
        lda hpos
        cmp nhead
        bcs +
        tax
        lda head,x
        inc hpos
        bra lf_byte
+       lda ended
        bne lf_eof
        jsr API_GETC
        bcs lf_eof
lf_byte:
        ldx full
        bne lf_eof                      ; (full: that's all that's shown)
        ldx ispet
        bne lf_pet
        cmp #10
        bne lf_notlf
        ldx lastcr
        beq lf_eol                      ; (an LF on its own)
        lda #0                          ; (the LF of a CR+LF)
        sta lastcr
        bra lf_loop
lf_notlf:
        ldx #0
        stx lastcr
        cmp #13
        bne +
        inc lastcr
        bra lf_eol
+       cmp #9
        bne lf_char
        ; a tab: spaces to the next stop of 8
-       lda #' '
        jsr put
        lda col
        and #7
        bne -
        bra lf_loop
lf_pet:
        cmp #13
        beq lf_eol
lf_char:
        jsr shown
        jsr put
        bra lf_loop
lf_eol:
        jsr end_line
        jmp lf_loop
lf_eof:
        jsr end_line                    ; (the last line, which has no line end)
        jsr API_CLOSE
        clc
        rts
lf_bad:
        lda #<msg_noread
        ldx #>msg_noread
        ldy #0
        jsr API_MSGBOX
        sec
        rts

; a line's end: its last row (none if it ended just as a row filled up)
end_line:
        lda llen
        bne +
        lda wrapped
        bne ++
+       jsr commit
+       lda #0
        sta col
        sta wrapped
        rts

; A/X = ",S,R" or ",P,R": PV_FILE_NAME opened. Carry set and A = the DOS's error if not.
; (The status is asked for only after closing: the status channel closes the drive's files.)
open_as:
        sta wp
        stx wp+1
        lda wp
        pha
        lda wp+1
        pha
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        lda wq
        ldx wq+1
        ldy #0
        jsr API_NAME
        pla
        tax
        pla
        jsr API_NAME_RAW
        tya
        pha
        lda #2
        ldy #PV_KST_SA - API_VARS
        jsr pv
        ldy #0
        lda #2
        sta (wq),y
        pla
        jsr API_OPEN
        bcs oa_err
        jsr API_REWIND
        lda #0
        sta nhead
        sta ended
        ; nothing at all, and an error: ask the drive why
        jsr API_GETC
        bcs +
        sta head
        inc nhead
        ; (the rest of the first block: load_file reads it after this one)
        jsr oa_more
        clc
        rts
+       ldy #PV_KST_ST - API_VARS
        jsr pv
        ldy #0
        lda (wq),y
        and #$BF
        bne oa_err
        lda #1
        sta ended                       ; (an empty file)
        clc
        rts
oa_err: jsr API_CLOSE
        jsr API_DOS_STATUS
        sec
        rts
; the rest of the first block, up to 254 bytes
oa_more:
-       lda nhead
        cmp #254
        beq +
        jsr API_GETC
        bcs ++
        ldx nhead
        sta head,x
        inc nhead
        bra -
+       rts
+       lda #1
        sta ended
        rts

; the first block: PETSCII, or ASCII? (as ed_detect_format judges)
judge:
        lda #0
        sta npet
        sta npet+1
        sta nasc
        sta nasc+1
        ldx #0
jd_loop:
        cpx nhead
        beq jd_end
        lda head,x
        inx
        cmp #10
        beq jd_asc
        cmp #9
        beq jd_asc
        cmp #$61
        bcc jd_loop
        cmp #$7B
        bcc jd_asc
        cmp #$A0
        bcc jd_loop
        cmp #$C0
        bcc jd_pet
        cmp #$C1
        bcc jd_loop
        cmp #$DB
        bcs jd_loop
jd_pet: inc npet
        bne jd_loop
        inc npet+1
        bra jd_loop
jd_asc: inc nasc
        bne jd_loop
        inc nasc+1
        bra jd_loop
jd_end:
        ; PETSCII unless ASCII has more
        lda #1
        sta ispet
        lda npet+1
        cmp nasc+1
        bne +
        lda npet
        cmp nasc
+       bcs +
        lda #0
        sta ispet
+       rts

; a byte of the file -> what's shown for it (ASCII; . for what can't be)
shown:
        ldx ispet
        bne sh_pet
        cmp #$20
        bcc sh_dot
        cmp #$7F
        bcs sh_dot
        rts
sh_pet:
        cmp #$A0
        bne +
        lda #' '
        rts
+       cmp #$41
        bcc +
        cmp #$5B
        bcs ++
        ora #$20                        ; PETSCII's lower case
        rts
+       cmp #$20
        bcc sh_dot
        rts                             ; (space, digits, punctuation, @)
+       cmp #$60
        bcs +
        cmp #$5C                        ; [ ] as they are; the pound sign, up and left arrow:
        beq sh_dot                      ;   no ASCII for them
        cmp #$5E
        bcs sh_dot
        rts
+       cmp #$61
        bcc sh_dot
        cmp #$7B
        bcs +
        and #$DF                        ; ($61-$7A: capitals too)
        rts
+       cmp #$C1
        bcc sh_dot
        cmp #$DB
        bcs sh_dot
        and #$7F                        ; PETSCII's capitals
        rts
sh_dot: lda #'.'
        rts

; A -> the row being read: a full row is stored, and the line goes on in the next one
put:
        ldx llen
        sta lbuf,x
        inc llen
        inc col
        lda #0
        sta wrapped
        lda llen
        cmp #WRAP
        bne +
        jsr commit
        lda #1
        sta wrapped
+       rts

; the row in lbuf -> the text and the rows' table. When there's no room, full is set.
commit:
        lda full
        bne cm_r
        lda nrows+1
        cmp #>MAXROWS
        bcs cm_full
        ; room: tpos + 1 + llen <= $10000
        sec
        lda tpos
        adc llen
        sta t0
        lda tpos+1
        adc #0
        bcc +
        ora t0
        bne cm_full
+       ; where it starts
        lda nrows
        asl
        sta ap
        lda nrows+1
        rol
        sta ap+1
        lda #A_ROWS
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        ldz #0
        lda tpos
        sta [ap],z
        inz
        lda tpos+1
        sta [ap],z
        ; its length, then it
        lda tpos
        sta ap
        lda tpos+1
        sta ap+1
        lda #A_TEXT
        sta ap+2
        ldz #0
        lda llen
        sta [ap],z
        ldx #0
-       cpx llen
        beq +
        inz
        lda lbuf,x
        sta [ap],z
        inx
        bra -
+       ldz #0
        sec
        lda tpos
        adc llen
        sta tpos
        bcc +
        inc tpos+1
        bne +
        lda #1                          ; (exactly full)
        sta full
        sta cut
+       inc nrows
        bne +
        inc nrows+1
+       lda #0
        sta llen
cm_r:   rts
cm_full:
        lda #1
        sta full
        sta cut
        rts

;---------------------------------------------------------------------------------------
; the box
;---------------------------------------------------------------------------------------
; the title ("Preview: NAME") and the line under it ("123 rows, ASCII")
make_titles:
        lda #<title
        sta wp
        lda #>title
        sta wp+1
        lda #0
        sta spos
        lda #<t_preview
        ldx #>t_preview
        jsr s_str
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        lda wq
        ldx wq+1
        jsr s_str
        lda #<info
        sta wp
        lda #>info
        sta wp+1
        lda #0
        sta spos
        lda nrows
        sta num
        lda nrows+1
        sta num+1
        jsr dec5
        ldx #0
-       lda nbuf,x
        cmp #' '
        beq +
        phx
        jsr s_put
        plx
+       inx
        cpx #5
        bne -
        lda nrows+1
        bne +
        lda nrows
        cmp #1
        bne +
        lda #<s_row
        ldx #>s_row
        bra ++
+       lda #<s_rows
        ldx #>s_rows
+       jsr s_str
        lda ispet
        beq +
        lda #<s_pet
        ldx #>s_pet
        bra ++
+       lda #<s_ascii
        ldx #>s_ascii
+       jsr s_str
        lda cut
        beq +
        lda #<s_cut
        ldx #>s_cut
        jsr s_str
+       rts
; A/X = a string -> on the end of the one at wp
s_str:
        sta wq
        stx wq+1
        ldy #0
-       lda (wq),y
        beq +
        jsr s_put
        iny
        bne -
+       rts
s_put:
        phy
        ldy spos
        cpy #72
        bcs +
        sta (wp),y
        iny
        lda #0
        sta (wp),y
        inc spos
+       ply
        rts

; num -> nbuf: 5 characters, right-aligned
dec5:
        ldx #0
dc_digit:
        lda #'0'
        sta digit
dc_sub:
        sec
        lda num
        sbc pow_lo,x
        tay
        lda num+1
        sbc pow_hi,x
        bcc +
        sta num+1
        sty num
        inc digit
        bra dc_sub
+       lda digit
        sta nbuf,x
        inx
        cpx #5
        bne dc_digit
        ldx #0
-       lda nbuf,x
        cmp #'0'
        bne +
        lda #' '
        sta nbuf,x
        inx
        cpx #4
        bne -
+       rts
pow_lo: .byte <10000, <1000, <100, <10, <1
pow_hi: .byte >10000, >1000, >100, >10, >1

; the list's row A/X -> A/X = its text. (The dialog is drawing: what it keeps on the base
; page is put back after.)
item:
        sta it_n
        stx it_n+1
        ldx #ZP_LO_LEN - 1
-       lda $02,x
        sta zsave,x
        dex
        bpl -
        ; where it starts
        lda it_n
        asl
        sta ap
        lda it_n+1
        rol
        sta ap+1
        lda #A_ROWS
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        ldz #0
        lda [ap],z
        pha
        inz
        lda [ap],z
        sta ap+1
        pla
        sta ap
        lda #A_TEXT
        sta ap+2
        ldz #0
        lda [ap],z
        sta it_len
        ldx #0
-       cpx it_len
        beq +
        inz
        lda [ap],z
        sta ibuf,x
        inx
        bra -
+       lda #0
        sta ibuf,x
        ldz #0
        ldx #ZP_LO_LEN - 1
-       lda zsave,x
        sta $02,x
        dex
        bpl -
        lda #<ibuf
        ldx #>ibuf
        rts
ZP_LO_LEN = txt_ptr + 2 - $02           ; the library's pointers and scratch

pv:
        lda API_VARS,y
        sta wq
        lda API_VARS+1,y
        sta wq+1
        rts

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        .virtual *
lstate:         .fill 6                 ; the list: count, top, selected
title:          .fill 80
info:           .fill 76
ibuf:           .fill WRAP + 2
lbuf:           .fill WRAP + 2
head:           .fill 256
nbuf:           .fill 5
zsave:          .fill ZP_LO_LEN
nhead:          .byte ?
hpos:           .byte ?
ended:          .byte ?
ispet:          .byte ?
npet:           .word ?
nasc:           .word ?
nrows:          .word ?
tpos:           .word ?
full:           .byte ?
cut:            .byte ?
llen:           .byte ?
col:            .byte ?
wrapped:        .byte ?
lastcr:         .byte ?
t0:             .byte ?
spos:           .byte ?
num:            .word ?
digit:          .byte ?
it_n:           .word ?
it_len:         .byte ?
        .cerror * > PLUGIN_END + 1, "the plugin's buffers don't fit"
        .endv
