;=======================================================================================
; plugins/reflow.asm - word wrap: paragraphs filled again to a width.
;
;   Reflow Paragraphs   a box: the width, and which paragraphs (the one at the cursor, the
;                       selected lines, or all of them)
;
; A paragraph is lines with text, between blank ones. Its words are put back into lines as
; long as fit in the width: the first line keeps the paragraph's first indent, and the rest
; take the second line's (so "- item" lists and hanging indents stay as they are). Spaces
; between words become one. A word longer than the width gets a line of its own.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/tui/tui_dialog.inc"
        .include "lib/zp.asm"

wp      = tmp4
wq      = tmp6

W_PARA  = 0                             ; which: the paragraph at the cursor
W_SEL   = 1                             ;   the selected lines
W_ALL   = 2                             ;   the whole document

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 1
        #PLUGIN_COMMAND reflow
        #PLUGIN_TEXT "&Reflow Paragraphs...", "Fills paragraphs again to a width (word wrap)"

dlg:
        #DLG 12, 46, t_title, 0
        #DLG_LABEL 2, 3, t_width
        #DLG_TEXT 2, 11, 6, wbuf, 3
        #DLG_RADIO 4, 3, t_para, which, W_PARA
        #DLG_RADIO 5, 3, t_sel, which, W_SEL
        #DLG_RADIO 6, 3, t_all, which, W_ALL
        #DLG_HLINE 8
        #DLG_BUTTON 9, DLG_AUTO, t_ok, 1, 1
        #DLG_BUTTON 9, DLG_AUTO, t_cancel, 0
        #DLG_END
t_title:        .null "Reflow Paragraphs"
t_width:        .null "Width:"
t_para:         .null "The paragraph at the cursor"
t_sel:          .null "The selected lines"
t_all:          .null "The whole document"
t_ok:           .null "OK"
t_cancel:       .null "Cancel"
msg_width:      .null "The width goes from 10 to 250"
msg_nosel:      .null "There's no selection"
msg_nopara:     .null "The cursor isn't in a paragraph"
msg_mem:        .null "Out of memory: the reflow stops there"

reflow:
        ; the width starts at 72, and the selection if there is one
        lda #'7'
        sta wbuf
        lda #'2'
        sta wbuf+1
        lda #0
        sta wbuf+2
        sta which
        jsr API_SELECTION
        bcs rf_ask
        lda #W_SEL
        sta which
rf_ask:
        lda #<dlg
        ldx #>dlg
        jsr API_DIALOG
        cmp #1
        beq +
        rts
+       jsr get_width
        bcc +
        lda #<msg_width
        ldx #>msg_width
        jsr say
        bra rf_ask
+       lda which
        cmp #W_SEL
        beq rf_sel
        cmp #W_ALL
        beq rf_all
        ; the paragraph at the cursor: up and down to the blank lines
        ldy #PV_LINE - API_VARS
        jsr getword
        sta first
        stx first+1
        jsr read_first
        jsr is_blank
        bcc +
        lda #<msg_nopara
        ldx #>msg_nopara
        jmp say
-       ; up
+       lda first
        ora first+1
        beq rf_down
        lda first
        sec
        sbc #1
        sta li
        lda first+1
        sbc #0
        sta li+1
        jsr read_li
        jsr is_blank
        bcs rf_down
        lda li
        sta first
        lda li+1
        sta first+1
        bra -
rf_down:
        lda first
        sta last
        lda first+1
        sta last+1
-       clc
        lda last
        adc #1
        sta li
        lda last+1
        adc #0
        sta li+1
        jsr li_in_doc
        bcs rf_go
        jsr read_li
        jsr is_blank
        bcs rf_go
        lda li
        sta last
        lda li+1
        sta last+1
        bra -
rf_sel:
        jsr API_SELECTION
        bcc +
        lda #<msg_nosel
        ldx #>msg_nosel
        jsr say
        jmp rf_ask
+       ldy #PV_SEL - API_VARS
        jsr pv
        ldy #0
        lda (wq),y
        sta first
        iny
        lda (wq),y
        sta first+1
        iny
        iny
        lda (wq),y
        sta last
        iny
        lda (wq),y
        sta last+1
        iny
        lda (wq),y                      ; the end's column: 0 = that line isn't in it
        bne rf_go
        lda last
        cmp first
        bne +
        lda last+1
        cmp first+1
        beq rf_go
+       lda last
        bne +
        dec last+1
+       dec last
        bra rf_go
