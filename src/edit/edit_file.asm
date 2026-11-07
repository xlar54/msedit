;=======================================================================================
; edit/edit_file.asm - loading, saving and reading the directory, through lib/kstream.asm.
;
; File text is kept as it is: bytes are not converted between ASCII and PETSCII. Names are:
; on disk A-Z are $41-$5A and $C1-$DA would be shown as a-z (kst_name_put).
; Line ends are recognised as CR, LF or CR+LF on loading, and the same kind is written back
; (CR for a new document, which is PETSCII). In ASCII files, tabs become spaces on loading.
;=======================================================================================

doc_eol:        .byte 1                 ; 0 = CR+LF, 1 = CR, 2 = LF
ed_tabs:        .byte 8
l_fl_pos:       .byte 0                 ; (saving: index in the line)
l_fl_end:       .byte 0                 ; (saving: bytes in KS_BUF)
l_fl_lastcr:    .byte 0
l_fl_len:       .byte 0
l_fl_failed:    .byte 0
l_fl_seen_eol:  .byte 0
l_fl_cur:       .word 0

msg_too_long:   .null "That would make a line too long"
msg_out_of_mem: .null "Out of memory"
msg_too_big:    .null "The file has too many lines"
l_fl_readerr:   .null "Couldn't read the file"
l_fl_writeerr:  .null "Couldn't save the file"
l_fl_loading:   .null " Loading..."
l_fl_saving:    .null " Saving..."

;---------------------------------------------------------------------------------------
; names
;---------------------------------------------------------------------------------------
; the name to read: "NAME" + A/X (a suffix like ",S,R")
l_fl_prefix_w:  .null "@0:"
l_fl_suffix_sr: .null ",S,R"
l_fl_suffix_pr: .null ",P,R"
l_fl_suffix_sw: .null ",S,W"

