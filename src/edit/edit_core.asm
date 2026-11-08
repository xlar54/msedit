;=======================================================================================
; edit/edit_core.asm - the editing operations: no drawing and no input here. Commands
; change the text and the cursor, and set bits in ed_rf to say what needs redrawing.
;=======================================================================================

ED_H            = 21                    ; text rows in the window
ED_W            = 78                    ; text columns

RF_ROW          = 1                     ; the current line changed
RF_TEXT         = 2                     ; the whole text area
RF_FRAME        = 4                     ; the frame and title too

ed_line:        .word 0                 ; cursor line (0-based)
ed_col:         .byte 0                 ; cursor column: may be past the end of the line
ed_top:         .word 0                 ; first line shown
ed_left:        .byte 0                 ; first column shown
ed_dirty:       .byte 0                 ; ed_buf differs from attic
ed_modified:    .byte 0                 ; the document differs from the file
ed_overtype:    .byte 0
ed_rf:          .byte RF_FRAME | RF_TEXT
ed_sel:         .byte 0                 ; 1 = a selection from the anchor to the cursor
ed_al:          .word 0                 ; anchor line
ed_ac:          .byte 0                 ; anchor column
s0l:            .word 0                 ; ed_sel_norm: start and end, in order
s0c:            .byte 0
s1l:            .word 0
s1c:            .byte 0
l_e_t:          .byte 0
l_e_t2:         .byte 0
l_e_i:          .word 0
l_e_n:          .word 0
ed_err:         .word 0                 ; message for ed_report, 0 = none

CMP16   .macro a, b                     ; flags as for an unsigned compare of a with b
        lda \a + 1
        cmp \b + 1
        bne +
        lda \a
        cmp \b
+
        .endmacro

; start again with an empty document
ed_new_doc:
        jsr buf_clear_doc
        lda #0
        sta ed_line
        sta ed_line+1
        sta ed_col
        sta ed_top
        sta ed_top+1
        sta ed_left
        sta ed_dirty
        sta ed_modified
        sta ed_sel
        sta ed_err
        sta ed_err+1
        sta hx_on
        lda #RF_FRAME | RF_TEXT
        sta ed_rf
        lda #0
        tax
        jmp buf_read

ed_flush:
        lda ed_dirty
        beq +
        lda #0
        sta ed_dirty
        lda ed_line
        ldx ed_line+1
        jmp buf_write
+       rts

; make A/X the current line
ed_set_line:
        pha
        phx
        jsr ed_flush
        plx
        pla
        sta ed_line
        stx ed_line+1
        jmp buf_read

;---------------------------------------------------------------------------------------
; selection
;---------------------------------------------------------------------------------------
; call before a cursor movement. A = 1 if it extends the selection.
ed_sel_prep:
        beq l_e_sp_clear
        lda ed_sel
        bne l_e_sp_end
        lda #1
        sta ed_sel
        lda ed_line
        sta ed_al
        lda ed_line+1
        sta ed_al+1
        lda ed_col
        sta ed_ac
l_e_sp_end:
        rts
l_e_sp_clear:
        lda ed_sel
        beq l_e_sp_end
ed_sel_clear:
        lda #0
        sta ed_sel
        lda #RF_TEXT
        tsb ed_rf
        rts

; s0.. and s1.. = the selection's ends in order. Carry set if it's empty.
ed_sel_norm:
        lda ed_sel
        bne +
        sec
        rts
+       #CMP16 ed_line, ed_al
        bcc l_e_sn_cfirst               ; cursor line < anchor line
        bne l_e_sn_afirst
        lda ed_col
        cmp ed_ac
        bcc l_e_sn_cfirst
        bne l_e_sn_afirst
        sec                             ; the same place
        rts
l_e_sn_afirst:
        lda ed_al
        sta s0l
        lda ed_al+1
        sta s0l+1
        lda ed_ac
        sta s0c
        lda ed_line
        sta s1l
        lda ed_line+1
        sta s1l+1
        lda ed_col
        sta s1c
        clc
        rts
l_e_sn_cfirst:
        lda ed_line
        sta s0l
        lda ed_line+1
        sta s0l+1
        lda ed_col
        sta s0c
        lda ed_al
        sta s1l
        lda ed_al+1
        sta s1l+1
        lda ed_ac
        sta s1c
        clc
        rts

;---------------------------------------------------------------------------------------
; moving the cursor
;---------------------------------------------------------------------------------------
ed_up:
        lda ed_line
        ora ed_line+1
        beq +
        sec
        lda ed_line
        sbc #1
        pha
        lda ed_line+1
        sbc #0
        tax
        pla
        jmp ed_set_line
+       rts
ed_down:
        clc
        lda ed_line
        adc #1
        sta l_e_i
        lda ed_line+1
        adc #0
        sta l_e_i+1
        #CMP16 l_e_i, buf_lines
        bcs +
        lda l_e_i
        ldx l_e_i+1
        jmp ed_set_line
+       rts
ed_left_key:
        lda ed_col
        beq +
        dec ed_col
+       rts
ed_right:
        lda ed_col
        cmp #BUF_MAX_LINE
        bcs +
        inc ed_col
+       rts
; first non-space column, or 0 if the line is blank: A
ed_indent:
        ldx #0
-       cpx ed_buf
        beq l_e_ind0
        lda ed_buf+1,x
        cmp #32
        bne +
        inx
        bne -
