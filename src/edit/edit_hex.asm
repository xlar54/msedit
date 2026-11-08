;=======================================================================================
; edit/edit_hex.asm - the hex editor: another view of the same document, not a second copy.
;
; Offsets count the bytes as they'd be saved: each line's text, then a line end between
; lines. A byte's found by walking the line slots from the last one looked at, so moving
; about is quick and nothing has to be held in memory but the position. Edits go straight
; to the line in attic. Line ends aren't stored as bytes, so they can't be typed over,
; but deleting one joins its two lines. The selection can also be one past the last byte,
; where typing adds to the document.
;
;   000000  C8 45 4C 4C 4F 0D D7 4F  52 4C 44 20 20 20 20 20   Hello.World
;   col 1   col 9 (+3 a byte, +1 after the eighth)             col 60
;=======================================================================================

HX_COL_BYTES    = 9
HX_COL_BYTES2   = 34                    ; the ninth byte
HX_COL_CHARS    = 60
HX_PAGE         = ED_H * 16
HX_LAST_ROW     = (ED_H - 1) * 16

        .section bss
hx_on:          .byte ?                 ; 1 = the hex editor is showing
        .send
        .section bss
hx_off:         .fill 3                 ; the selected byte, or hx_size for the end
        .send
        .section bss
hx_top:         .fill 3                 ; the offset of the first row: a multiple of 16
        .send
        .section bss
hx_size:        .fill 3                 ; bytes in the document
        .send
        .section bss
hx_nib:         .byte ?                 ; 1 = the high digit's been typed
        .send
hx_el:          .byte 1                 ; bytes in a line end
hx_cl:          .word 0                 ; the line last looked at...
        .section bss
hx_cb:          .fill 3                 ; ...and the offset of its first byte
        .send
        .section bss
hx_t:           .fill 3                 ; hx_seek: the offset wanted
        .send
hx_sc:          .byte 0                 ; hx_seek: its column, or the line's length if it's in the line end
hx_se:          .byte 0                 ; hx_seek: 0 = in the text, 1 or 2 = byte of the line end
hx_len:         .byte 0                 ; the length of the line loaded
hx_w:           .word 0
        .section bss
hx_n:           .fill 3
        .send
hx_lastln:      .word 0
        .section bss
hx_ro:          .fill 3                 ; the row being drawn: its offset
        .send
hx_ri:          .byte 0                 ;   its number in the window
hx_ci:          .byte 0                 ;   which of its bytes is selected, $FF for none
hx_i:           .byte 0
hx_cnt:         .byte 0                 ; bytes in hx_row
hx_rc:          .byte 0                 ; reading: column
hx_re:          .byte 0                 ; reading: byte of the line end
hx_rl:          .word 0                 ; reading: line
        .section bss
hx_row:         .fill 16
        .send
        .section bss
hx_fl:          .fill 16                ; 1 = this byte is a line end
        .send
hx_attr_eol:    .byte 0
hx_str_status:  .null " Hex editor  <F1=Help>  INST=insert  DEL=delete  ESC=text"
hx_str_eol:     .null "Line ends can't be changed here"

CMP24   .macro a, b                     ; flags as for an unsigned compare of a with b
        lda \a + 2
        cmp \b + 2
        bne +
        lda \a + 1
        cmp \b + 1
        bne +
        lda \a
        cmp \b
+
        .endmacro

;---------------------------------------------------------------------------------------
; going in and out
;---------------------------------------------------------------------------------------
hx_toggle:
        lda hx_on
        bne hx_leave
hx_enter:
        jsr ed_flush
        lda #0
        sta ed_sel
        sta hx_nib
        sta hx_off
        sta hx_off+1
        sta hx_off+2
        jsr hx_resync
        ; the cursor's offset: the lines before it, then its column
        lda #0
        sta hx_w
        sta hx_w+1
hx_en_line:
        #CMP16 hx_w, ed_line
        bcs hx_en_col
        lda hx_w
        ldx hx_w+1
        jsr hx_load
        jsr hx_add_span
        inc hx_w
        bne hx_en_line
        inc hx_w+1
        bra hx_en_line
