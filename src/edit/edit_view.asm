;=======================================================================================
; edit/edit_view.asm - drawing the document window and the status bar.
;   Row 0 menu bar, row 1 frame and title, rows 2-22 text, row 23 frame with the horizontal
;   scroll bar, row 24 status. Column 0 frame, columns 1-78 text, column 79 scroll bar.
;=======================================================================================

ED_ROW0         = 2
ED_COL0         = 1
ED_BAR_COL      = 79
ED_HBAR_ROW     = 23
ED_STATUS_ROW   = 24
ED_DIVIDER_COL  = 62
ED_FORMAT_COL   = 64
ED_POS_COL      = 70

ed_attr_text:   .byte $17               ; grey on blue
ed_attr_sel:    .byte $71               ; blue on grey
ed_attr_title:  .byte $71
ed_attr_status: .byte $3F               ; white on cyan
ed_attr_pos:    .byte $30               ; the divider and line:column: black on cyan
ed_scrollbars:  .byte 1

        .section bss
ed_name:        .fill 17                ; the file's name as shown, "" = not named
        .send
l_v_untitled:   .null "Untitled"
l_u_ok:         .null "OK"                  ; (button names for every dialog)
l_u_cancel:     .null "Cancel"
l_v_status1:    .null " MSEdit   <F1=Help> ALT = menus"
l_v_menubar:    .null " F1=Help   RETURN=Display Menu   ESC=Cancel   Arrows=Next Item"
l_v_fhelp:      .null " F1=Help ",TG_VLINE," "
l_v_i:          .byte 0
l_v_c0:         .byte 0                 ; selected columns on this row: c0 <= col < c1
l_v_c1:         .byte 0
l_v_len:        .byte 0
l_v_line:       .word 0
l_v_prev:       .byte 0
l_v_glyph:      .byte 0
l_v_t:          .byte 0
l_v_mod:        .byte 0                 ; ed_modified, as the title shows it

; selected text is the text colours the other way round
ed_set_sel_attr:
        lda ed_attr_text
        and #7
        asl
        asl
        asl
        asl
        sta l_v_t
        lda ed_attr_text
        lsr
        lsr
        lsr
        lsr
        and #7
        ora l_v_t
        sta ed_attr_sel
        rts

; put the cursor inside the window, scrolling it if necessary
ed_fix_view:
        ; vertical
        #CMP16 ed_line, ed_top
        bcs +
        lda ed_line
        sta ed_top
        lda ed_line+1
        sta ed_top+1
        lda #RF_TEXT
        tsb ed_rf
        bra l_v_fv_h
+       clc
        lda ed_top
        adc #ED_H
        sta l_v_line
        lda ed_top+1
        adc #0
        sta l_v_line+1
        #CMP16 ed_line, l_v_line
        bcc l_v_fv_h
        sec
        lda ed_line
        sbc #ED_H - 1
        sta ed_top
        lda ed_line+1
        sbc #0
        sta ed_top+1
        lda #RF_TEXT
        tsb ed_rf
l_v_fv_h:
        ; horizontal
        lda ed_col
        cmp ed_left
        bcs +
        sta ed_left
        lda #RF_TEXT
        tsb ed_rf
        rts
+       sec
        lda ed_col
        sbc ed_left
        cmp #ED_W
        bcc +
        sec
        lda ed_col
        sbc #ED_W - 1
        sta ed_left
        lda #RF_TEXT
        tsb ed_rf
+       rts

; everything ed_rf asks for, then the status bar and the cursor
ed_refresh:
        ; the title's * for unsaved changes
        lda ed_modified
        cmp l_v_mod
        beq +
        lda #RF_FRAME
        tsb ed_rf
+       lda hx_on
        beq +
        jmp hx_refresh
+       jsr ed_fix_view
        lda ed_sel
        beq +
        lda #RF_TEXT                    ; a selection may have changed
        tsb ed_rf
+       lda ed_rf
        and #RF_FRAME
        beq +
        jsr ed_draw_frame
+       lda ed_rf
        and #RF_TEXT | RF_FRAME
        beq +
        jsr ed_draw_text
        jsr ed_draw_bars
        bra l_v_rf_done