l_e_ind0:
        ldx #0
+       txa
        rts
; the first press goes to the indent, the next to column 0
ed_home:
        jsr ed_indent
        cmp ed_col
        bne +
        lda #0
+       sta ed_col
        rts
ed_line_start:
        lda #0
        sta ed_col
        rts
ed_end:
        lda ed_buf
        sta ed_col
        rts
ed_bof:
        lda #0
        sta ed_col
        tax
        jmp ed_set_line
ed_eof:
        sec
        lda buf_lines
        sbc #1
        pha
        lda buf_lines+1
        sbc #0
        tax
        pla
        jsr ed_set_line
        lda ed_buf
        sta ed_col
        rts
ed_win_top:
        lda ed_top
        ldx ed_top+1
        jmp ed_set_line
ed_win_bottom:
        clc
        lda ed_top
        adc #ED_H - 1
        sta l_e_i
        lda ed_top+1
        adc #0
        sta l_e_i+1
        jmp l_e_goto_clamped

; A/X = line number, limited to the last line
ed_goto_clamped:
        sta l_e_i
        stx l_e_i+1
l_e_goto_clamped:
        #CMP16 l_e_i, buf_lines
        bcc +
        sec
        lda buf_lines
        sbc #1
        sta l_e_i
        lda buf_lines+1
        sbc #0
        sta l_e_i+1
+       lda l_e_i
        ldx l_e_i+1
        jmp ed_set_line

; move A lines up, and the view with them
ed_page_up:
        lda #ED_H - 1
ed_lines_up:
        sta l_e_t
        sec
        lda ed_top
        sbc l_e_t
        sta ed_top
        lda ed_top+1
        sbc #0
        sta ed_top+1
        bcs +
        lda #0
        sta ed_top
        sta ed_top+1
+       sec
        lda ed_line
        sbc l_e_t
        sta l_e_i
        lda ed_line+1
        sbc #0
        sta l_e_i+1
        bcs +
        lda #0
        sta l_e_i
        sta l_e_i+1
+       lda #RF_TEXT
        tsb ed_rf
        lda l_e_i
        ldx l_e_i+1
        jmp ed_set_line
ed_page_down:
        lda #ED_H - 1
ed_lines_down:
        sta l_e_t
        clc
        adc ed_top
        sta l_e_i
        lda ed_top+1
        adc #0
        sta l_e_i+1
        #CMP16 l_e_i, buf_lines         ; don't scroll past the last line
        bcs +
        lda l_e_i
        sta ed_top
        lda l_e_i+1
        sta ed_top+1
+       clc
        lda ed_line
        adc l_e_t
        sta l_e_i
        lda ed_line+1
        adc #0
        sta l_e_i+1
        lda #RF_TEXT
        tsb ed_rf
        jmp l_e_goto_clamped

; scroll the view one line, keeping the cursor inside it
ed_scroll_up:
        lda ed_top
        ora ed_top+1
        beq l_e_su_end
        lda ed_top
        bne +
        dec ed_top+1
+       dec ed_top
        lda #RF_TEXT
        tsb ed_rf
        ; below the window now?
        clc
        lda ed_top
        adc #ED_H
        sta l_e_i
        lda ed_top+1
        adc #0
        sta l_e_i+1
        #CMP16 ed_line, l_e_i
        bcc l_e_su_end
        sec
        lda l_e_i
        sbc #1
        pha
        lda l_e_i+1
        sbc #0
        tax
        pla
        jmp ed_set_line
l_e_su_end:
        rts
ed_scroll_down:
        clc
        lda ed_top
        adc #1
        sta l_e_i
        lda ed_top+1
        adc #0
        sta l_e_i+1
        #CMP16 l_e_i, buf_lines
        bcs l_e_su_end
        lda l_e_i
        sta ed_top
        lda l_e_i+1
        sta ed_top+1
        lda #RF_TEXT
        tsb ed_rf
        #CMP16 ed_line, ed_top
        bcs l_e_su_end
        lda ed_top
        ldx ed_top+1
        jmp ed_set_line

ed_win_left:
        sec
        lda ed_left
        sbc #ED_W
        bcs +
        lda #0
+       sta ed_left
        lda ed_col
        sec
        sbc #ED_W
        bcs +
        lda #0
+       sta ed_col
        lda #RF_TEXT
        tsb ed_rf
        rts
ed_win_right:
        clc
        lda ed_left
        adc #ED_W
        bcc +
        lda #255 - ED_W
+       cmp #255 - ED_W
        bcc +
        lda #255 - ED_W
+       sta ed_left
        clc
        lda ed_col
        adc #ED_W
        bcc +
        lda #BUF_MAX_LINE
+       sta ed_col
        lda #RF_TEXT
        tsb ed_rf
        rts

; A = a character: carry set if it's part of a word
ed_is_word:
        cmp #'0'
        bcc l_e_w_no
        cmp #'9' + 1
        bcc l_e_w_yes
        cmp #'A'
        bcc l_e_w_no
        cmp #'Z' + 1
        bcc l_e_w_yes
        cmp #'_'
        beq l_e_w_yes
        cmp #'a'
        bcc l_e_w_no
        cmp #'z' + 1
        bcc l_e_w_yes
        cmp #$80
        bcs l_e_w_yes
l_e_w_no:
        clc
        rts
l_e_w_yes:
        sec
        rts

