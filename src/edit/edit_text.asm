;=======================================================================================
; edit/edit_text.asm - ASCII and PETSCII documents. The text is kept as the file's own bytes;
; only showing, typing, searching and converting care which kind it is.
;=======================================================================================

doc_pet:        .byte 1                 ; 0 = ASCII, 1 = PETSCII, the default
clip_pet:       .byte 0                 ; which kind the clipboard's text is
ed_conv_lost:   .byte 0                 ; a conversion had characters with no equivalent

l_t_ascii:      .null "ASCII"
l_t_petl:       .null "PET-L"
l_t_petg:       .null "PET-G"
l_t_lost:       .null "Some characters have no equivalent: they became ?"

; A/X = the name of the document's format
ed_format_name:
        lda doc_pet
        bne +
        lda #<l_t_ascii
        ldx #>l_t_ascii
        rts
+       lda tui_pet_set
        bne +
        lda #<l_t_petg
        ldx #>l_t_petg
        rts
+       lda #<l_t_petl
        ldx #>l_t_petl
        rts

; A = a byte of the document: A = its glyph, carry set = show it reversed. Keeps X and Y.
ed_glyph:
        ldz doc_pet
        beq +
        ldz #0
        jmp tui_pet_glyph
+       cmp #32
        bcc l_t_g_ctrl
        cmp #127
        bcs l_t_g_high
        clc
        rts
l_t_g_ctrl:
        ora #$40                        ; reversed @, A, B...
        sec
        rts
l_t_g_high:
        lda #'?'
        sec
        rts

; A = what the keyboard or a dialog gives (ASCII): A = the byte for this document
ed_typed_byte:
        ldz doc_pet
        beq l_t_tb_ascii
        ldz #0
        cmp #$9C                        ; the pound key
        bne +
        lda #$5C
        rts
+       jmp ed_ascii_to_pet
l_t_tb_ascii:
        ldz #0
        cmp #$80
        bcc +
        lda #'?'                        ; (nothing above ASCII in this font)
+       rts

; A = a byte of the document: A = it as ASCII, for showing in a dialog
ed_shown_byte:
        ldz doc_pet
        beq +
        ldz #0
        jmp ed_pet_to_ascii
+       ldz #0
        rts

; ASCII -> PETSCII. No equivalent: '?', and ed_conv_lost is set. Keeps X and Y.
ed_ascii_to_pet:
        cmp #'a'
        bcc +
        cmp #'z' + 1
        bcs l_t_ap_high
        sec
        sbc #$20
        rts
+       cmp #'A'
        bcc l_t_ap_low
        cmp #'Z' + 1
        bcs l_t_ap_mid
        clc
        adc #$80
        rts
l_t_ap_mid:
        ; [ \ ] ^ _ are at the same codes
        cmp #'`'
        bcc l_t_ap_ok
        lda #$C0                        ; the backtick
        rts
l_t_ap_high:
        ; { | } ~ are at $DB-$DE, in the ROM's lower and upper case set
        cmp #$7F
        bcs l_t_ap_lost
        clc
        adc #$DB - '{'
        rts
l_t_ap_low:
        cmp #32
        bcs l_t_ap_ok
l_t_ap_lost:
        lda #1
        sta ed_conv_lost
        lda #'?'
l_t_ap_ok:
        rts

; PETSCII -> ASCII, the same way
ed_pet_to_ascii:
        cmp #$41
        bcc l_t_pa_low
        cmp #$5B
        bcs +
        clc
        adc #$20
        rts
+       cmp #$C1
        bcc l_t_pa_mid
        cmp #$DB
        bcs l_t_pa_high
        sec
        sbc #$80
        rts
l_t_pa_high:
        ; { | } ~
        cmp #$DF
        bcs l_t_ap_lost
        sec
        sbc #$DB - '{'
        rts
l_t_pa_mid:
        ; [ \ ] ^ _ are at the same codes
        cmp #$60
        bcc l_t_ap_ok
        cmp #$C0
        bne +
        lda #'`'
        rts
+       cmp #$A0                        ; the shifted space
        bne l_t_ap_lost
        lda #32
        rts
