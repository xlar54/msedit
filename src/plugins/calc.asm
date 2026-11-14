;=======================================================================================
; plugins/calc.asm - a calculator, in decimal and hex.
;
;   Calculator          a box: type an expression, see its value in decimal and in hex, and
;                       put either one in at the cursor. A selection on one line starts it.
;   Evaluate Selection  the selected expression is replaced by its value: in hex if the
;                       expression starts with $, in decimal otherwise
;
; The expressions are the assembler's (plugins/expr.inc): 32-bit and signed, 64tass's
; operators and precedence, numbers as 123, $7B, %1111011 and 'c'.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/tui/tui_dialog.inc"
        .include "lib/zp.asm"

wp      = tmp4
wq      = tmp6

ID_EVAL = 1
ID_DEC  = 2
ID_HEX  = 3
ELEN    = 60                            ; the longest expression

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 2
        #PLUGIN_COMMAND calc
        #PLUGIN_COMMAND eval_sel
        #PLUGIN_TEXT "&Calculator...", "Works out an expression, in decimal and hex"
        #PLUGIN_TEXT "&Evaluate Selection", "Replaces the selected expression with its value"

;---------------------------------------------------------------------------------------
; Calculator
;---------------------------------------------------------------------------------------
dlg:
        #DLG 11, 56, t_calc, 0
        #DLG_LABEL 2, 2, t_expr
        #DLG_TEXT 2, 15, 38, ebuf, ELEN
        #DLG_LABEL 4, 4, r_dec
        #DLG_LABEL 5, 4, r_hex
        #DLG_HLINE 7
        #DLG_BUTTON 8, DLG_AUTO, t_eval, ID_EVAL, 1
        #DLG_BUTTON 8, DLG_AUTO, t_insd, ID_DEC
        #DLG_BUTTON 8, DLG_AUTO, t_insh, ID_HEX
        #DLG_BUTTON 8, DLG_AUTO, t_close, 0
        #DLG_END
t_calc:         .null "Calculator"
t_expr:         .null "Expression:"
t_eval:         .null "Evaluate"
t_insd:         .null "Insert Dec"
t_insh:         .null "Insert Hex"
t_close:        .null "Close"
t_dec:          .null "Decimal:  "
t_hex:          .null "Hex:      "