; A = the character at column X of ed_buf, carry clear past the end
ed_char_at:
        cpx ed_buf
        bcs l_e_w_no
        lda ed_buf+1,x
        sec
        rts

ed_word_left:
        ; at the line's start: the end of the previous one
        lda ed_col
        bne l_e_wl_in
        lda ed_line
        ora ed_line+1
        beq l_e_wl_end
        jsr ed_up
        lda ed_buf
        sta ed_col
        rts
l_e_wl_in:
        ; past the end: come back to it first
        lda ed_col
        cmp ed_buf
        bcc +
        lda ed_buf
        sta ed_col
+       ldx ed_col
-       cpx #0
        beq l_e_wl_set
        dex
        lda ed_buf+1,x
        jsr ed_is_word
        bcc -
-       cpx #0
        beq l_e_wl_set
        lda ed_buf,x                    ; the character before X
        jsr ed_is_word
        bcc l_e_wl_set
        dex
        bra -
l_e_wl_set:
        stx ed_col
l_e_wl_end:
        rts

ed_word_right:
        lda ed_col
        cmp ed_buf
        bcc l_e_wr_in
        ; at or past the end: the next line's first word
        clc
        lda ed_line
        adc #1
        sta l_e_i
        lda ed_line+1
        adc #0
        sta l_e_i+1
        #CMP16 l_e_i, buf_lines
        bcs l_e_wl_end
        jsr ed_down
        jsr ed_indent
        sta ed_col
        rts
l_e_wr_in:
        ldx ed_col
-       jsr ed_char_at
        bcc l_e_wr_set
        jsr ed_is_word
        bcc +
        inx
        bra -
+
-       jsr ed_char_at
        bcc l_e_wr_set
        jsr ed_is_word
        bcs l_e_wr_set
        inx
        bra -
l_e_wr_set:
        stx ed_col
        rts

; select the whole document, with the cursor at its end
ed_select_all:
        lda #0
        sta ed_al
        sta ed_al+1
        sta ed_ac
        jsr ed_eof
        lda #1
        sta ed_sel
        lda #RF_TEXT
        tsb ed_rf
        rts

; select the word under the cursor
ed_select_word:
        ldx ed_col
        jsr ed_char_at
        bcc l_e_sw_end
        jsr ed_is_word
        bcc l_e_sw_end
-       cpx #0
        beq +
        lda ed_buf,x
        jsr ed_is_word
        bcc +
        dex
        bra -
+       stx ed_ac
-       jsr ed_char_at
        bcc +
        jsr ed_is_word
        bcc +
        inx
        bra -
+       stx ed_col
        lda ed_line
        sta ed_al
        lda ed_line+1
        sta ed_al+1
        lda #1
        sta ed_sel
        lda #RF_TEXT
        tsb ed_rf
l_e_sw_end:
        rts

;---------------------------------------------------------------------------------------
; typing
;---------------------------------------------------------------------------------------
; spaces up to the cursor, if it is past the end of the line
ed_pad:
-       lda ed_buf
        cmp ed_col
        bcs +
        tax
        lda #32
        sta ed_buf+1,x
        inc ed_buf
        bra -
+       rts

ed_changed:
        lda #1
        sta ed_dirty
        sta ed_modified
        lda #RF_ROW
        tsb ed_rf
        rts

; A = a character for the cursor position
ed_type:
        sta l_e_t2
        lda ed_sel
        beq +
        jsr ed_sel_delete
        bcs l_e_ty_end
+       lda ed_col
        cmp #BUF_MAX_LINE
        bcs l_e_ty_end
        jsr ed_pad
        lda ed_overtype
        beq l_e_ty_ins
        lda ed_col
        cmp ed_buf
        bcc l_e_ty_put                  ; replaces a character
l_e_ty_ins:
        lda ed_buf
        cmp #BUF_MAX_LINE
        bcs l_e_ty_end                  ; the line is full
        ; open a gap at the cursor
        ldx ed_buf
-       cpx ed_col
        beq +
        lda ed_buf,x
        sta ed_buf+1,x
        dex
        bra -
+       inc ed_buf
l_e_ty_put:
        ldx ed_col
        lda l_e_t2
        sta ed_buf+1,x
        inc ed_col
        jmp ed_changed
l_e_ty_end:
        rts

; TAB: spaces to the next tab stop
ed_tab:
        lda ed_sel
        beq +
        jmp ed_indent_block
+       ; spaces to add = tabs - col mod tabs
        lda ed_col
-       cmp ed_tabs
        bcc +
        sec
        sbc ed_tabs
        bra -
+       sta l_e_t
        sec
        lda ed_tabs
        sbc l_e_t
        sta l_e_tabn
-       lda #32
        jsr ed_type
        dec l_e_tabn
        bne -
        rts
l_e_tabn:       .byte 0

; remove column X of ed_buf
l_e_remove:
-       cpx ed_buf
        beq +
        lda ed_buf+2,x
        sta ed_buf+1,x
        inx
        bne -
+       dec ed_buf
        rts

ed_backspace:
        lda ed_sel
        beq +
        jmp ed_sel_delete
+       lda ed_col
        beq l_e_bs_join
        cmp ed_buf
        beq +
        bcs l_e_bs_past
+       dec ed_col
        ldx ed_col
        jsr l_e_remove
        jmp ed_changed
l_e_bs_past:
        dec ed_col                      ; just coming back through the space after the line
        rts