l_t_pa_low:
        cmp #32
        bcs l_t_ap_ok
        bra l_t_ap_lost

; A/X = a line in the form of ed_buf (length, then bytes): convert it to the other format
l_t_convert_line:
        sta txt_ptr
        stx txt_ptr+1
        ldy #0
        lda (txt_ptr),y
        sta l_t_n
        beq l_t_cl_end
        iny
-       lda (txt_ptr),y
        ldx l_t_to_pet
        beq +
        jsr ed_ascii_to_pet
        bra ++
+       jsr ed_pet_to_ascii
+       sta (txt_ptr),y
        iny
        dec l_t_n
        bne -
l_t_cl_end:
        rts
l_t_n:          .byte 0
l_t_to_pet:     .byte 0

; A/X = a piece of the clipboard just read: convert it if this document is the other format
ed_clip_convert:
        ldy clip_pet
        cpy doc_pet
        beq l_t_cc_end
        ldy doc_pet
        sty l_t_to_pet
        jmp l_t_convert_line
l_t_cc_end:
        rts

; after a paste: say if anything was lost
ed_clip_report:
        lda ed_conv_lost
        beq +
        lda #<l_t_lost
        sta ed_err
        lda #>l_t_lost
        sta ed_err+1
+       rts

; The first block of a file, in KS_BUF: is it PETSCII? And which set?
;   PETSCII's capitals ($C1-$DA) and graphics ($A0-$BF) count for it; ASCII's lower case
;   ($61-$7A) and line feeds and tabs count against. With nothing to go on (an empty file, or only
;   $41-$5A, which could be either) it's PETSCII, the default. Which set: $8E or mostly graphics
;   says graphics, otherwise lower and upper case.
ed_detect_format:
        lda #0
        sta l_t_pet
        sta l_t_pet+1
        sta l_t_asc
        sta l_t_asc+1
        sta l_t_gfx
        sta l_t_gfx+1
        sta doc_pet
        lda #1
        sta tui_pet_set
        ldx #0
l_t_df:
        cpx kst_avail
        beq l_t_df_end
        lda KS_BUF,x
        inx
        cmp #$8E                        ; "switch to the graphics set"
        bne +
        lda #1
        sta l_t_force
        bra l_t_df
+       cmp #10
        beq l_t_df_asc
        cmp #9
        beq l_t_df_asc
        cmp #$61
        bcc l_t_df
        cmp #$7B
        bcc l_t_df_lower
        cmp #$A0
        bcc l_t_df
        cmp #$C0
        bcc l_t_df_gfx
        cmp #$C1
        bcc l_t_df
        cmp #$DB
        bcs l_t_df
        inc l_t_pet
        bne l_t_df
        inc l_t_pet+1
        bra l_t_df
l_t_df_gfx:
        inc l_t_pet
        bne +
        inc l_t_pet+1
+       inc l_t_gfx
        bra l_t_df
l_t_df_lower:
        ; in PETSCII these are graphics too, but in ASCII they're most of the text
l_t_df_asc:
        inc l_t_asc
        bne l_t_df
        inc l_t_asc+1
        bra l_t_df
l_t_df_end:
        #CMP16 l_t_pet, l_t_asc
        bcc l_t_df_done
        lda #1
        sta doc_pet
        ; graphics outnumbering the rest, or asked for
        lda l_t_force
        bne l_t_df_g
        lda l_t_gfx
        asl
        cmp kst_avail
        bcc l_t_df_done
l_t_df_g:
        lda #0
        sta tui_pet_set
l_t_df_done:
        lda #0
        sta l_t_force
        rts
l_t_pet:        .word 0
l_t_asc:        .word 0
l_t_gfx:        .word 0
l_t_force:      .byte 0

;---------------------------------------------------------------------------------------
; Edit > Change Case
;---------------------------------------------------------------------------------------
CC_UPPER        = 0
CC_LOWER        = 1
CC_SENTENCE     = 2
CC_TITLE        = 3
CC_CAMEL        = 4
CC_TOGGLE       = 5