+       lda ed_rf
        and #RF_ROW
        beq l_v_rf_done
        sec
        lda ed_line
        sbc ed_top
        jsr ed_draw_row
l_v_rf_done:
        lda #0
        sta ed_rf
        jsr ed_draw_status
        ; the cursor
        lda ed_attr_text
        and #$0F
        sta tui_cursor_ink
        lda ed_overtype
        sta tui_cursor_big
        sec
        lda ed_line
        sbc ed_top
        clc
        adc #ED_ROW0
        tax
        sec
        lda ed_col
        sbc ed_left
        clc
        adc #ED_COL0
        tay
        jmp tui_cursor_on

ed_draw_frame:
        lda ed_attr_text
        jsr tui_setattr
        lda #1
        sta tui_r
        lda #0
        sta tui_c
        lda #ED_HBAR_ROW
        sta tui_h
        lda #TUI_COLS
        sta tui_w
        jsr tui_frame
        ; the title, on its tab
        lda ed_attr_title
        jsr tui_setattr
        lda ed_name
        beq +
        lda #<ed_name
        ldx #>ed_name
        bra ++
+       lda #<l_v_untitled
        ldx #>l_v_untitled
+       jsr tui_strlen
        clc
        adc ed_modified                 ; (and its *)
        sta l_v_t
        sec
        lda #TUI_COLS
        sbc l_v_t
        lsr
        tay
        dey
        ldx #1
        jsr tui_goto
        lda #32
        jsr tui_putc
        lda tui_str
        ldx tui_str+1
        jsr tui_puts
        lda ed_modified
        sta l_v_mod
        beq +
        lda #'*'
        jsr tui_putc
+       lda #32
        jmp tui_putc

ed_draw_text:
        lda #0
        sta l_v_i
-       lda l_v_i
        jsr ed_draw_row
        inc l_v_i
        lda l_v_i
        cmp #ED_H
        bne -
        rts

; A = row of the window (0-based): draw it
ed_draw_row:
        sta l_v_t
        clc
        adc ed_top
        sta l_v_line
        lda ed_top+1
        adc #0
        sta l_v_line+1
        lda l_v_t
        clc
        adc #ED_ROW0
        tax
        ldy #ED_COL0
        jsr tui_goto
        ; past the end of the document: blank
        #CMP16 l_v_line, buf_lines
        bcc l_v_dr_line
        lda #0
        sta l_v_len
        sta l_v_c0
        sta l_v_c1
        bra l_v_dr_chars
l_v_dr_line:
        ; the text of this line goes to ed_rowbuf: from ed_buf or from attic
        #CMP16 l_v_line, ed_line
        bne l_v_dr_attic
        lda ed_buf
        sta l_v_len
        ldx #0
-       lda ed_buf+1,x
        sta ed_rowbuf,x
        inx
        bne -
        bra l_v_dr_sel
l_v_dr_attic:
        lda l_v_line
        ldx l_v_line+1
        jsr buf_slot
        jsr buf_slotptr
        ldz #0
        lda [ed_lp],z
        sta l_v_len
        ; only the part in view
        lda ed_left
        inc a
        taz
        ldx ed_left
        ldy #ED_W
-       lda [ed_lp],z
        sta ed_rowbuf,x
        inz
        inx
        beq +
        dey
        bne -
+       ldz #0
l_v_dr_sel:
        ; which columns are selected
        lda #0
        sta l_v_c0
        sta l_v_c1
        lda ed_sel
        beq l_v_dr_chars
        jsr ed_sel_norm
        bcs l_v_dr_chars
        #CMP16 l_v_line, s0l
        bcc l_v_dr_chars
        #CMP16 s1l, l_v_line
        bcc l_v_dr_chars
        lda #$ff
        sta l_v_c1
        #CMP16 l_v_line, s0l
        bne +
        lda s0c
        sta l_v_c0
+       #CMP16 l_v_line, s1l
        bne l_v_dr_chars
        lda s1c
        sta l_v_c1