l_e_bs_join:
        lda ed_line
        ora ed_line+1
        beq l_e_bs_end
        jsr ed_up
        lda ed_buf
        sta ed_col
        jmp ed_join_next
l_e_bs_end:
        rts

ed_delete:
        lda ed_sel
        beq +
        jmp ed_sel_delete
+       lda ed_col
        cmp ed_buf
        bcs ed_join_next_pad
        tax
        jsr l_e_remove
        jmp ed_changed

ed_join_next_pad:
        jsr ed_pad
; join the next line onto this one
ed_join_next:
        clc
        lda ed_line
        adc #1
        sta l_e_i
        lda ed_line+1
        adc #0
        sta l_e_i+1
        #CMP16 l_e_i, buf_lines
        bcc +
        rts
+       jsr ed_flush
        ; next line -> ed_tmp
        lda l_e_i
        ldx l_e_i+1
        jsr l_e_read_tmp
        ; room?
        clc
        lda ed_buf
        adc ed_tmp
        bcc +
        lda #<msg_too_long
        sta ed_err
        lda #>msg_too_long
        sta ed_err+1
        rts
+       jsr l_e_append_tmp
        ; remove the next line
        clc
        lda ed_line
        adc #1
        sta l_e_i
        lda ed_line+1
        adc #0
        sta l_e_i+1
        lda #1
        sta l_buf_n
        lda #0
        sta l_buf_n+1
        lda l_e_i
        ldx l_e_i+1
        jsr buf_free_lines
        lda #1
        sta l_buf_n
        lda #0
        sta l_buf_n+1
        lda l_e_i
        ldx l_e_i+1
        jsr buf_remove
        lda #RF_TEXT
        tsb ed_rf
        jmp ed_changed

; line A/X -> ed_tmp. ed_buf is kept.
l_e_read_tmp:
        jsr buf_slot
; slot A/X -> ed_tmp
l_e_read_tmp_slot:
        sta ptr1+1
        stx ptr1+2
        lda #0
        sta ptr1
        lda #8
        sta ptr1+3
        lda #<ed_tmp
        sta ptr2
        lda #>ed_tmp
        sta ptr2+1
        lda #0
        sta ptr2+2
        sta ptr2+3
        sta tmp5
        lda #1
        sta tmp5+1
        jmp dma_copy_far

; ed_buf += ed_tmp (the caller has checked it fits)
l_e_append_tmp:
        ldy #0
        ldx ed_buf
-       cpy ed_tmp
        beq +
        lda ed_tmp+1,y
        sta ed_buf+1,x
        iny
        inx
        bra -
+       stx ed_buf
        rts

ed_enter:
        lda ed_sel
        beq +
        jsr ed_sel_delete
        bcc +
        rts
+       jsr ed_indent
        cmp ed_col
        bcc +
        lda ed_col                      ; never more than up to the cursor
+       sta l_e_indent
        lda #1
        sta l_e_cursor_follow
        jmp l_e_split
l_e_indent:     .byte 0
l_e_cursor_follow: .byte 0

; CTRL+N: a line break after the cursor, which stays where it is
ed_open_line:
        lda #0
        sta l_e_indent
        sta l_e_cursor_follow
; break the line at the cursor. The new line starts with l_e_indent spaces.
l_e_split:
        jsr buf_alloc
        bcc +
        lda #<msg_out_of_mem
        sta ed_err
        lda #>msg_out_of_mem
        sta ed_err+1
        rts
+       sta l_ins_slot
        stx l_ins_slot+1
        ; the tail -> ed_tmp
        lda #0
        sta ed_tmp
        ldx ed_col
        cpx ed_buf
        bcs l_e_sp_notail
        ldy #0
-       cpx ed_buf
        beq +
        lda ed_buf+1,x
        sta ed_tmp+1,y
        inx
        iny
        bra -
+       sty ed_tmp
        lda ed_col
        sta ed_buf                      ; this line ends at the cursor
l_e_sp_notail:
        lda #1
        sta ed_dirty
        jsr ed_flush
        ; the new line: indent + tail
        ldx #0
-       cpx l_e_indent
        beq +
        lda #32
        sta ed_buf+1,x
        inx
        bra -
+       stx ed_buf
        clc
        txa
        adc ed_tmp
        bcc +
        lda #BUF_MAX_LINE               ; (indent + a full tail: drop the indent)
        ldx #0
        stx ed_buf
+       jsr l_e_append_tmp
        lda l_ins_slot
        ldx l_ins_slot+1
        jsr buf_write_slot
        clc
        lda ed_line
        adc #1
        pha
        lda ed_line+1
        adc #0
        tax
        pla
        jsr buf_insert
        lda #1
        sta ed_modified
        lda #RF_TEXT
        tsb ed_rf
        lda l_e_cursor_follow
        beq l_e_sp_stay
        lda l_e_indent
        sta ed_col
        clc
        lda ed_line
        adc #1
        sta ed_line
        lda ed_line+1
        adc #0
        sta ed_line+1
        rts                             ; ed_buf already holds the new line
l_e_sp_stay:
        lda ed_line
        ldx ed_line+1
        jmp buf_read

; CTRL+T: delete from the cursor to the end of the word
ed_del_word:
-       ldx ed_col
        jsr ed_char_at
        bcc +
        jsr ed_is_word
        bcc +
        ldx ed_col
        jsr l_e_remove
        bra -