l_t_case_dlg:
        #DLG 12, 34, l_t_t_case, 0
        #DLG_RADIO 2, 6, l_t_c0, l_t_v_case, CC_UPPER
        #DLG_RADIO 3, 6, l_t_c1, l_t_v_case, CC_LOWER
        #DLG_RADIO 4, 6, l_t_c2, l_t_v_case, CC_SENTENCE
        #DLG_RADIO 5, 6, l_t_c3, l_t_v_case, CC_TITLE
        #DLG_RADIO 6, 6, l_t_c4, l_t_v_case, CC_CAMEL
        #DLG_RADIO 7, 6, l_t_c5, l_t_v_case, CC_TOGGLE
        #DLG_HLINE 8
        #DLG_BUTTON 9, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_BUTTON 9, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_t_t_case:     .null "Change Case"
l_t_c0:         .null "UPPER CASE"
l_t_c1:         .null "lower case"
l_t_c2:         .null "Sentence case"
l_t_c3:         .null "Capitalize Each Word"
l_t_c4:         .null "camelCase"
l_t_c5:         .null "tOGGLE cASE"
l_t_no_lower:   .null "Upper case and graphics has no lower case"
l_t_v_case:     .byte CC_UPPER
l_t_b:          .byte 0                 ; the byte being looked at
l_t_cap:        .byte 0                 ; Sentence: the next letter starts a sentence
l_t_word:       .byte 0                 ; inside a word
l_t_seen:       .byte 0                 ; camelCase: a word has started this name
l_t_from:       .byte 0
l_t_len:        .byte 0
l_t_y:          .byte 0
l_t_r:          .byte 0                 ; characters removed from this line
l_t_any:        .byte 0                 ; something changed
l_t_cend:       .byte 0                 ; the cursor is the selection's end

; A = a byte of the document: A = it in lower case. Keeps X and Y.
l_t_to_lower:
        ldz doc_pet
        beq l_t_lo_ascii
        ldz #0
        ; PETSCII: lower case $41-$5A, capitals $C1-$DA, and $61-$7A shows as capitals too
        cmp #$C1
        bcc +
        cmp #$DB
        bcs l_t_lo_end
        eor #$80
        rts
+       cmp #$61
        bcc l_t_lo_end
        cmp #$7B
        bcs l_t_lo_end
        eor #$20
l_t_lo_end:
        rts
l_t_lo_ascii:
        cmp #'A'
        bcc l_t_lo_end
        cmp #'Z' + 1
        bcs l_t_lo_end
        eor #$20
        rts

; the same, to upper case
l_t_to_upper:
        ldz doc_pet
        beq l_t_up_ascii
        ldz #0
        cmp #$41
        bcc l_t_up_end
        cmp #$5B
        bcs +
        eor #$80
        rts
+       cmp #$61
        bcc l_t_up_end
        cmp #$7B
        bcs l_t_up_end
        clc
        adc #$60
l_t_up_end:
        rts
l_t_up_ascii:
        cmp #'a'
        bcc l_t_up_end
        cmp #'z' + 1
        bcs l_t_up_end
        eor #$20
        rts

; A = a byte: carry set if it's a letter. Keeps A, X and Y.
l_t_is_letter:
        sta l_t_b
        jsr l_t_to_lower
        cmp l_t_b
        bne l_t_il_yes
        jsr l_t_to_upper
        cmp l_t_b
        bne l_t_il_yes
        lda l_t_b
        clc
        rts
l_t_il_yes:
        lda l_t_b
        sec
        rts

; A = a byte: carry set if it's a digit. Keeps A, X and Y.
l_t_is_digit:
        cmp #'0'
        bcc l_t_id_no
        cmp #'9' + 1
        bcs l_t_id_no
        sec
        rts
l_t_id_no:
        clc
        rts

; A = a byte: carry set if camelCase removes it between words. Keeps A, X and Y.
l_t_is_sep:
        cmp #32
        beq l_t_is_yes
        cmp #'-'
        beq l_t_is_yes
        cmp #$5F                        ; (ASCII's underscore)
        beq l_t_is_yes
        clc
        rts
l_t_is_yes:
        sec
        rts