hx_en_col:
        lda ed_line
        ldx ed_line+1
        jsr hx_load
        lda ed_col
        cmp hx_len
        bcc +
        lda hx_len
+       clc
        adc hx_off
        sta hx_off
        bcc +
        inc hx_off+1
        bne +
        inc hx_off+2
+       jsr hx_clamp
        ; start with it about the middle of the window
        lda hx_off
        and #$F0
        sec
        sbc #<(ED_H / 2 * 16)
        sta hx_top
        lda hx_off+1
        sbc #>(ED_H / 2 * 16)
        sta hx_top+1
        lda hx_off+2
        sbc #0
        sta hx_top+2
        bcs +
        lda #0
        sta hx_top
        sta hx_top+1
        sta hx_top+2
+       lda #1
        sta hx_on
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
        rts

; hx_off += the span of the line loaded
hx_add_span:
        lda hx_len
        clc
        adc hx_el
        sta hx_n
        lda #0
        adc #0
        sta hx_n+1
        clc
        lda hx_off
        adc hx_n
        sta hx_off
        lda hx_off+1
        adc hx_n+1
        sta hx_off+1
        lda hx_off+2
        adc #0
        sta hx_off+2
        rts

hx_leave:
        jsr hx_seek_off
        lda hx_cl
        sta ed_line
        lda hx_cl+1
        sta ed_line+1
        lda hx_sc
        sta ed_col
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        lda #0
        sta ed_dirty
        sta hx_on
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
        rts

; something may have changed the lines or the line ends (Save, Text Format): look again
hx_resync:
        lda #0
        sta hx_cl
        sta hx_cl+1
        sta hx_cb
        sta hx_cb+1
        sta hx_cb+2
        lda doc_eol
        bne +
        lda #2
        bra ++
+       lda #1
+       sta hx_el
        jsr hx_calc_size
        jsr hx_clamp
        lda #RF_TEXT
        tsb ed_rf
        rts

; hx_size and hx_size
hx_calc_size:
        lda #0
        sta hx_size
        sta hx_size+1
        sta hx_size+2
        sta hx_n
        sta hx_n+1
hx_cs_line:
        lda hx_n
        ldx hx_n+1
        jsr hx_load
        lda hx_len
        clc
        adc hx_size
        sta hx_size
        bcc +
        inc hx_size+1
        bne +
        inc hx_size+2
+       inc hx_n
        bne +
        inc hx_n+1
+       #CMP16 hx_n, buf_lines
        bcs hx_cs_end
        ; a line end between lines, none after the last
        lda hx_el
        clc
        adc hx_size
        sta hx_size
        bcc hx_cs_line
        inc hx_size+1
        bne hx_cs_line
        inc hx_size+2
        bra hx_cs_line
hx_cs_end:
        rts

; not past the end
hx_clamp:
        #CMP24 hx_off, hx_size
        bcc hx_cl_end
        lda hx_size
        sta hx_off
        lda hx_size+1
        sta hx_off+1
        lda hx_size+2
        sta hx_off+2
hx_cl_end:
        rts

;---------------------------------------------------------------------------------------
; finding bytes
;---------------------------------------------------------------------------------------
; A/X = a line: ed_lp points at its slot, hx_len = its length
hx_load:
        jsr buf_slot
        jsr buf_slotptr
        ldz #0
        lda [ed_lp],z
        sta hx_len
        rts

hx_seek_off:
        lda hx_off
        sta hx_t
        lda hx_off+1
        sta hx_t+1
        lda hx_off+2
        sta hx_t+2
; hx_t = an offset: hx_cl, hx_cb, hx_sc, hx_se, and the line's loaded
hx_seek:
        sec
        lda buf_lines
        sbc #1
        sta hx_lastln
        lda buf_lines+1
        sbc #0
        sta hx_lastln+1
hx_sk_back:
        #CMP24 hx_t, hx_cb
        bcs hx_sk_fwd_go
        lda hx_cl
        bne +
        dec hx_cl+1