+       jsr ed_changed
-       ldx ed_col
        jsr ed_char_at
        bcc +
        cmp #32
        bne +
        ldx ed_col
        jsr l_e_remove
        bra -
+       rts

; CTRL+Y: cut the whole line, with its line break
ed_cut_line:
        lda #0
        sta ed_col
        lda ed_line
        sta ed_al
        lda ed_line+1
        sta ed_al+1
        lda #0
        sta ed_ac
        lda #1
        sta ed_sel
        clc
        lda ed_line
        adc #1
        sta l_e_i
        lda ed_line+1
        adc #0
        sta l_e_i+1
        #CMP16 l_e_i, buf_lines
        bcs l_e_cl_last
        lda l_e_i
        ldx l_e_i+1
        jsr ed_set_line
        jmp ed_cut
l_e_cl_last:
        ; the last line: to its end
        lda ed_buf
        sta ed_col
        jmp ed_cut

; CTRL+Q,Y: cut to the end of the line
ed_cut_eol:
        lda ed_col
        cmp ed_buf
        bcc +
        rts
+       sta ed_ac
        lda ed_line
        sta ed_al
        lda ed_line+1
        sta ed_al+1
        lda #1
        sta ed_sel
        lda ed_buf
        sta ed_col
        jmp ed_cut

; TAB and SHIFT+TAB with a selection: every line it touches
ed_indent_block:
        lda #1
        bra l_e_block
ed_unindent_block:
        lda #0
l_e_block:
        sta l_e_blk_in
        jsr ed_sel_norm
        bcc +
        rts
+       jsr ed_flush
        lda s0l
        sta l_e_blk_l
        lda s0l+1
        sta l_e_blk_l+1
        ; a selection ending at column 0 doesn't touch that last line
        lda s1c
        bne +
        lda s1l
        bne l_e_blk_dec
        dec s1l+1
l_e_blk_dec:
        dec s1l
+
l_e_blk_loop:
        #CMP16 s1l, l_e_blk_l
        bcc l_e_blk_done
        lda l_e_blk_l
        ldx l_e_blk_l+1
        jsr buf_read
        lda l_e_blk_in
        beq l_e_blk_out
        ; add up to a tab stop of spaces at the start
        clc
        lda ed_buf
        adc ed_tabs
        bcs l_e_blk_next
        ldy ed_tabs
        ldx ed_buf
-       cpx #0
        beq +
        lda ed_buf,x
        phx
        pha
        txa
        clc
        adc ed_tabs
        tax
        pla
        sta ed_buf,x
        plx
        dex
        bra -
+       ldx #0
-       lda #32
        sta ed_buf+1,x
        inx
        cpx ed_tabs
        bne -
        clc
        lda ed_buf
        adc ed_tabs
        sta ed_buf
        bra l_e_blk_store
l_e_blk_out:
        ldy ed_tabs
-       lda ed_buf
        beq l_e_blk_store
        lda ed_buf+1
        cmp #32
        bne l_e_blk_store
        ldx #0
        phy
        jsr l_e_remove
        ply
        dey
        bne -
l_e_blk_store:
        lda l_e_blk_l
        ldx l_e_blk_l+1
        jsr buf_write
l_e_blk_next:
        inc l_e_blk_l
        bne l_e_blk_loop
        inc l_e_blk_l+1
        bra l_e_blk_loop
l_e_blk_done:
        lda #1
        sta ed_modified
        lda #RF_TEXT
        tsb ed_rf
        lda ed_line
        ldx ed_line+1
        jmp buf_read
l_e_blk_in:     .byte 0
l_e_blk_l:      .word 0

;---------------------------------------------------------------------------------------
; selection and clipboard
;---------------------------------------------------------------------------------------
; delete the selection. Carry set if it couldn't be done (the joined line is too long).
ed_sel_delete:
        jsr ed_sel_norm
        bcc +
        lda #0
        sta ed_sel
        clc
        rts
+       jsr ed_flush
        lda ed_col
        sta l_e_svcol
        ; the last line -> ed_tmp, its part after the selection
        lda s1l
        ldx s1l+1
        jsr l_e_read_tmp
        ; the first line -> ed_buf
        lda s0l
        ldx s0l+1
        jsr buf_read
        ; head: padded or cut to s0c
        lda s0c
        sta ed_col
        jsr ed_pad
        lda s0c
        sta ed_buf
        ; tail length = len - s1c
        sec
        lda ed_tmp
        sbc s1c
        bcs +
        lda #0
+       sta l_e_t
        clc
        adc ed_buf
        bcc l_e_sd_fits
        lda #<msg_too_long
        sta ed_err
        lda #>msg_too_long
        sta ed_err+1
        lda l_e_svcol
        sta ed_col
        lda ed_line                     ; put back the line the cursor is on
        ldx ed_line+1
        jsr buf_read
        sec
        rts
l_e_svcol:      .byte 0
l_e_sd_fits:
        ; append the tail
        ldy s1c
        ldx ed_buf
-       cpy ed_tmp
        bcs +
        lda ed_tmp+1,y
        sta ed_buf+1,x
        iny
        inx
        bra -
+       stx ed_buf
        ; remove lines s0l + 1 .. s1l
        sec
        lda s1l
        sbc s0l
        sta l_buf_n
        lda s1l+1
        sbc s0l+1
        sta l_buf_n+1
        ora l_buf_n
        beq l_e_sd_same
        clc
        lda s0l
        adc #1
        sta l_e_i
        lda s0l+1
        adc #0
        sta l_e_i+1
        lda l_e_i
        ldx l_e_i+1
        jsr buf_free_lines
        lda l_e_i
        ldx l_e_i+1
        jsr buf_remove