; A = a byte of the selection: A = what it becomes, carry set if it's removed. Keeps X and Y.
l_t_change:
        ldz l_t_v_case
        cpz #CC_UPPER
        bne +
        ldz #0
        jsr l_t_to_upper
        clc
        rts
+       cpz #CC_LOWER
        bne +
        ldz #0
        jsr l_t_to_lower
        clc
        rts
+       cpz #CC_SENTENCE
        beq l_t_ch_sentence
        cpz #CC_TITLE
        beq l_t_ch_title
        cpz #CC_CAMEL
        beq l_t_ch_camel
        ; toggle
        ldz #0
        sta l_t_b
        jsr l_t_to_lower
        cmp l_t_b
        bne l_t_ch_keep
        jsr l_t_to_upper
l_t_ch_keep:
        clc
        rts

l_t_ch_sentence:
        ldz #0
        jsr l_t_is_letter
        bcc l_t_cs_other
        ldz l_t_cap
        beq l_t_ch_low                  ; (Z is 0 again)
        ldz #0
        stz l_t_cap
        jsr l_t_to_upper
        clc
        rts
l_t_ch_low:
        jsr l_t_to_lower
        clc
        rts
l_t_cs_other:
        jsr l_t_is_digit
        bcc +
        stz l_t_cap                     ; (1.5 isn't the end of a sentence)
        bra l_t_ch_keep
+       cmp #'.'
        beq l_t_cs_end
        cmp #'!'
        beq l_t_cs_end
        cmp #'?'
        bne l_t_ch_keep
l_t_cs_end:
        inc l_t_cap
        bra l_t_ch_keep

l_t_ch_title:
        ldz #0
        jsr l_t_is_letter
        bcc l_t_ct_other
        ldz l_t_word
        beq +
        ldz #0
        bra l_t_ch_low
+       inc l_t_word
        jsr l_t_to_upper
        clc
        rts
l_t_ct_other:
        ; an apostrophe doesn't end a word (don't), and doesn't start one ('quoted')
        cmp #$27
        beq l_t_ch_keep
        jsr l_t_is_digit
        bcc +
        inc l_t_word
        bra l_t_ch_keep
+       stz l_t_word
        bra l_t_ch_keep

l_t_ch_camel:
        ldz #0
        jsr l_t_is_sep
        bcc l_t_cm_not_sep
        ; one before any word is indentation: it stays
        ldz l_t_seen
        beq l_t_ch_keep2
        ldz #0
        stz l_t_word
        sec
        rts
l_t_ch_keep2:
        clc
        rts
l_t_cm_not_sep:
        jsr l_t_is_letter
        bcc l_t_cm_other
        ; lower case, except the start of a word that isn't the name's first
        ldz l_t_seen
        beq l_t_cm_low
        ldz l_t_word
        bne l_t_cm_low2
        lda #1
        sta l_t_word
        lda l_t_b
        jsr l_t_to_upper
        clc
        rts
l_t_cm_low2:
        ldz #0
l_t_cm_low:
        pha
        lda #1
        sta l_t_seen
        sta l_t_word
        pla
        jsr l_t_to_lower
        clc
        rts
l_t_cm_other:
        jsr l_t_is_digit
        bcc +
        pha
        lda #1
        sta l_t_seen
        sta l_t_word
        pla
        clc
        rts
+       ; any other punctuation ends the name: foo(bar baz) -> foo(barBaz)
        stz l_t_seen
        stz l_t_word
        clc
        rts

; the dialog, then every selected line. The selection stays selected.
ed_change_case:
        ; the graphics set shows $C1-$DA as graphics: there's no lower case to change to
        lda doc_pet
        beq +
        lda tui_pet_set
        bne +
        lda #<l_t_no_lower
        sta ed_err
        lda #>l_t_no_lower
        sta ed_err+1
        rts
+       jsr ed_sel_norm
        bcc +
        rts                             ; (the menu item is greyed out)
+       lda #<l_t_case_dlg
        ldx #>l_t_case_dlg
        jsr tui_dialog
        cmp #ID_OK
        beq +
        rts