+       dec hx_cl
        lda hx_cl
        ldx hx_cl+1
        jsr hx_load
        lda hx_len
        clc
        adc hx_el
        sta hx_w
        lda #0
        adc #0
        sta hx_w+1
        sec
        lda hx_cb
        sbc hx_w
        sta hx_cb
        lda hx_cb+1
        sbc hx_w+1
        sta hx_cb+1
        lda hx_cb+2
        sbc #0
        sta hx_cb+2
        bra hx_sk_back
hx_sk_fwd_go:
        lda hx_cl
        ldx hx_cl+1
        jsr hx_load
hx_sk_fwd:
        #CMP16 hx_cl, hx_lastln
        bcs hx_sk_done
        lda hx_len
        clc
        adc hx_el
        php
        clc
        adc hx_cb
        sta hx_n
        lda hx_cb+1
        adc #0
        sta hx_n+1
        lda hx_cb+2
        adc #0
        sta hx_n+2
        plp
        bcc +
        inc hx_n+1
        bne +
        inc hx_n+2
+       #CMP24 hx_t, hx_n
        bcc hx_sk_done
        lda hx_n
        sta hx_cb
        lda hx_n+1
        sta hx_cb+1
        lda hx_n+2
        sta hx_cb+2
        inc hx_cl
        bne +
        inc hx_cl+1
+       lda hx_cl
        ldx hx_cl+1
        jsr hx_load
        bra hx_sk_fwd
hx_sk_done:
        sec
        lda hx_t
        sbc hx_cb
        sta hx_w
        lda hx_t+1
        sbc hx_cb+1
        sta hx_w+1
        bne hx_sk_eol
        lda hx_w
        cmp hx_len
        bcs hx_sk_eol
        sta hx_sc
        lda #0
        sta hx_se
        rts
hx_sk_eol:
        lda hx_len
        sta hx_sc
        sec
        lda hx_w
        sbc hx_len
        inc a
        sta hx_se
        rts

; hx_ro = a row's offset: up to 16 of its bytes in hx_row and hx_fl, hx_cnt = how many
hx_read_row:
        lda hx_ro
        sta hx_t
        lda hx_ro+1
        sta hx_t+1
        lda hx_ro+2
        sta hx_t+2
        jsr hx_seek
        lda hx_cl
        sta hx_rl
        lda hx_cl+1
        sta hx_rl+1
        lda hx_sc
        sta hx_rc
        lda hx_se
        sta hx_re
        ldx #0
hx_rr_byte:
        cpx #16
        beq hx_rr_end
        lda hx_re
        bne hx_rr_eol
        lda hx_rc
        cmp hx_len
        bcs hx_rr_eol
        inc a
        taz
        lda [ed_lp],z
        ldz #0
        sta hx_row,x
        lda #0
        sta hx_fl,x
        inc hx_rc
        inx
        bra hx_rr_byte
hx_rr_eol:
        ; the last line has no line end: that's the end of the document
        #CMP16 hx_rl, hx_lastln
        bcs hx_rr_end
        lda #1
        sta hx_fl,x
        lda hx_re
        cmp #2
        beq hx_rr_lf                    ; the second byte of a CR+LF
        lda doc_eol
        cmp #2
        beq hx_rr_lf
        lda #13
        sta hx_row,x
        inx
        lda doc_eol
        bne hx_rr_next
        lda #2
        sta hx_re
        bra hx_rr_byte
hx_rr_lf:
        lda #10
        sta hx_row,x
        inx
hx_rr_next:
        phx
        lda #0
        sta hx_rc
        sta hx_re
        inc hx_rl
        bne +
        inc hx_rl+1
+       lda hx_rl
        ldx hx_rl+1
        jsr hx_load
        plx
        bra hx_rr_byte
hx_rr_end:
        stx hx_cnt
        rts

;---------------------------------------------------------------------------------------
; drawing
;---------------------------------------------------------------------------------------
hx_refresh:
        jsr hx_fix_view
        lda ed_rf
        and #RF_FRAME
        beq +
        jsr ed_draw_frame
+       lda ed_rf
        beq +
        jsr hx_draw_text
        jsr hx_draw_bar