l_v_dr_chars:
        ; ED_W cells
        lda ed_attr_text
        jsr tui_setattr
        lda #0
        sta l_v_prev
        ldx ed_left
        ldy #ED_W
l_v_dc:
        ; the glyph, and whether it's a reversed one
        cpx l_v_len
        bcs l_v_dc_blank
        lda ed_rowbuf,x
        jsr ed_glyph
        bra l_v_dc_got
l_v_dc_blank:
        lda #32
        clc
l_v_dc_got:
        sta l_v_glyph
        lda #0
        rol
        ; selected? A reversed character inverts that too
        cpx l_v_c0
        bcc +
        cpx l_v_c1
        bcs +
        eor #1
+       cmp l_v_prev
        beq +
        sta l_v_prev
        cmp #0
        beq l_v_dc_plain
        lda ed_attr_sel
        bra l_v_dc_attr
l_v_dc_plain:
        lda ed_attr_text
l_v_dc_attr:
        jsr tui_setattr
+       lda l_v_glyph
        jsr tui_putc
        inx
        dey
        bne l_v_dc
        rts

ed_draw_bars:
        lda ed_attr_text
        jsr tui_setattr
        lda ed_scrollbars
        bne +
        rts
+       ; vertical
        lda #ED_ROW0
        sta tui_r
        lda #ED_BAR_COL
        sta tui_c
        lda #ED_H
        sta tui_h
        lda ed_line
        sta tui_sb_pos
        lda ed_line+1
        sta tui_sb_pos+1
        sec
        lda buf_lines
        sbc #1
        sta tui_sb_range
        lda buf_lines+1
        sbc #0
        sta tui_sb_range+1
        jsr tui_vscroll
        ; horizontal
        lda #ED_HBAR_ROW
        sta tui_r
        lda #ED_COL0
        sta tui_c
        lda #ED_W
        sta tui_w
        lda ed_left
        sta tui_sb_pos
        lda #0
        sta tui_sb_pos+1
        sta tui_sb_range+1
        lda #255 - ED_W
        sta tui_sb_range
        jmp tui_hscroll

; A/X = text, or 0 for the status bar's own text
ed_show_status:
        sta l_v_str
        stx l_v_str+1
        lda ed_attr_status
        jsr tui_setattr
        ldx #ED_STATUS_ROW
        ldy #0
        jsr tui_goto
        lda #32
        ldx #TUI_COLS
        jsr tui_rep
        ldx #ED_STATUS_ROW
        ldy #0
        jsr tui_goto
        lda l_v_str
        ldx l_v_str+1
        jmp tui_puts
l_v_str:        .word 0

ed_draw_status:
        lda #<l_v_status1
        ldx #>l_v_status1
        jsr ed_show_status
        lda ed_attr_pos
        jsr tui_setattr
        ldx #ED_STATUS_ROW
        ldy #ED_DIVIDER_COL
        jsr tui_goto
        lda #TG_VLINE
        jsr tui_putc
        ; a mark for overtype
        lda ed_overtype
        beq +
        lda #'O'
        jsr tui_putc
+       ; the document's format
        ldx #ED_STATUS_ROW
        ldy #ED_FORMAT_COL
        jsr tui_goto
        jsr ed_format_name
        jsr tui_puts
        ldx #ED_STATUS_ROW
        ldy #ED_POS_COL
        jsr tui_goto
        clc
        lda ed_line
        adc #1
        pha
        lda ed_line+1
        adc #0
        tax
        pla
        jsr tui_dec5
        lda #':'
        jsr tui_putc
        lda ed_col
        cmp #255
        bcs +                           ; (column 256 shows as 255)
        inc a
+       jmp tui_dec3

; the status callback for the menus: A/X = an item's description, or 0
ed_menu_status:
        sta l_v_mst
        stx l_v_mst+1
        ora l_v_mst+1
        bne +
        lda #<l_v_menubar
        ldx #>l_v_menubar
        jmp ed_show_status
+       lda #<l_v_fhelp
        ldx #>l_v_fhelp
        jsr ed_show_status
        lda l_v_mst
        ldx l_v_mst+1
        jmp tui_puts
l_v_mst:        .word 0