+       jsr ed_sel_norm
        jsr ed_flush
        ; removing characters moves whichever end of the selection is on the last line
        lda #0
        sta l_t_cend
        sta l_t_any
        sta l_t_r
        #CMP16 ed_line, s1l
        bne +
        lda ed_col
        cmp s1c
        bne +
        inc l_t_cend
+       lda #1
        sta l_t_cap
        lda s0l
        sta l_t_li
        lda s0l+1
        sta l_t_li+1
l_t_cc_line:
        lda l_t_li
        ldx l_t_li+1
        jsr buf_read
        lda #0
        sta l_t_word
        sta l_t_seen
        sta l_t_r
        ; a blank line ends a paragraph
        lda ed_buf
        sta l_t_len
        bne +
        lda #1
        sta l_t_cap
+       ; from = s0c on the first line, to = s1c on the last, and never past the line's end
        lda #0
        sta l_t_from
        #CMP16 l_t_li, s0l
        bne +
        lda s0c
        sta l_t_from
+       lda l_t_len
        sta l_t_n
        #CMP16 l_t_li, s1l
        bne +
        lda s1c
        cmp l_t_n
        bcs +
        sta l_t_n
+       ; camelCase: separators at the end stay, with nothing after them to join to
        lda l_t_v_case
        cmp #CC_CAMEL
        bne l_t_cc_go
l_t_cc_trim:
        lda l_t_from
        cmp l_t_n
        bcs l_t_cc_go
        ldy l_t_n
        lda ed_buf,y
        jsr l_t_is_sep
        bcc l_t_cc_go
        dec l_t_n
        bra l_t_cc_trim
l_t_cc_go:
        ldx l_t_from
        txa
        tay
l_t_cc_byte:
        cpx l_t_n
        bcs l_t_cc_rest
        lda ed_buf+1,x
        jsr l_t_change
        bcs l_t_cc_next
        cmp ed_buf+1,x
        beq +
        pha
        lda #1
        sta l_t_any
        pla
+       sta ed_buf+1,y
        iny
l_t_cc_next:
        inx
        bra l_t_cc_byte
l_t_cc_rest:
        ; how many went, and what's left of the line closes up
        sty l_t_y
        txa
        sec
        sbc l_t_y
        sta l_t_r
        beq l_t_cc_put
        lda #1
        sta l_t_any
-       cpx l_t_len
        bcs +
        lda ed_buf+1,x
        sta ed_buf+1,y
        inx
        iny
        bra -
+       sec
        lda l_t_len
        sbc l_t_r
        sta ed_buf
l_t_cc_put:
        lda l_t_li
        ldx l_t_li+1
        jsr buf_write
        inc l_t_li
        bne +
        inc l_t_li+1
+       #CMP16 s1l, l_t_li
        bcc +
        jmp l_t_cc_line
+       ; the selection's end follows the last line's text
        lda l_t_r
        beq l_t_cc_back
        lda l_t_cend
        beq +
        sec
        lda ed_col
        sbc l_t_r
        sta ed_col
        bra l_t_cc_back
+       sec
        lda ed_ac
        sbc l_t_r
        sta ed_ac
l_t_cc_back:
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        lda l_t_any
        beq +
        lda #1
        sta ed_modified
+       lda #RF_TEXT
        tsb ed_rf
        rts

;---------------------------------------------------------------------------------------
; Options > Statistics
;---------------------------------------------------------------------------------------
l_st_dlg:
        #DLG 12, 36, l_st_t, 0
        #DLG_LABEL 2, 4, l_st_l0
        #DLG_LABEL 2, 22, l_st_n0
        #DLG_LABEL 3, 4, l_st_l1
        #DLG_LABEL 3, 22, l_st_n1
        #DLG_LABEL 4, 4, l_st_l2
        #DLG_LABEL 4, 22, l_st_n2
        #DLG_LABEL 6, 4, l_st_l3
        #DLG_LABEL 6, 22, l_st_n3
        #DLG_HLINE 8
        #DLG_BUTTON 9, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_END