calc:
        lda #0
        sta ebuf
        jsr sel_text                    ; (a selection on one line: it's the expression)
        jsr clear_result
cl_loop:
        lda #<dlg
        ldx #>dlg
        jsr API_DIALOG
        cmp #ID_EVAL
        beq cl_eval
        cmp #ID_DEC
        beq cl_dec
        cmp #ID_HEX
        beq cl_hex
        rts
cl_eval:
        jsr evaluate
        jsr show_result
        bra cl_loop
cl_dec:
        jsr evaluate
        bcs cl_bad
        jsr fmt_dec
        jmp type_out
cl_hex:
        jsr evaluate
        bcs cl_bad
        jsr fmt_hex
        jmp type_out
cl_bad:
        jsr show_result
        bra cl_loop

; the result lines: "Decimal:  " and "Hex:      " with nothing after them
clear_result:
        ldx #0
-       lda t_dec,x
        sta r_dec,x
        lda t_hex,x
        sta r_hex,x
        beq +
        inx
        bra -
+       rts

; the value (or the error) into the result lines
show_result:
        bcc sr_value
        jsr clear_result
        ; the error, on the decimal line
        lda err_msg
        sta wp
        lda err_msg+1
        sta wp+1
        lda #0
        sta r_hex
        ldy #0
        ldx #0
-       lda (wp),y
        sta r_dec,x
        beq +
        iny
        inx
        cpx #46
        bcc -
        lda #0
        sta r_dec,x
+       rts
sr_value:
        jsr clear_result
        jsr fmt_dec
        ldx #0
-       lda obuf,x
        sta r_dec+10,x
        beq +
        inx
        bra -
+       jsr fmt_hex
        ldx #0
-       lda obuf,x
        sta r_hex+10,x
        beq +
        inx
        bra -
+       rts

; obuf -> typed at the cursor (replacing any selection)
type_out:
        lda #0
        sta oi
-       ldx oi
        lda obuf,x
        beq +
        jsr API_TYPE
        inc oi
        bra -
+       rts

;---------------------------------------------------------------------------------------
; Evaluate Selection
;---------------------------------------------------------------------------------------
msg_nosel:      .null "Select an expression on one line first"

eval_sel:
        lda #0
        sta ebuf
        jsr sel_text
        lda ebuf
        bne +
        lda #<msg_nosel
        ldx #>msg_nosel
        ldy #0
        jmp API_MSGBOX
+       jsr evaluate
        bcc +
        lda err_msg
        ldx err_msg+1
        ldy #0
        jmp API_MSGBOX
+       ; hex if it starts with $
        ldx #0
-       lda ebuf,x
        inx
        cmp #' '
        beq -
        cmp #'$'
        bne +
        jsr fmt_hex
        jmp type_out
+       jsr fmt_dec
        jmp type_out

; a selection on one line -> ebuf, in ASCII
sel_text:
        jsr API_SELECTION
        bcc +
        rts
+       ldy #PV_SEL - API_VARS
        jsr pv
        ; the same line, and something in it
        ldy #0
        lda (wq),y
        sta sl
        iny
        lda (wq),y
        sta sl+1
        iny
        lda (wq),y
        sta sc0
        iny
        lda (wq),y
        cmp sl
        bne st_r
        iny
        lda (wq),y
        cmp sl+1
        bne st_r
        iny
        lda (wq),y
        sta sc1
        sec
        sbc sc0
        beq st_r
        cmp #ELEN + 1
        bcs st_r
        lda sl
        ldx sl+1
        jsr API_READ_LINE
        bcs st_r
        ; columns sc0 to sc1 (inside the line's length)
        lda #0
        sta oi
st_copy:
        ldy #PV_BUF - API_VARS
        jsr pv
        lda sc0
        cmp sc1
        bcs st_end
        ldy #0
        cmp (wq),y
        bcs st_end
        tay
        iny
        lda (wq),y
        jsr API_FROM_DOC
        ldx oi
        sta ebuf,x
        inc oi
        inc sc0
        bra st_copy
st_end:
        ldx oi
        lda #0
        sta ebuf,x
st_r:   rts

;---------------------------------------------------------------------------------------
; evaluating: ebuf -> acc, carry clear. Carry set and err_msg if it's wrong.
;---------------------------------------------------------------------------------------
evaluate:
        ldx #0
-       lda ebuf,x
        sta lbuf,x
        beq +
        inx
        bra -
+       lda #0
        sta ix
        sta vsp
        sta ex_unk
        tsx
        stx ev_sp
        jsr skip_sp
        cmp #0
        beq ev_empty
        jsr expr
        jsr skip_sp
        cmp #0
        bne syntax
        clc
        rts
ev_empty:
        lda #<msg_empty
        ldx #>msg_empty
        ; (falls into fail)

; A/X = the error: back out of evaluate, from any depth, with carry set
fail:
        sta err_msg
        stx err_msg+1
        ldx ev_sp
        txs
        sec
        rts
syntax:
        lda #<msg_syntax
        ldx #>msg_syntax
        jmp fail
deep:
        lda #<msg_deep
        ldx #>msg_deep
        jmp fail
msg_empty:      .null "Type an expression"
msg_syntax:     .null "That isn't an expression"
msg_deep:       .null "It's too complicated"
msg_div0:       .null "It divides by zero"
msg_name:       .null "Names can't be used here"

; the hooks expr.inc needs: no * and no names here, and + and - are only signs
ex_star:
ex_symbol:
        lda #<msg_name
        ldx #>msg_name
        jmp fail
anon_ref:
        sec
        rts
encode:
        rts

skip_sp:
        ldx ix
-       lda lbuf,x
        cmp #' '
        bne +
        inx
        bra -
+       stx ix
        rts
is_start:
        cmp #'_'
        beq ++
        pha
        ora #$20
        cmp #'a'
        bcc +
        cmp #'z' + 1
        bcs +
        pla
        clc
        rts
+       pla
        sec
        rts
+       clc
        rts
is_digit:
        cmp #'0'
        bcc +
        cmp #'9' + 1
        bcs +
        clc
        rts
+       sec
        rts

        .include "plugins/expr.inc"

;---------------------------------------------------------------------------------------
; numbers out
;---------------------------------------------------------------------------------------
; acc in decimal, signed -> obuf
fmt_dec:
        ldx #3
-       lda acc,x
        sta num,x
        dex
        bpl -
        lda #0
        sta oi
        lda num+3
        bpl +
        lda #'-'
        jsr out
        sec
        ldx #0
-       lda #0
        sbc num,x
        sta num,x
        inx
        txa
        eor #4
        bne -
+       lda #0
        sta lead
        ldy #0                          ; which power of ten
fd_digit:
        lda #'0'
        sta digit
fd_sub:
        ; num - 10^n, if it doesn't go below 0
        tya
        asl
        asl
        tax
        sec
        lda num
        sbc pow,x
        sta t4
        lda num+1
        sbc pow+1,x
        sta t4+1
        lda num+2
        sbc pow+2,x
        sta t4+2
        lda num+3
        sbc pow+3,x
        bcc fd_put
        sta num+3
        lda t4+2
        sta num+2
        lda t4+1
        sta num+1
        lda t4
        sta num
        inc digit
        bra fd_sub
fd_put:
        lda digit
        cmp #'0'
        bne +
        cpy #9
        beq +
        ldx lead
        beq fd_next
+       inc lead
        jsr out
fd_next:
        iny
        cpy #10
        bne fd_digit
        rts
pow:    .dword 1000000000, 100000000, 10000000, 1000000, 100000, 10000, 1000, 100, 10, 1

; acc in hex -> obuf: $xx, $xxxx, $xxxxxx or $xxxxxxxx, as big as it needs
fmt_hex:
        lda #0
        sta oi
        lda #'$'
        jsr out
        ldx #3
        lda acc+3
        bne +
        dex
        lda acc+2
        bne +
        dex
        lda acc+1
        bne +
        dex
+
-       lda acc,x
        jsr out_hex2
        dex
        bpl -
        rts
out_hex2:
        pha
        lsr
        lsr
        lsr
        lsr
        jsr out_nib
        pla
        and #15
out_nib:
        cmp #10
        bcc +
        adc #6                          ; (carry set: +7)
+       adc #'0'
        ; (falls into out)
; A -> obuf, kept 0-terminated. Keeps X and Y.
out:
        phx
        ldx oi
        sta obuf,x
        lda #0
        sta obuf+1,x
        inc oi
        plx
        rts

pv:
        lda API_VARS,y
        sta wq
        lda API_VARS+1,y
        sta wq+1
        rts

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        .virtual *
ebuf:           .fill ELEN + 2
lbuf:           .fill ELEN + 2
r_dec:          .fill 48
r_hex:          .fill 48
obuf:           .fill 16
ix:             .byte ?
ev_sp:          .byte ?
err_msg:        .word ?
oi:             .byte ?
num:            .dword ?
t4:             .dword ?
lead:           .byte ?
digit:          .byte ?
sl:             .word ?
sc0:            .byte ?
sc1:            .byte ?
        .include "plugins/expr_vars.inc"
        .cerror * > PLUGIN_END + 1, "the plugin's buffers don't fit"
        .endv