l_e_sd_same:
        lda s0l
        sta ed_line
        lda s0l+1
        sta ed_line+1
        lda s0c
        sta ed_col
        lda #0
        sta ed_sel
        lda #RF_TEXT
        tsb ed_rf
        jsr ed_changed
        clc
        rts

clip_clear:
        lda clip_lines
        ora clip_lines+1
        beq l_e_cc_end
        lda #0
        sta l_e_i
        sta l_e_i+1
l_e_cc:
        lda l_e_i
        ldx l_e_i+1
        ldy #BUF_T_CLIP
        jsr buf_get
        jsr buf_free
        inc l_e_i
        bne +
        inc l_e_i+1
+       #CMP16 l_e_i, clip_lines
        bcc l_e_cc
        lda #0
        sta clip_lines
        sta clip_lines+1
l_e_cc_end:
        rts

; copy the selection to the clipboard. Carry set if there isn't room.
ed_copy:
        jsr ed_sel_norm
        bcc +
        rts                             ; (carry set: nothing to copy)
+       jsr ed_flush
        jsr clip_clear
        lda doc_pet
        sta clip_pet
        ; lines = s1l - s0l + 1
        sec
        lda s1l
        sbc s0l
        sta l_buf_n
        lda s1l+1
        sbc s0l+1
        sta l_buf_n+1
        inc l_buf_n
        bne +
        inc l_buf_n+1
+       jsr buf_room_n
        bcc +
        jmp l_e_oom
+       lda s0l
        sta l_e_cpl
        lda s0l+1
        sta l_e_cpl+1
l_e_cp_loop:
        lda l_e_cpl
        ldx l_e_cpl+1
        jsr buf_read
        ; from = s0c on the first line, to = s1c on the last
        lda #0
        sta l_e_t
        #CMP16 l_e_cpl, s0l
        bne +
        lda s0c
        sta l_e_t
+       lda ed_buf
        sta l_e_t2
        #CMP16 l_e_cpl, s1l
        bne +
        lda s1c
        cmp ed_buf
        bcs +
        sta l_e_t2
+       ; ed_buf[from..to] -> ed_buf[0..]
        ldy #0
        ldx l_e_t
-       cpx l_e_t2
        bcs +
        lda ed_buf+1,x
        sta ed_buf+1,y
        inx
        iny
        bra -
+       sty ed_buf
        jsr buf_alloc
        sta l_buf_w
        stx l_buf_w+1
        jsr buf_write_slot
        ; (buf_write_slot used ptr1/ptr2, not l_buf_w)
        lda clip_lines
        ldx clip_lines+1
        ldy #BUF_T_CLIP
        jsr buf_put
        inc clip_lines
        bne +
        inc clip_lines+1
+       inc l_e_cpl
        bne +
        inc l_e_cpl+1
+       #CMP16 s1l, l_e_cpl
        bcs l_e_cp_loop
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        clc
        rts
l_e_cpl:        .word 0

l_e_oom:
        lda #<msg_out_of_mem
        sta ed_err
        lda #>msg_out_of_mem
        sta ed_err+1
        sec
        rts

ed_cut:
        jsr ed_copy
        bcs +
        jmp ed_sel_delete
+       rts

; Insert the clipboard at the cursor, replacing any selection. A line holds 255 characters, so
; rather than lose anything:
;   - if the text before the cursor and the first piece won't fit together, the piece starts a
;     new line;
;   - if the last piece and the text after the cursor won't fit together, that text moves to a
;     line of its own.
; The only refusal is running out of attic memory, and that comes before anything changes.
ed_paste:
        lda clip_lines
        ora clip_lines+1
        bne +
        rts
+       jsr ed_flush
        ; enough slots even for the worst case: every piece, two splits and a split selection
        clc
        lda clip_lines
        adc #3
        sta l_buf_n
        lda clip_lines+1
        adc #0
        sta l_buf_n+1
        jsr buf_room_n
        bcc +
        jmp l_e_oom
+       lda #0
        sta ed_conv_lost
        jsr l_e_paste_sel
        jsr ed_pad
        lda #0
        sta ed_dirty
        ; the text after the cursor -> ed_tail, and this line ends at the cursor
        ldx ed_col
        ldy #0
-       cpx ed_buf
        bcs +
        lda ed_buf+1,x
        sta ed_tail+1,y
        inx
        iny
        bra -
+       sty ed_tail
        lda ed_col
        sta ed_buf
        ; does the first piece need its own line?
        lda #0
        sta l_e_split1
        sta l_e_split2
        tax
        jsr l_e_clip_len
        clc
        adc ed_buf
        bcc +
        inc l_e_split1