; A/X = name: kst_name = name + suffix (Y = the suffix's string), length in A
l_fl_mkname:
        ldy #0
l_fl_mkname_at:
        jsr kst_name_put
        lda l_fl_sfx
        ldx l_fl_sfx+1
        jsr kst_name_raw
        tya
        rts
l_fl_sfx:       .word 0

;---------------------------------------------------------------------------------------
; load
;---------------------------------------------------------------------------------------
; A/X = the name as typed. Carry set = failed, and a message has been shown; the document
; is then empty only if the failure came after reading had started.
ed_load_file:
        sta l_fl_nm
        stx l_fl_nm+1
        lda #<l_fl_loading
        ldx #>l_fl_loading
        jsr ed_show_status
        jsr tui_cursor_off
        lda #<l_fl_suffix_sr
        sta l_fl_sfx
        lda #>l_fl_suffix_sr
        sta l_fl_sfx+1
        jsr l_fl_open_read
        bcc l_fl_opened
        ; a type mismatch: it may be a PRG
        cmp #64
        beq +
        jmp l_fl_show_ds
+       lda #<l_fl_suffix_pr
        sta l_fl_sfx
        lda #>l_fl_suffix_pr
        sta l_fl_sfx+1
        jsr l_fl_open_read
        bcc l_fl_opened
        jmp l_fl_show_ds
l_fl_opened:
        ; the first block is in KS_BUF, to judge its format by. Replace the document.
        jsr ed_detect_format
        jsr ed_new_doc
        lda doc_pet                     ; (ASCII: CR+LF until the file says otherwise)
        sta doc_eol
        lda #0
        sta l_fl_seen_eol
        sta l_fl_lastcr
        sta l_fl_cur
        sta l_fl_cur+1
        sta l_fl_failed
        sta ed_buf
l_fl_loop:
        jsr kst_getc
        bcs l_fl_end_of_file
        ldx doc_pet
        beq l_fl_ascii
        ; PETSCII: CR ends a line and every other byte is a character, tabs and LFs included
        cmp #13
        bne l_fl_plain
        lda #1
        sta doc_eol
        jsr l_fl_newline
        bcc l_fl_loop
        jmp l_fl_toobig
l_fl_ascii:
        cmp #10
        bne l_fl_notlf
        lda l_fl_lastcr
        beq +
        ; the LF of a CR+LF
        lda #0
        sta l_fl_lastcr
        ldx l_fl_seen_eol
        cpx #1
        bne l_fl_loop
        inc l_fl_seen_eol
        lda #0
        sta doc_eol
        bra l_fl_loop
+       lda l_fl_seen_eol
        bne +
        lda #2
        sta doc_eol
        sta l_fl_seen_eol
+       jsr l_fl_newline
        bcc l_fl_loop
        jmp l_fl_toobig
l_fl_notlf:
        ldx #0
        stx l_fl_lastcr
        cmp #13
        bne l_fl_notcr
        lda #1
        sta l_fl_lastcr
        lda l_fl_seen_eol
        bne +
        lda #1
        sta doc_eol                     ; CR unless an LF follows
        sta l_fl_seen_eol
+       jsr l_fl_newline
        bcc l_fl_loop
        jmp l_fl_toobig
l_fl_notcr:
        cmp #9
        bne l_fl_plain
        ; a tab: spaces to the next stop
l_fl_tabmore:
        lda #32
        jsr l_fl_store
        bcs l_fl_tb
        lda ed_buf
-       cmp ed_tabs
        bcc +
        sec
        sbc ed_tabs
        bra -
+       cmp #0
        bne l_fl_tabmore
        jmp l_fl_loop
l_fl_tb:
        jmp l_fl_toobig
l_fl_plain:
        jsr l_fl_store
        bcc l_fl_loop
        jmp l_fl_toobig

l_fl_end_of_file:
        ; the last line, which has no line end of its own
        lda l_fl_cur
        ldx l_fl_cur+1
        jsr buf_write
        jsr kst_close
        lda #0
        tax
        jsr buf_read
        lda #0
        sta ed_dirty
        sta ed_modified
        lda #RF_FRAME | RF_TEXT
        sta ed_rf
        lda kst_st
        and #$BF                        ; anything but end of file went wrong
        beq +
        jsr l_fl_finish_err
+       clc
        rts

l_fl_finish_err:
        lda #<l_fl_readerr
        ldx #>l_fl_readerr
        ldy #MB_OK
        jmp tui_msgbox

l_fl_toobig:
        jsr kst_close
        lda #0
        tax
        jsr buf_read
        lda #RF_FRAME | RF_TEXT
        sta ed_rf
        lda #<msg_too_big
        ldx #>msg_too_big
        ldy #MB_OK
        jsr tui_msgbox
        clc
        rts

; A = a character for the line being built. Carry set = out of lines.
l_fl_store:
        ldx ed_buf
        cpx #BUF_MAX_LINE
        bcc l_fl_st_ok
        ; the line is full: carry on in a new line
        pha
        jsr l_fl_newline
        pla
        bcc +
        rts
+       ldx ed_buf
l_fl_st_ok:
        sta ed_buf+1,x
        inc ed_buf
        clc
        rts

; finish the line being built and start another
l_fl_newline:
        lda l_fl_cur
        ldx l_fl_cur+1
        jsr buf_write
        jsr buf_alloc
        bcc +
        rts
+       sta l_buf_w
        stx l_buf_w+1
        inc l_fl_cur
        bne +
        inc l_fl_cur+1
+       lda l_fl_cur
        ldx l_fl_cur+1
        ldy #BUF_T_LINES
        jsr buf_put
        inc buf_lines
        bne +
        inc buf_lines+1
+       lda #0
        sta ed_buf
        clc
        rts

; open l_fl_nm and read the first block. Carry set: failed, closed, A = the DOS's number.
l_fl_open_read:
        lda l_fl_nm
        ldx l_fl_nm+1
        jsr l_fl_mkname
        ldx #2
        stx kst_sa
        jsr kst_open
        bcs l_fl_or_fail
        jsr kst_rewind
        jsr kst_fill
        ; nothing at all and an error flag: ask the drive why
        lda kst_avail
        bne l_fl_or_ok
        lda kst_st
        and #$BF
        beq l_fl_or_ok
l_fl_or_fail:
        jsr kst_close
        jsr kst_status
        sec
        rts
l_fl_or_ok:
        clc
        rts
l_fl_nm:        .word 0

; the DOS's message, in KS_BUF, in a box
l_fl_show_ds:
        lda #<KS_BUF
        ldx #>KS_BUF
        ldy #MB_OK
        jsr tui_msgbox
        lda #RF_ROW
        tsb ed_rf
        sec
        rts

;---------------------------------------------------------------------------------------
; save
;---------------------------------------------------------------------------------------
; A/X = the name as typed. Carry set = failed, and a message has been shown.
;
; A file that's already on disk stays there until its replacement has been written in full:
; the text goes to a temporary file, then the old file is scratched and the new one renamed.
; So a full disk or a bad write leaves the old file as it was.
ed_save_file:
        sta l_fl_nm
        stx l_fl_nm+1
        jsr ed_flush
        lda #<l_fl_saving
        ldx #>l_fl_saving
        jsr ed_show_status
        jsr tui_cursor_off
        lda #RF_FRAME | RF_TEXT
        sta ed_rf
        lda #0
        sta l_fl_failed
        sta l_fl_had
        lda l_fl_nm
        ldx l_fl_nm+1
        jsr kst_exists
        bcc l_fl_sv_had
        cmp #62
        beq l_fl_sv_new
        jmp l_fl_show_ds                ; the drive has some other complaint
l_fl_sv_had:
        lda #1
        sta l_fl_had
        ; saving under the temporary name itself: there's nothing to protect it with
        jsr l_fl_is_temp
        bcs l_fl_sv_temp
        lda #0
        sta l_fl_had
        lda #<l_fl_prefix_w
        ldx #>l_fl_prefix_w
        ldy #0
        jsr kst_name_raw
        bra l_fl_sv_name
l_fl_sv_temp:
        ; clear away any left over from an interrupted save
        jsr l_fl_scratch_temp
        lda #<l_fl_tempname
        ldx #>l_fl_tempname
        ldy #0
        jsr kst_name_raw
        bra l_fl_sv_suffix
l_fl_sv_new:
        ldy #0
l_fl_sv_name:
        lda l_fl_nm
        ldx l_fl_nm+1
        jsr kst_name_put
l_fl_sv_suffix:
        lda #<l_fl_suffix_sw
        ldx #>l_fl_suffix_sw
        jsr kst_name_raw
        tya
        ldx #2
        stx kst_sa
        jsr kst_open
        bcs l_fl_sv_bad
        lda #0
        sta l_fl_cur
        sta l_fl_cur+1
        sta l_fl_end
l_fl_sv_line:
        lda l_fl_cur
        ldx l_fl_cur+1
        jsr buf_slot
        jsr buf_slotptr
        ldz #0
        lda [ed_lp],z
        sta l_fl_len
        lda #1
        sta l_fl_pos                    ; (index in the slot: 1 = the first character)
l_fl_sv_ch:
        lda l_fl_len
        beq l_fl_sv_eol
        ldz l_fl_pos
        lda [ed_lp],z
        ldz #0
        jsr l_fl_putc
        bcs l_fl_sv_bad
        inc l_fl_pos
        dec l_fl_len
        bra l_fl_sv_ch
l_fl_sv_eol:
        ; a line end between lines, none after the last
        inc l_fl_cur
        bne +
        inc l_fl_cur+1
+       #CMP16 l_fl_cur, buf_lines
        bcs l_fl_sv_end
        lda doc_eol
        cmp #2
        beq l_fl_sv_lf
        lda #13
        jsr l_fl_putc
        bcs l_fl_sv_bad
        lda doc_eol
        bne l_fl_sv_line
l_fl_sv_lf:
        lda #10
        jsr l_fl_putc
        bcs l_fl_sv_bad
        jmp l_fl_sv_line
l_fl_sv_end:
        jsr l_fl_flush
        bcc l_fl_sv_close
l_fl_sv_bad:
        lda #1
        sta l_fl_failed
l_fl_sv_close:
        jsr kst_close
        jsr kst_status                  ; a file is only complete, or known bad, once closed
        cmp #20
        bcs l_fl_sv_error
        lda l_fl_failed
        beq l_fl_sv_written
        lda #<l_fl_writeerr
        ldx #>l_fl_writeerr
        ldy #MB_OK
        jsr tui_msgbox
        bra l_fl_sv_cleanup
l_fl_sv_error:
        lda #<KS_BUF
        ldx #>KS_BUF
        ldy #MB_OK
        jsr tui_msgbox
l_fl_sv_cleanup:
        ; the unfinished file goes. An old file was never touched.
        lda l_fl_had
        bne l_fl_sv_clean_temp
        lda l_fl_nm
        ldx l_fl_nm+1
        jsr kst_remove
        sec
        rts
l_fl_sv_clean_temp:
        jsr l_fl_scratch_temp
        sec
        rts
l_fl_sv_written:
        lda l_fl_had
        beq l_fl_sv_done
        ; the new text is safe: replace the old file with it
        lda #<l_fl_scratch_cmd
        ldx #>l_fl_scratch_cmd
        ldy #0
        jsr kst_name_raw
        lda l_fl_nm
        ldx l_fl_nm+1
        jsr kst_name_put
        tya
        jsr kst_command
        lda #<l_fl_rename_cmd
        ldx #>l_fl_rename_cmd
        ldy #0
        jsr kst_name_raw
        lda l_fl_nm
        ldx l_fl_nm+1
        jsr kst_name_put
        lda #<l_fl_equals
        ldx #>l_fl_equals
        jsr kst_name_raw
        lda #<l_fl_tempname
        ldx #>l_fl_tempname
        jsr kst_name_raw
        tya
        jsr kst_command
        cmp #20
        bcc l_fl_sv_done
        lda #<l_fl_renameerr
        ldx #>l_fl_renameerr
        ldy #MB_OK
        jsr tui_msgbox
        sec
        rts
l_fl_sv_done:
        lda #0
        sta ed_modified
        clc
        rts
l_fl_had:       .byte 0                 ; 1 = replacing a file by way of the temporary one
l_fl_tempname:  .null "MSEDITSAVE.TMP"
l_fl_scratch_cmd: .null "S0:"
l_fl_rename_cmd: .null "R0:"
l_fl_equals:    .null "="
l_fl_renameerr: .null "Your text is safe in MSEDITSAVE.TMP: rename failed"

; carry clear if the name being saved is the temporary name
l_fl_is_temp:
        lda l_fl_nm
        sta tui_str
        lda l_fl_nm+1
        sta tui_str+1
        ldy #0
-       lda (tui_str),y
        cmp l_fl_tempname,y
        bne l_fl_it_no
        cmp #0
        beq l_fl_it_yes
        iny
        bra -
l_fl_it_yes:
        clc
        rts
l_fl_it_no:
        sec
        rts

l_fl_scratch_temp:
        lda #<l_fl_tempname
        ldx #>l_fl_tempname
        jmp kst_remove

; A = byte for the file. Carry set = writing failed.
l_fl_putc:
        ldx l_fl_end
        sta KS_BUF,x
        inc l_fl_end
        lda l_fl_end
        cmp #255
        bcc +
        jmp l_fl_flush
+       clc
        rts
l_fl_flush:
        lda l_fl_end
        beq l_fl_fl_end
        sta kst_count
        jsr kst_write
        lda #0
        sta l_fl_end
        lda kst_st
        and #$BF
        beq l_fl_fl_end
        sec
        rts
l_fl_fl_end:
        clc
        rts

l_fl_suffix_none: .byte 0

;---------------------------------------------------------------------------------------
; settings: MSEDIT.CFG on drive 8, 7 bytes: "MED", format 1, text colours, scroll bars, tab stops
;---------------------------------------------------------------------------------------
L_CFG_LEN       = 7
l_fl_cfg_read:  .text "MSEDIT.CFG,S,R"
l_fl_cfg_rlen = * - l_fl_cfg_read
l_fl_cfg_write: .text "@0:MSEDIT.CFG,S,W"
l_fl_cfg_wlen = * - l_fl_cfg_write
l_fl_cfg_name:  .null "MSEDIT.CFG"
l_fl_cfg_magic: .text "MED", 1
l_fl_cfg_saved: .fill 3                 ; what the file holds, to write only when it changes

; The help file, into bank 1. Call at boot, after kst_capture. If it's missing the editor still
; runs, and Help says why it can't open.
ed_help_ok:     .byte 0
l_fl_help_name: .text "MSEDIT.HLP,P,R"
l_fl_help_nlen = * - l_fl_help_name

ed_load_help:
        ldx #l_fl_help_nlen - 1
-       lda l_fl_help_name,x
        sta kst_name,x
        dex
        bpl -
        lda #2
        sta kst_sa
        lda #l_fl_help_nlen
        jsr kst_open
        bcs l_fl_lh_done
        jsr kst_rewind
        lda #<ED_HELP_ORG
        sta ptr0
        lda #>ED_HELP_ORG
        sta ptr0+1
        lda #ED_HELP_BANK
        sta ptr0+2
        lda #0
        sta ptr0+3
-       jsr kst_getc
        bcs +
        ldz #0
        sta [ptr0],z
        lda #1
        sta ed_help_ok
        inc ptr0
        bne -
        inc ptr0+1
        bra -
+       jsr kst_close
l_fl_lh_done:
        jmp kst_status                  ; (clears a "file not found")

; Read them. Call at boot, after kst_capture: the KERNAL's own state is the safest time to use
; it, and no disk trouble here can stop the editor starting. A missing or damaged file just
; leaves the defaults.
ed_load_settings:
        ldx #l_fl_cfg_rlen - 1
-       lda l_fl_cfg_read,x
        sta kst_name,x
        dex
        bpl -
        lda #2
        sta kst_sa
        lda #l_fl_cfg_rlen
        jsr kst_open
        bcs l_fl_ls_done
        jsr kst_read
        jsr kst_close
        lda kst_count
        cmp #L_CFG_LEN
        bne l_fl_ls_done
        ldx #3
-       lda KS_BUF,x
        cmp l_fl_cfg_magic,x
        bne l_fl_ls_done
        dex
        bpl -
        ; colours: background 0-7
        lda KS_BUF+4
        bmi l_fl_ls_done
        ; scroll bars 0 or 1
        lda KS_BUF+5
        cmp #2
        bcs l_fl_ls_done
        ; tab stops 1-64
        lda KS_BUF+6
        beq l_fl_ls_done
        cmp #65
        bcs l_fl_ls_done
        sta ed_tabs
        lda KS_BUF+5
        sta ed_scrollbars
        lda KS_BUF+4
        sta ed_attr_text
        jsr ed_set_sel_attr
l_fl_ls_done:
        jsr l_fl_cfg_remember
        jmp kst_status                  ; (clears a "file not found")

l_fl_cfg_remember:
        lda ed_attr_text
        sta l_fl_cfg_saved
        lda ed_scrollbars
        sta l_fl_cfg_saved+1
        lda ed_tabs
        sta l_fl_cfg_saved+2
        rts

; Write them, if they've changed. A write-protected or full disk isn't worth an error box:
; the settings still apply until the editor exits.
ed_save_settings:
        lda ed_attr_text
        cmp l_fl_cfg_saved
        bne +
        lda ed_scrollbars
        cmp l_fl_cfg_saved+1
        bne +
        lda ed_tabs
        cmp l_fl_cfg_saved+2
        bne +
        rts
+       lda #8                          ; (always drive 8, whichever is in use)
        sta kst_dev
        ldx #l_fl_cfg_wlen - 1
-       lda l_fl_cfg_write,x
        sta kst_name,x
        dex
        bpl -
        lda #2
        sta kst_sa
        lda #l_fl_cfg_wlen
        jsr kst_open
        bcs l_fl_ss_failed
        ldx #3
-       lda l_fl_cfg_magic,x
        sta KS_BUF,x
        dex
        bpl -
        lda ed_attr_text
        sta KS_BUF+4
        lda ed_scrollbars
        sta KS_BUF+5
        lda ed_tabs
        sta KS_BUF+6
        lda #L_CFG_LEN
        sta kst_count
        jsr kst_write
        jsr kst_close
        jsr kst_status
        cmp #20
        bcs l_fl_ss_failed
        jsr l_fl_cfg_remember
        bra l_fl_ss_done
l_fl_ss_failed:
        lda #<l_fl_cfg_name             ; no half-written file left behind
        ldx #>l_fl_cfg_name
        jsr kst_remove
l_fl_ss_done:
        lda tfd_unit
        sta kst_dev
        rts