rf_all:
        lda #0
        sta first
        sta first+1
        ldy #PV_LINES - API_VARS
        jsr getword
        sec
        sbc #1
        sta last
        txa
        sbc #0
        sta last+1
rf_go:
        jsr do_range
        lda first
        ldx first+1
        ldy #0
        jmp API_GOTO

; wbuf -> width (10-250): carry set if it isn't one
get_width:
        lda #0
        sta width
        sta width+1
        ldx #0
-       lda wbuf,x
        beq +
        cmp #'0'
        bcc gw_bad
        cmp #'9' + 1
        bcs gw_bad
        and #15
        pha
        ; width * 10 + digit
        lda width
        asl
        sta t0
        asl
        asl
        clc
        adc t0
        sta width
        pla
        clc
        adc width
        sta width
        inx
        cpx #3
        bcc -
+       cpx #0
        beq gw_bad
        cpx #3                          ; (300 and over would wrap round)
        bne +
        lda wbuf
        cmp #'3'
        bcs gw_bad
+       lda width
        cmp #10
        bcc gw_bad
        cmp #251
        bcs gw_bad
        clc
        rts
gw_bad: sec
        rts

;---------------------------------------------------------------------------------------
; the reflowing: lines first to last
;---------------------------------------------------------------------------------------
; Each paragraph's lines are read, and taken out, one at a time from pos + nout; the lines
; made go in at pos + nout, ahead of the ones still to read. "left" counts the lines of the
; range still to go.
do_range:
        sec
        lda last
        sbc first
        sta left
        lda last+1
        sbc first+1
        sta left+1
        inc left
        bne +
        inc left+1
+       lda first
        sta pos
        lda first+1
        sta pos+1
dr_loop:
        lda left
        ora left+1
        beq dr_end
        lda pos
        sta li
        lda pos+1
        sta li+1
        jsr read_li
        jsr is_blank
        bcc dr_para
        jsr dec_left
        inc pos
        bne dr_loop
        inc pos+1
        bra dr_loop
dr_para:
        jsr paragraph
        bcc dr_loop
dr_end:
        rts

dec_left:
        lda left
        bne +
        dec left+1
+       dec left
        rts

; the paragraph at pos. Carry set if memory ran out.
paragraph:
        lda #0
        sta nout
        sta nout+1
        sta nin
        sta olen
        sta replace
        lda #1
        sta firstout
pa_line:
        lda left
        ora left+1
        beq pa_done
        ; the next line to read: pos + nout
        clc
        lda pos
        adc nout
        sta li
        lda pos+1
        adc nout+1
        sta li+1
        jsr li_in_doc
        bcs pa_done
        jsr read_li
        jsr is_blank
        bcc +
        ; a blank line ends it
        bra pa_done
+       ; the indents: the first line's, and the second's for the rest
        jsr indent
        lda nin
        bne +
        stx ind1
        stx ind2
        inc nin
        jsr peek_ind2                   ; (the first line can wrap before the second is read)
+
        ; take the line out (but a document keeps one line: then the first made replaces it)
        ldy #PV_LINES - API_VARS
        jsr getword
        cpx #0
        bne pa_del
        cmp #1
        bne pa_del
        lda #1
        sta replace
        bra pa_words
pa_del:
        lda li
        ldx li+1
        jsr API_DELETE_LINE
pa_words:
        jsr dec_left
        jsr words
        bcc pa_line
        rts
pa_done:
        lda olen
        beq +
        jsr flush
        bcs ++
+       ; on past the lines made
        clc
        lda pos
        adc nout
        sta pos
        lda pos+1
        adc nout+1
        sta pos+1
        clc
+       rts

; ind2 = the indent of the line after li, if it's in the paragraph; then line li again
peek_ind2:
        lda left
        bne +
        lda left+1
        beq pk_r                        ; (left 1: this is the last)
+       lda left+1
        bne +
        lda left
        cmp #2
        bcc pk_r
+       lda li
        pha
        lda li+1
        pha
        inc li
        bne +
        inc li+1
+       jsr li_in_doc
        bcs pk_back
        jsr read_li
        jsr is_blank
        bcs pk_back
        jsr indent
        stx ind2
pk_back:
        pla
        sta li+1
        pla
        sta li
        jsr read_li
pk_r:   rts

; the words in lbuf (llen) -> output lines. Carry set if memory ran out.
words:
        ldx #0
wd_skip:
        cpx llen
        beq wd_end
        lda lbuf,x
        cmp #' '
        bne wd_word
        inx
        bra wd_skip
wd_word:
        stx wstart