l_st_t:         .null "Statistics"
l_st_l0:        .null "Lines"
l_st_l1:        .null "Words"
l_st_l2:        .null "Characters"
l_st_l3:        .null "Room for lines"
l_st_n0:        .fill 9
l_st_n1:        .fill 9
l_st_n2:        .fill 9
l_st_n3:        .fill 9
l_st_counting:  .null " Counting..."
l_st_v:         .fill 3                 ; the number being written
l_st_words:     .fill 3
l_st_li:        .word 0
l_st_len:       .byte 0
l_st_in:        .byte 0                 ; inside a word
l_st_d:         .byte 0
l_st_lead:      .byte 0
; powers of ten, for writing numbers of up to eight digits
l_st_p0:        .byte <10000000, <1000000, <100000, <10000, <1000, <100, <10, <1
l_st_p1:        .byte >10000000, >1000000, >100000, >10000, >1000, >100, >10, >1
l_st_p2:        .byte `10000000, `1000000, `100000, `10000, `1000, `100, `10, `1

; l_st_v -> eight characters at X in the l_st_n buffers, right aligned
l_st_number:
        lda #1
        sta l_st_lead
        ldy #0
l_st_nm_digit:
        lda #0
        sta l_st_d
-       sec
        lda l_st_v
        sbc l_st_p0,y
        pha
        lda l_st_v+1
        sbc l_st_p1,y
        pha
        lda l_st_v+2
        sbc l_st_p2,y
        bcc +
        sta l_st_v+2
        pla
        sta l_st_v+1
        pla
        sta l_st_v
        inc l_st_d
        bra -
+       pla
        pla
        lda l_st_d
        bne +
        cpy #7
        beq +
        lda l_st_lead
        beq +
        lda #32
        bra ++
+       lda #0
        sta l_st_lead
        lda l_st_d
        clc
        adc #'0'
+       sta l_st_n0,x
        inx
        iny
        cpy #8
        bne l_st_nm_digit
        lda #0
        sta l_st_n0,x
        rts

ed_stats:
        jsr ed_flush
        lda #<l_st_counting
        ldx #>l_st_counting
        jsr ed_show_status
        jsr tui_cursor_off
        ; the words: runs of anything but spaces and control codes
        lda #0
        sta l_st_words
        sta l_st_words+1
        sta l_st_words+2
        sta l_st_li
        sta l_st_li+1
l_st_line:
        #CMP16 l_st_li, buf_lines
        bcs l_st_counted
        lda l_st_li
        ldx l_st_li+1
        jsr buf_slot
        jsr buf_slotptr
        ldz #0
        lda [ed_lp],z
        tax
        stz l_st_in                     ; (Z is 0)
        beq l_st_next
        ldz #1
l_st_byte:
        lda [ed_lp],z
        cmp #33
        bcc l_st_space
        cmp #$A0                        ; (PETSCII's shifted space)
        beq l_st_space
        lda l_st_in
        bne l_st_more
        inc l_st_in
        inc l_st_words
        bne l_st_more
        inc l_st_words+1
        bne l_st_more
        inc l_st_words+2
        bra l_st_more
l_st_space:
        lda #0
        sta l_st_in
l_st_more:
        inz
        dex
        bne l_st_byte
        ldz #0
l_st_next:
        inc l_st_li
        bne l_st_line
        inc l_st_li+1
        bra l_st_line
l_st_counted:
        ; the lines
        lda buf_lines
        sta l_st_v
        lda buf_lines+1
        sta l_st_v+1
        lda #0
        sta l_st_v+2
        ldx #0
        jsr l_st_number
        lda l_st_words
        sta l_st_v
        lda l_st_words+1
        sta l_st_v+1
        lda l_st_words+2
        sta l_st_v+2
        ldx #9
        jsr l_st_number
        ; the characters: the bytes as they'd be saved, line ends included
        jsr hx_resync
        lda hx_size
        sta l_st_v
        lda hx_size+1
        sta l_st_v+1
        lda hx_size+2
        sta l_st_v+2
        ldx #18
        jsr l_st_number
        ; the lines there's room for: the slots free
        lda #$FF
        sta l_buf_n
        sta l_buf_n+1
        jsr l_buf_room
        lda l_buf_w
        sta l_st_v
        lda l_buf_w+1
        sta l_st_v+1
        lda #0
        sta l_st_v+2
        ldx #27
        jsr l_st_number
        lda #RF_TEXT
        tsb ed_rf
        lda #<l_st_dlg
        ldx #>l_st_dlg
        jmp tui_dialog