+       lda #0
        sta ed_rf
        jsr hx_draw_status
        ; the cursor, on the digit that's next
        lda ed_attr_sel
        and #$0F
        sta tui_cursor_ink
        lda #0
        sta tui_cursor_big
        lda hx_off
        and #$0F
        tax
        jsr hx_col_of
        clc
        adc hx_nib
        tay
        ; (offset's row - top) / 16
        lda hx_off
        and #$F0
        sec
        sbc hx_top
        sta hx_w
        lda hx_off+1
        sbc hx_top+1
        lsr
        ror hx_w
        lsr
        ror hx_w
        lsr
        ror hx_w
        lsr
        ror hx_w
        lda hx_w
        clc
        adc #ED_ROW0
        tax
        jmp tui_cursor_on

; X = a byte of the row: A = its column. Keeps X.
hx_col_of:
        stx hx_w
        txa
        asl
        clc
        adc hx_w
        adc #HX_COL_BYTES
        cpx #8
        bcc +
        inc a
+       rts

; scroll so that the selected byte is in the window
hx_fix_view:
        ; hx_n = the selected byte's row
        lda hx_off
        and #$F0
        sta hx_n
        lda hx_off+1
        sta hx_n+1
        lda hx_off+2
        sta hx_n+2
        #CMP24 hx_n, hx_top
        bcs hx_fv_below
        lda hx_n
        sta hx_top
        lda hx_n+1
        sta hx_top+1
        lda hx_n+2
        sta hx_top+2
        lda #RF_TEXT
        tsb ed_rf
        rts
hx_fv_below:
        ; hx_ro = the first row past the window
        clc
        lda hx_top
        adc #<HX_PAGE
        sta hx_ro
        lda hx_top+1
        adc #>HX_PAGE
        sta hx_ro+1
        lda hx_top+2
        adc #0
        sta hx_ro+2
        #CMP24 hx_n, hx_ro
        bcc hx_fv_end
        sec
        lda hx_n
        sbc #<HX_LAST_ROW
        sta hx_top
        lda hx_n+1
        sbc #>HX_LAST_ROW
        sta hx_top+1
        lda hx_n+2
        sbc #0
        sta hx_top+2
        lda #RF_TEXT
        tsb ed_rf
hx_fv_end:
        rts

hx_draw_text:
        lda ed_attr_text
        and #$F0
        sta hx_attr_eol
        lda ed_attr_text
        and #$0F
        eor #8
        ora hx_attr_eol
        sta hx_attr_eol
        lda hx_top
        sta hx_ro
        lda hx_top+1
        sta hx_ro+1
        lda hx_top+2
        sta hx_ro+2
        lda #0
        sta hx_ri
hx_dt_row:
        jsr hx_draw_row
        clc
        lda hx_ro
        adc #16
        sta hx_ro
        bcc +
        inc hx_ro+1
        bne +
        inc hx_ro+2
+       inc hx_ri
        lda hx_ri
        cmp #ED_H
        bne hx_dt_row
        rts

; A = a byte: two hex digits
hx_puthex:
        pha
        lsr
        lsr
        lsr
        lsr
        jsr hx_putdigit
        pla
        and #$0F
hx_putdigit:
        cmp #10
        bcc +
        adc #6
+       adc #'0'
        jmp tui_putc

hx_space:
        lda #32
        jmp tui_putc

; one row: hx_ri is where, hx_ro is which
hx_draw_row:
        clc
        lda hx_ri
        adc #ED_ROW0
        tax
        ldy #ED_COL0
        jsr tui_goto
        lda ed_attr_text
        jsr tui_setattr
        ; is the selected byte on this row?
        lda #$FF
        sta hx_ci
        lda hx_off
        and #$F0
        cmp hx_ro
        bne hx_dr_past
        lda hx_off+1
        cmp hx_ro+1
        bne hx_dr_past
        lda hx_off+2
        cmp hx_ro+2
        bne hx_dr_past
        lda hx_off
        and #$0F
        sta hx_ci
        bra hx_dr_have
hx_dr_past:
        ; past the end: blank. (The selection can be the only thing on a row.)
        #CMP24 hx_ro, hx_size
        bcc hx_dr_have
        lda #32
        ldx #ED_W
        jmp tui_rep
hx_dr_have:
        jsr hx_read_row
        lda ed_attr_text
        jsr tui_setattr
        lda hx_ro+2
        jsr hx_puthex
        lda hx_ro+1
        jsr hx_puthex
        lda hx_ro
        jsr hx_puthex
        jsr hx_space
        lda #0
        sta hx_i
hx_dr_hex:
        jsr hx_space
        lda hx_i
        cmp #8
        bne +
        jsr hx_space
+       lda hx_i
        cmp hx_cnt
        bcc hx_dr_h_byte
        ; no byte here. If it's the selection, this is the end of the document.
        ldx hx_i
        jsr hx_blank_attr
        jsr tui_setattr
        jsr hx_space
        jsr hx_space
        lda ed_attr_text
        jsr tui_setattr
        bra hx_dr_h_next
hx_dr_h_byte:
        tax
        jsr hx_cell_attr
        jsr tui_setattr
        ldx hx_i
        lda hx_row,x
        jsr hx_puthex
        lda ed_attr_text
        jsr tui_setattr
hx_dr_h_next:
        inc hx_i
        lda hx_i
        cmp #16
        bne hx_dr_hex
        ; a few spaces, then the characters
        jsr hx_space
        jsr hx_space
        jsr hx_space
        lda #0
        sta hx_i
hx_dr_ch:
        lda hx_i
        cmp hx_cnt
        bcc hx_dr_c_byte
        ldx hx_i
        jsr hx_blank_attr
        jsr tui_setattr
        jsr hx_space
        bra hx_dr_c_next
hx_dr_c_byte:
        tax
        jsr hx_cell_attr
        jsr tui_setattr
        ldx hx_i
        lda hx_fl,x
        bne hx_dr_c_dot
        lda hx_row,x
        jsr ed_glyph
        bcc hx_dr_c_put
hx_dr_c_dot:
        lda #'.'
hx_dr_c_put:
        jsr tui_putc
hx_dr_c_next:
        inc hx_i
        lda hx_i
        cmp #16
        bne hx_dr_ch
        lda ed_attr_text
        jsr tui_setattr
        jsr hx_space
        jsr hx_space
        jmp hx_space

; X = a place on the row with no byte: A = its colours
hx_blank_attr:
        cpx hx_ci
        bne +
        lda ed_attr_sel
        rts
+       lda ed_attr_text
        rts

; X = a byte of the row: A = its colours
hx_cell_attr:
        cpx hx_ci
        bne +
        lda ed_attr_sel
        rts
+       lda hx_fl,x
        beq +
        lda hx_attr_eol
        rts
+       lda ed_attr_text
        rts

; tui_sb_pos and tui_sb_range. Big documents count in 256s, to fit.
hx_sb_load:
        lda hx_size+2
        bne hx_sl_big
        lda hx_off
        sta tui_sb_pos
        lda hx_off+1
        sta tui_sb_pos+1
        lda hx_size
        sta tui_sb_range
        lda hx_size+1
        sta tui_sb_range+1
        rts
hx_sl_big:
        lda hx_off+1
        sta tui_sb_pos
        lda hx_off+2
        sta tui_sb_pos+1
        lda hx_size+1
        sta tui_sb_range
        lda hx_size+2
        sta tui_sb_range+1
        rts

hx_draw_bar:
        lda ed_scrollbars
        bne +
        rts
+       lda ed_attr_text
        jsr tui_setattr
        lda #ED_ROW0
        sta tui_r
        lda #ED_BAR_COL
        sta tui_c
        lda #ED_H
        sta tui_h
        jsr hx_sb_load
        jmp tui_vscroll

hx_draw_status:
        lda #<hx_str_status
        ldx #>hx_str_status
        jsr ed_show_status
        lda ed_attr_pos
        jsr tui_setattr
        ldx #ED_STATUS_ROW
        ldy #ED_DIVIDER_COL
        jsr tui_goto
        lda #TG_VLINE
        jsr tui_putc
        ldx #ED_STATUS_ROW
        ldy #ED_FORMAT_COL
        jsr tui_goto
        jsr ed_format_name
        jsr tui_puts
        ldx #ED_STATUS_ROW
        ldy #ED_POS_COL + 1
        jsr tui_goto
        lda #'$'
        jsr tui_putc
        lda hx_off+2
        jsr hx_puthex
        lda hx_off+1
        jsr hx_puthex
        lda hx_off
        jmp hx_puthex

;---------------------------------------------------------------------------------------
; keys
;---------------------------------------------------------------------------------------
hx_key:
        lda tui_ev_mods
        and #KM_CTRL
        beq +
        rts
+       lda tui_ev_key
        cmp #32
        bcs hx_type
        cmp #TK_ESC
        bne +
        jmp hx_leave
+       cmp #TK_INS
        bne +
        jmp hx_insert
+       cmp #TK_BKSP
        bne +
        jmp hx_delete
+       cmp #TK_DEL
        bne +
        jmp hx_delete
+       cmp #TK_F1
        bne +
        jmp cmd_started
+       ldx #0
-       ldy hx_mv_keys,x
        beq hx_k_end
        cmp hx_mv_keys,x
        beq +
        inx
        bra -
+       txa
        asl
        tax
        jsr hx_k_go
; the selection's moved: the next digit typed is a high one
hx_moved:
        lda #0
        sta hx_nib
        lda #RF_TEXT
        tsb ed_rf
hx_k_end:
        rts
hx_k_go:
        jmp (hx_mv_rts,x)

hx_mv_keys:
        .byte TK_UP, TK_DOWN, TK_LEFT, TK_RIGHT, TK_HOME, TK_END, TK_BOF, TK_EOF
        .byte TK_PGUP, TK_PGDN, 0
hx_mv_rts:
        .word hx_up, hx_down, hx_left, hx_right, hx_home, hx_end, hx_bof, hx_eof
        .word hx_pgup, hx_pgdn

; A = a typed character: a hex digit goes into the selected byte
hx_type:
        cmp #'0'
        bcc hx_ty_end
        cmp #'9' + 1
        bcc hx_ty_digit
        ora #$20                        ; (either case)
        cmp #'a'
        bcc hx_ty_end
        cmp #'f' + 1
        bcs hx_ty_end
        sec
        sbc #'a' - 10 - '0'
hx_ty_digit:
        sec
        sbc #'0'
        sta hx_i
        ; at the end of the document, this is a new byte
        #CMP24 hx_off, hx_size
        bcc hx_ty_on
        jsr hx_insert
        bcs hx_ty_end
hx_ty_on:
        jsr hx_seek_off
        lda hx_se
        beq +
        lda #<hx_str_eol
        sta ed_err
        lda #>hx_str_eol
        sta ed_err+1
hx_ty_end:
        rts
+       lda hx_cl
        ldx hx_cl+1
        jsr buf_read
        ldx hx_sc
        lda hx_nib
        bne hx_ty_low
        lda hx_i
        asl
        asl
        asl
        asl
        sta hx_i
        lda ed_buf+1,x
        and #$0F
        ora hx_i
        sta ed_buf+1,x
        jsr hx_ty_put
        lda #1
        sta hx_nib
        lda #RF_TEXT
        tsb ed_rf
        rts
hx_ty_low:
        lda ed_buf+1,x
        and #$F0
        ora hx_i
        sta ed_buf+1,x
        jsr hx_ty_put
        jsr hx_right
        jmp hx_moved
hx_ty_put:
        lda hx_cl
        ldx hx_cl+1
        jsr buf_write
        lda #1
        sta ed_modified
        rts

;---------------------------------------------------------------------------------------
; inserting and deleting
;---------------------------------------------------------------------------------------
; a $00 before the selected byte, which is then the selection. On a line end, or at the end of
; the document, it goes on the end of the line. Carry set = no room in the line.
hx_insert:
        jsr hx_seek_off
        lda hx_len
        cmp #BUF_MAX_LINE
        bcc +
        lda #<msg_too_long
        sta ed_err
        lda #>msg_too_long
        sta ed_err+1
        sec
        rts
+       jsr hx_to_line_end
        lda hx_cl
        ldx hx_cl+1
        jsr buf_read
        ldx ed_buf
-       cpx hx_sc
        beq +
        lda ed_buf,x
        sta ed_buf+1,x
        dex
        bra -
+       lda #0
        sta ed_buf+1,x
        inc ed_buf
        lda hx_cl
        ldx hx_cl+1
        jsr buf_write
        inc hx_size
        bne +
        inc hx_size+1
        bne +
        inc hx_size+2
+       jsr hx_edited
        clc
        rts

; the selected byte goes. A line end goes whole, joining its lines, if the line has room.
hx_delete:
        #CMP24 hx_off, hx_size
        bcs hx_de_end
        jsr hx_seek_off
        lda hx_se
        bne hx_de_eol
        lda hx_cl
        ldx hx_cl+1
        jsr buf_read
        ldx hx_sc
-       inx
        cpx ed_buf
        bcs +
        lda ed_buf+1,x
        sta ed_buf,x
        bra -
+       dec ed_buf
        lda hx_cl
        ldx hx_cl+1
        jsr buf_write
        lda #1
        jsr hx_size_less
        jmp hx_edited
hx_de_end:
        rts
hx_de_eol:
        lda hx_cl
        sta ed_line
        ldx hx_cl+1
        stx ed_line+1
        jsr buf_read
        jsr ed_join_next
        lda ed_err+1
        bne hx_de_end                   ; (the two lines wouldn't fit in one)
        jsr ed_flush
        jsr hx_to_line_end
        lda hx_el
        jsr hx_size_less
        jmp hx_edited

; A bytes fewer
hx_size_less:
        sta hx_w
        sec
        lda hx_size
        sbc hx_w
        sta hx_size
        lda hx_size+1
        sbc #0
        sta hx_size+1
        lda hx_size+2
        sbc #0
        sta hx_size+2
        rts

; after hx_seek_off: if that's the second byte of a line end, select the first
hx_to_line_end:
        lda hx_se
        cmp #2
        bne +
        jmp hx_left
+       rts

hx_edited:
        lda #1
        sta ed_modified
        jmp hx_moved

hx_up:
        lda hx_off+2
        ora hx_off+1
        bne hx_up_go
        lda hx_off
        cmp #16
        bcc hx_mv_end
hx_up_go:
        lda #16
        ldx #0
; A/X back, stopping at the start
hx_back:
        sta hx_w
        stx hx_w+1
        sec
        lda hx_off
        sbc hx_w
        sta hx_n
        lda hx_off+1
        sbc hx_w+1
        sta hx_n+1
        lda hx_off+2
        sbc #0
        sta hx_n+2
        bcs hx_set_n
hx_bof:
        lda #0
        sta hx_off
        sta hx_off+1
        sta hx_off+2
hx_mv_end:
        rts
hx_set_n:
        lda hx_n
        sta hx_off
        lda hx_n+1
        sta hx_off+1
        lda hx_n+2
        sta hx_off+2
        rts

hx_down:
        lda #16
        ldx #0
; A/X on, stopping at the last byte
hx_forward:
        clc
        adc hx_off
        sta hx_off
        txa
        adc hx_off+1
        sta hx_off+1
        lda hx_off+2
        adc #0
        sta hx_off+2
        jmp hx_clamp

hx_left:
        lda hx_off
        ora hx_off+1
        ora hx_off+2
        beq hx_mv_end
        lda #1
        ldx #0
        bra hx_back

hx_right:
        lda #1
        ldx #0
        bra hx_forward

hx_home:
        lda hx_off
        and #$F0
        sta hx_off
        rts

hx_end:
        lda hx_off
        ora #$0F
        sta hx_off
        jmp hx_clamp

hx_eof:
        lda hx_size
        sta hx_off
        lda hx_size+1
        sta hx_off+1
        lda hx_size+2
        sta hx_off+2
        rts

hx_pgup:
        lda #<HX_PAGE
        ldx #>HX_PAGE
        bra hx_back

hx_pgdn:
        lda #<HX_PAGE
        ldx #>HX_PAGE
        bra hx_forward

;---------------------------------------------------------------------------------------
; mouse
;---------------------------------------------------------------------------------------
; A = 0-23, cells across a group of eight bytes: A = which byte
hx_div3:
        ldx #0
-       cmp #3
        bcc +
        sbc #3
        inx
        bra -
+       txa
        cmp #8
        bcc +
        lda #7
+       rts

hx_m_down:
        lda tui_mcol
        cmp #ED_BAR_COL
        bne +
        jmp hx_vbar
+       lda tui_mrow
        cmp #ED_ROW0
        bcc hx_md_end
        cmp #ED_ROW0 + ED_H
        bcs hx_md_end
        ; which byte of the row: from either column
        lda tui_mcol
        cmp #HX_COL_CHARS
        bcc hx_md_hex
        sbc #HX_COL_CHARS
        cmp #16
        bcc hx_md_got
        lda #15
        bra hx_md_got
hx_md_hex:
        cmp #HX_COL_BYTES2
        bcc hx_md_first
        sbc #HX_COL_BYTES2
        jsr hx_div3
        clc
        adc #8
        bra hx_md_got
hx_md_first:
        sec
        sbc #HX_COL_BYTES
        bcs +
        lda #0
+       jsr hx_div3
hx_md_got:
        sta hx_i
        ; offset = the top + row * 16 + byte
        sec
        lda tui_mrow
        sbc #ED_ROW0
        sta hx_w
        lda #0
        sta hx_w+1
        ldx #4
-       asl hx_w
        rol hx_w+1
        dex
        bne -
        clc
        lda hx_top
        adc hx_w
        sta hx_off
        lda hx_top+1
        adc hx_w+1
        sta hx_off+1
        lda hx_top+2
        adc #0
        sta hx_off+2
        lda hx_off
        ora hx_i
        sta hx_off
        jsr hx_clamp
        jmp hx_moved
hx_md_end:
        rts

hx_vbar:
        lda tui_mrow
        cmp #ED_ROW0
        bcc hx_md_end
        cmp #ED_ROW0 + ED_H
        bcs hx_md_end
        jsr hx_sb_load
        lda #ED_H - 2
        jsr tui_sb_thumb
        clc
        adc #ED_ROW0 + 1
        cmp tui_mrow
        beq +
        lda #4
        sta l_u_drag
        jmp hx_bar_act
+       lda #2
        sta l_u_drag
        rts

; an arrow, or a page towards the pointer
hx_bar_act:
        lda tui_mrow
        cmp #ED_ROW0
        bne +
        jsr hx_up
        jmp hx_moved
+       cmp #ED_ROW0 + ED_H - 1
        bne +
        jsr hx_down
        jmp hx_moved
+       jsr hx_sb_load
        lda #ED_H - 2
        jsr tui_sb_thumb
        clc
        adc #ED_ROW0 + 1
        cmp tui_mrow
        bcc +
        jsr hx_pgup
        jmp hx_moved
+       jsr hx_pgdn
        jmp hx_moved

hx_m_drag:
        lda l_u_drag
        cmp #2
        beq hx_thumb
        rts

hx_m_repeat:
        lda l_u_drag
        cmp #4
        beq hx_bar_act
        rts

; dragging: offset = (row - first) * last / (cells - 1)
hx_thumb:
        sec
        lda tui_mrow
        sbc #ED_ROW0 + 1
        bcs +
        lda #0
+       cmp #ED_H - 3
        bcc +
        lda #ED_H - 3
+       sta MULTINA
        lda #0
        sta MULTINA+1
        sta MULTINA+2
        sta MULTINA+3
        sta MULTINB+3
        lda hx_size
        sta MULTINB
        lda hx_size+1
        sta MULTINB+1
        lda hx_size+2
        sta MULTINB+2
        lda MULTOUT                     ; (copied out first: it changes with its inputs)
        ldx MULTOUT+1
        ldy MULTOUT+2
        sta hx_n
        stx hx_n+1
        sty hx_n+2
        lda MULTOUT+3
        sta MULTINA+3
        lda hx_n
        sta MULTINA
        lda hx_n+1
        sta MULTINA+1
        lda hx_n+2
        sta MULTINA+2
        lda #ED_H - 3
        sta MULTINB
        lda #0
        sta MULTINB+1
        sta MULTINB+2
        sta MULTINB+3
-       bit DIVBUSY
        bmi -
        lda DIVOUT+4
        sta hx_off
        lda DIVOUT+5
        sta hx_off+1
        lda DIVOUT+6
        sta hx_off+2
        jsr hx_clamp
        jmp hx_moved