+       ; does the text after the cursor? It follows the last piece, on that piece's line
        sec
        lda clip_lines
        sbc #1
        sta l_e_n
        lda clip_lines+1
        sbc #0
        sta l_e_n+1
        lda l_e_n
        ldx l_e_n+1
        jsr l_e_clip_len
        ldx l_e_n                       ; one piece, not split off: the head is on it too
        bne l_e_pa_nohead
        ldx l_e_n+1
        bne l_e_pa_nohead
        ldx l_e_split1
        bne l_e_pa_nohead
        clc
        adc ed_buf                      ; (can't carry: checked above)
l_e_pa_nohead:
        clc
        adc ed_tail
        bcc +
        inc l_e_split2
+       ; open up the line table
        clc
        lda l_e_n
        adc l_e_split1
        sta l_buf_n
        lda l_e_n+1
        adc #0
        sta l_buf_n+1
        clc
        lda l_buf_n
        adc l_e_split2
        sta l_buf_n
        lda l_buf_n+1
        adc #0
        sta l_buf_n+1
        ora l_buf_n
        beq +
        clc
        lda ed_line
        adc #1
        pha
        lda ed_line+1
        adc #0
        tax
        pla
        jsr buf_open_gap
+       lda ed_line
        sta l_e_dest
        lda ed_line+1
        sta l_e_dest+1
        ; the first piece
        lda l_e_split1
        beq +
        jsr l_e_commit
        lda #0
        sta ed_buf
+       lda #0
        tax
        ldy #BUF_T_CLIP
        jsr buf_get
        jsr l_e_read_tmp_slot
        lda #<ed_tmp
        ldx #>ed_tmp
        jsr ed_clip_convert
        jsr l_e_append_tmp
        ; the others
        lda #1
        sta l_e_i
        lda #0
        sta l_e_i+1
l_e_pm_loop:
        #CMP16 l_e_i, clip_lines
        bcs l_e_pm_done
        jsr l_e_commit
        lda l_e_i
        ldx l_e_i+1
        ldy #BUF_T_CLIP
        jsr buf_get
        jsr buf_read_slot
        lda #<ed_buf
        ldx #>ed_buf
        jsr ed_clip_convert
        inc l_e_i
        bne l_e_pm_loop
        inc l_e_i+1
        bra l_e_pm_loop
l_e_pm_done:
        ; the cursor goes straight after the pasted text
        lda l_e_dest
        sta l_e_at
        lda l_e_dest+1
        sta l_e_at+1
        lda ed_buf
        sta ed_col
        ; then the text that followed it
        lda l_e_split2
        beq +
        jsr l_e_commit
        lda #0
        sta ed_buf
+       ldy #0
        ldx ed_buf
-       cpy ed_tail
        beq +
        lda ed_tail+1,y
        sta ed_buf+1,x
        iny
        inx
        bra -
+       stx ed_buf
        jsr l_e_commit
        ; back to the line the cursor ends on
        lda l_e_at
        sta ed_line
        lda l_e_at+1
        sta ed_line+1
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        lda #1
        sta ed_modified
        lda #RF_TEXT
        tsb ed_rf
        jmp ed_clip_report
l_e_at:         .word 0                 ; the line the cursor ends on
l_e_dest:       .word 0                 ; the line ed_buf is for
l_e_first:      .word 0
l_e_split1:     .byte 0
l_e_split2:     .byte 0

; ed_buf -> line l_e_dest, then move on to the next. The first is the line the paste began on,
; which has a slot; the others are in the gap and get new ones (ed_paste checked there's room).
l_e_commit:
        #CMP16 l_e_dest, ed_line
        bne l_e_cm_new
        lda l_e_dest
        ldx l_e_dest+1
        jsr buf_write
        bra l_e_cm_next
l_e_cm_new:
        jsr buf_alloc
        sta l_e_first
        stx l_e_first+1
        jsr buf_write_slot
        lda l_e_first
        sta l_buf_w
        lda l_e_first+1
        sta l_buf_w+1
        lda l_e_dest
        ldx l_e_dest+1
        ldy #BUF_T_LINES
        jsr buf_put
l_e_cm_next:
        inc l_e_dest
        bne +
        inc l_e_dest+1
+       rts

; A/X = a clipboard line: A = its length
l_e_clip_len:
        ldy #BUF_T_CLIP
        jsr buf_get
        jsr buf_slotptr
        ldz #0
        lda [ed_lp],z
        rts

; Remove the selection, if any, for a paste. Deleting joins the text on either side; if that
; wouldn't fit, a line break goes in at the selection's end first, so that the text after it
; keeps a line of its own.
l_e_paste_sel:
        jsr ed_sel_norm
        bcc +
        lda #0
        sta ed_sel
        rts
+       lda s1l
        ldx s1l+1
        jsr buf_slot
        jsr buf_slotptr
        ldz #0
        lda [ed_lp],z
        sec
        sbc s1c
        bcc l_e_ps_delete               ; (the selection ends past the end of the line)
        clc
        adc s0c
        bcc l_e_ps_delete
        ; break the line at the selection's end
        lda s1l
        ldx s1l+1
        jsr ed_set_line
        lda s1c
        sta ed_col
        jsr ed_open_line
        ; the selection still ends here, now the end of its line, so nothing joins the tail
        lda s0l
        sta ed_al
        lda s0l+1
        sta ed_al+1
        lda s0c
        sta ed_ac
l_e_ps_delete:
        jmp ed_sel_delete

l_e_too_long_c:
        jsr l_e_too_long
        sec
        rts
l_e_too_long:
        lda #<msg_too_long
        sta ed_err
        lda #>msg_too_long
        sta ed_err+1
        rts

;---------------------------------------------------------------------------------------
; find
;---------------------------------------------------------------------------------------
        .section bss
ed_find:        .fill 128               ; what to find
        .send
        .section bss
ed_repl:        .fill 128               ; what to change it to
        .send
ed_find_case:   .byte 0                 ; 1 = match upper and lower case exactly
ed_find_word:   .byte 0                 ; 1 = whole words only
        .section bss
l_f_up:         .fill 128               ; the text being compared
        .send
l_f_len:        .byte 0
l_f_line:       .word 0
l_f_col:        .byte 0
l_f_left:       .word 0                 ; lines still to look at
l_f_wrap:       .byte 1
l_f_cmp:        .byte 0

; A = a byte of the document, as compared: both cases the same, unless case matters
l_f_fold:
        ldx ed_find_case
        bne l_f_fold_end
        ldx doc_pet
        bne l_f_fold_pet
        cmp #'a'
        bcc l_f_fold_end
        cmp #'z' + 1
        bcs l_f_fold_end
        and #$DF
l_f_fold_end:
        rts
l_f_fold_pet:
        cmp #$C1
        bcc l_f_fold_end
        cmp #$DB
        bcs l_f_fold_end
        and #$7F
        rts

; search from l_f_line, l_f_col. Carry clear = found: selected, the cursor at its start.
; l_f_wrap = 1: go round through the top of the document.
ed_find_run:
        jsr ed_flush
        ; prepare the text
        ldy #0
-       lda ed_find,y
        beq +
        jsr ed_typed_byte               ; (what's typed in a dialog is ASCII)
        jsr l_f_fold
        sta l_f_up,y
        iny
        bpl -
+       sty l_f_len
        cpy #0
        bne +
        sec
        rts
+       lda buf_lines
        sta l_f_left
        lda buf_lines+1
        sta l_f_left+1
        inc l_f_left
        bne l_f_line_loop
        inc l_f_left+1
l_f_line_loop:
        lda l_f_line
        ldx l_f_line+1
        jsr buf_slot
        jsr buf_slotptr
        ; length
        ldz #0
        lda [ed_lp],z
        sta l_f_linelen
l_f_col_loop:
        ; does the text fit from this column?
        clc
        lda l_f_col
        adc l_f_len
        bcs l_f_next_line
        cmp l_f_linelen
        beq +
        bcs l_f_next_line
+       ; compare
        ldy #0
        lda l_f_col
        inc a
        taz
-       lda [ed_lp],z
        jsr l_f_fold
        cmp l_f_up,y
        bne l_f_no
        inz
        iny
        cpy l_f_len
        bne -
        lda ed_find_word
        beq l_f_found
        ; whole word: what follows
        tza
        dec a
        cmp l_f_linelen
        bcs +
        lda [ed_lp],z
        jsr ed_is_word
        bcs l_f_no
+       ; and what comes before
        lda l_f_col
        beq l_f_found
        taz
        lda [ed_lp],z
        jsr ed_is_word
        bcc l_f_found
l_f_no:
        inc l_f_col
        bne l_f_col_loop
l_f_next_line:
        lda #0
        sta l_f_col
        lda l_f_left
        bne +
        dec l_f_left+1
+       dec l_f_left
        lda l_f_left
        ora l_f_left+1
        beq l_f_notfound
        inc l_f_line
        bne +
        inc l_f_line+1
+       #CMP16 l_f_line, buf_lines
        bcc l_f_line_loop
        lda l_f_wrap
        beq l_f_notfound
        lda #0
        sta l_f_line
        sta l_f_line+1
        jmp l_f_line_loop
l_f_notfound:
        ldz #0
        lda ed_line                     ; the cursor line again, untouched
        ldx ed_line+1
        jsr buf_read
        sec
        rts
l_f_found:
        ldz #0
        lda l_f_line
        ldx l_f_line+1
        jsr ed_set_line_clean
        lda l_f_col
        sta ed_col
        clc
        adc l_f_len
        sta ed_ac
        lda l_f_line
        sta ed_al
        lda l_f_line+1
        sta ed_al+1
        lda #1
        sta ed_sel
        lda #RF_TEXT
        tsb ed_rf
        clc
        rts
l_f_linelen:    .byte 0

; A/X = line, with nothing to flush
ed_set_line_clean:
        sta ed_line
        stx ed_line+1
        jmp buf_read

; find again from just after the cursor
ed_find_next:
        lda ed_line
        sta l_f_line
        lda ed_line+1
        sta l_f_line+1
        ldx ed_col
        inx
        stx l_f_col
        cpx #0
        bne +
        dec l_f_col                     ; (the very end of a full line)
+       lda #1
        sta l_f_wrap
        jmp ed_find_run

; the selection -> ed_repl, keeping track of the cursor. Carry set if it wouldn't fit: then
; nothing has changed, and ed_err says so.
ed_replace_sel:
        jsr ed_sel_norm
        bcs l_e_rs_go
        ; (a match is always on one line, and it's the current line)
        ldy #0
-       lda ed_repl,y
        beq +
        iny
        bpl -
+       sty l_e_t
        sec
        lda ed_buf
        sbc s1c
        clc
        adc s0c
        bcs l_e_too_long_c
        adc l_e_t
        bcs l_e_too_long_c
l_e_rs_go:
        jsr ed_sel_delete
        bcc +
        rts
+       lda ed_overtype                 ; always inserts
        pha
        lda #0
        sta ed_overtype
        ldy #0
-       lda ed_repl,y
        beq +
        phy
        jsr ed_typed_byte
        jsr ed_type
        ply
        iny
        bpl -
+       pla
        sta ed_overtype
        clc
        rts
