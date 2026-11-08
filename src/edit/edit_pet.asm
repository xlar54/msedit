;=======================================================================================
; edit/edit_pet.asm - ASCII and PETSCII documents. The text is kept as the file's own bytes;
; only showing, typing, searching and converting care which kind it is. Resident: drawing,
; loading, pasting and undo all need these, while a plugin runs too.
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