;---------------------------------------------------------------------------------------
; the character map
;---------------------------------------------------------------------------------------
ed_insert_char:
        lda #<ed_glyph
        sta tui_cm_glyph
        lda #>ed_glyph
        sta tui_cm_glyph+1
        lda #0
        sta tui_cm_cur
        jsr tui_charmap
        bcs +
        jmp ed_type
+       rts

;---------------------------------------------------------------------------------------
; Options > Text Format
;---------------------------------------------------------------------------------------
l_t_format_dlg:
        #DLG 15, 46, l_t_t_format, 0
        #DLG_LABEL 2, 4, l_t_this
        #DLG_RADIO 3, 6, l_t_ascii2, l_t_v_fmt, 0
        #DLG_RADIO 4, 6, l_t_pet2, l_t_v_fmt, 1
        #DLG_LABEL 6, 4, l_t_for_pet
        #DLG_RADIO 7, 6, l_t_lower, l_t_v_set, 1
        #DLG_RADIO 8, 6, l_t_graphics, l_t_v_set, 0
        #DLG_CHECK 10, 4, l_t_convert, l_t_v_conv
        #DLG_HLINE 11
        #DLG_BUTTON 12, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_BUTTON 12, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_t_t_format:   .null "Text Format"
l_t_this:       .null "This document is:"
l_t_ascii2:     .null "ASCII"
l_t_pet2:       .null "PETSCII"
l_t_for_pet:    .null "Show PETSCII with:"
l_t_lower:      .null "Lower and upper case"
l_t_graphics:   .null "Upper case and graphics"
l_t_convert:    .null "Convert the text's bytes too"
l_t_v_fmt:      .byte 0
l_t_v_set:      .byte 1
l_t_v_conv:     .byte 0

ed_format_dialog:
        lda doc_pet
        sta l_t_v_fmt
        lda tui_pet_set
        sta l_t_v_set
        lda #0
        sta l_t_v_conv
        lda #<l_t_format_dlg
        ldx #>l_t_format_dlg
        jsr tui_dialog
        cmp #ID_OK
        bne l_t_fd_end
        ; undo can take this back, even if no text changes
        lda l_t_v_set
        cmp tui_pet_set
        bne l_t_fd_mark
        lda l_t_v_fmt
        cmp doc_pet
        beq l_t_fd_apply
l_t_fd_mark:
        jsr ue_mark
l_t_fd_apply:
        lda l_t_v_set
        sta tui_pet_set
        lda l_t_v_fmt
        cmp doc_pet
        beq l_t_fd_view
        ldx l_t_v_conv
        beq l_t_fd_set
        jsr l_t_convert_doc
l_t_fd_set:
        lda l_t_v_fmt
        sta doc_pet
l_t_fd_view:
        lda #RF_TEXT
        tsb ed_rf
l_t_fd_end:
        rts

; every line, to the format chosen
l_t_convert_doc:
        jsr ed_flush
        lda l_t_v_fmt
        sta l_t_to_pet
        lda #0
        sta ed_conv_lost
        sta l_t_li
        sta l_t_li+1
l_t_cd:
        #CMP16 l_t_li, buf_lines
        bcs l_t_cd_end
        lda l_t_li
        ldx l_t_li+1
        jsr buf_read
        lda #<ed_buf
        ldx #>ed_buf
        jsr l_t_convert_line
        lda l_t_li
        ldx l_t_li+1
        jsr buf_write
        inc l_t_li
        bne l_t_cd
        inc l_t_li+1
        bra l_t_cd
l_t_cd_end:
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        ; the line ends follow: CR for PETSCII, CR+LF for ASCII
        lda l_t_v_fmt
        sta doc_eol
        lda #1
        sta ed_modified
        jmp ed_clip_report
l_t_li:         .word 0