-       inx
        cpx llen
        beq +
        lda lbuf,x
        cmp #' '
        bne -
+       stx wend
        jsr add_word
        bcs wd_r
        ldx wend
        bra wd_skip
wd_end: clc
wd_r:   rts

; the word lbuf[wstart..wend) onto the output line, or onto a new one if it won't fit
add_word:
        sec
        lda wend
        sbc wstart
        sta wlen
        lda olen
        beq aw_new
        ; olen + 1 + wlen <= width?
        clc
        lda olen
        adc wlen
        bcs aw_flush
        adc #1
        bcs aw_flush
        cmp width
        beq aw_space
        bcc aw_space
aw_flush:
        jsr flush
        bcc aw_new
        rts
aw_space:
        ldx olen
        lda #' '
        sta obuf,x
        inc olen
        bra aw_copy
aw_new:
        ; the indent first (none if it and the word wouldn't fit in a line)
        ldx ind2
        lda firstout
        beq +
        ldx ind1
+       txa
        clc
        adc wlen
        bcc +
        ldx #0
+       stx olen
        lda #' '
-       cpx #0
        beq aw_copy
        dex
        sta obuf,x
        bra -
aw_copy:
        ldy wstart
-       cpy wend
        beq +
        lda lbuf,y
        ldx olen
        sta obuf,x
        inc olen
        iny
        bra -
+       clc
        rts

; the output line -> the document at pos + nout. Carry set if there's no memory.
flush:
        ldy #PV_BUF - API_VARS
        jsr pv
        ldy #0
        lda olen
        sta (wq),y
-       cpy olen
        beq +
        lda obuf,y
        iny
        sta (wq),y
        bra -
+       clc
        lda pos
        adc nout
        sta li
        lda pos+1
        adc nout+1
        sta li+1
        lda replace
        beq +
        lda #0
        sta replace
        lda li
        ldx li+1
        jsr API_WRITE_LINE
        bra fl_made
+       lda li
        ldx li+1
        jsr API_INSERT_LINE
        bcc fl_made
        lda #<msg_mem
        ldx #>msg_mem
        jsr say
        sec
        rts
fl_made:
        inc nout
        bne +
        inc nout+1
+       lda #0
        sta olen
        sta firstout
        clc
        rts

;---------------------------------------------------------------------------------------
; lines
;---------------------------------------------------------------------------------------
read_first:
        lda first
        sta li
        lda first+1
        sta li+1
; line li -> lbuf, llen
read_li:
        lda li
        ldx li+1
        jsr API_READ_LINE
        ldy #PV_BUF - API_VARS
        jsr pv
        ldy #0
        lda (wq),y
        sta llen
-       cpy llen
        beq +
        iny
        lda (wq),y
        sta lbuf-1,y
        bra -
+       rts

; carry set if lbuf is empty or all spaces
is_blank:
        ldx #0
-       cpx llen
        beq +
        lda lbuf,x
        cmp #' '
        bne ++
        inx
        bra -
+       sec
        rts
+       clc
        rts

; X = how many spaces lbuf starts with (keeps A)
indent:
        ldx #0
-       cpx llen
        beq +
        ldy lbuf,x
        cpy #' '
        bne +
        inx
        bra -
+       rts

; carry set if li is past the last line
li_in_doc:
        ldy #PV_LINES - API_VARS
        jsr getword
        sta t0
        stx t1
        lda li+1
        cmp t1
        bne +
        lda li
        cmp t0
+       rts

;---------------------------------------------------------------------------------------
; the editor's variables
;---------------------------------------------------------------------------------------
pv:
        lda API_VARS,y
        sta wq
        lda API_VARS+1,y
        sta wq+1
        rts
; the word variable at PV offset Y -> A/X
getword:
        jsr pv
        ldy #1
        lda (wq),y
        tax
        dey
        lda (wq),y
        rts
say:
        ldy #0
        jmp API_MSGBOX

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        .virtual *
wbuf:           .fill 4
which:          .byte ?
width:          .word ?
t0:             .byte ?
t1:             .byte ?
first:          .word ?
last:           .word ?
li:             .word ?
pos:            .word ?
left:           .word ?
nout:           .word ?
nin:            .byte ?
ind1:           .byte ?
ind2:           .byte ?
firstout:       .byte ?
replace:        .byte ?
llen:           .byte ?
olen:           .byte ?
wstart:         .byte ?
wend:           .byte ?
wlen:           .byte ?
lbuf:           .fill 256
obuf:           .fill 256
        .endv
