;=======================================================================================
; edit/edit_plugin.asm - running plugins (src/plugin/msedit_api.inc). Resident: everything
; here runs while a plugin is in the window, except where it says otherwise.
;
;   ed_plugin_run   X = which command (from 0): put the window aside, load its plugin, call it,
;                   put the window back
;   pl_nfiles, pl_names        the plugin files found (edit_plugins.asm fills these)
;   pl_count, pl_menus, pl_descs, pl_cfile, pl_ck   their commands: each one's file and number
;=======================================================================================

PL_MAX          = 12
PL_NAME_LEN     = 17                    ; a file name and its 0
PL_MENU_LEN     = 25
PL_DESC_LEN     = 49
PL_SAVE         = $1A000                ; where the window goes meanwhile: bank 1 (with the font
                                        ;   image, which is only there while starting up)
TUI_FONT_IMAGE  = PL_SAVE               ; (lib/tui/tui_petscii.asm's default, $16000, is where
                                        ;   the help goes)
PL_WINDOW_LEN   = $C000 - plugin_window

        .cerror plugin_window > PLUGIN_BASE, "the resident code reaches into the plugins' space"
        .cerror PL_SAVE + PL_WINDOW_LEN > $1F800, "the window doesn't fit in bank 1"

        .section bss
pl_count:       .byte ?                 ; commands
pl_nfiles:      .byte ?
pl_cur:         .byte ?                 ; the file being run
pl_k:           .byte ?                 ; which of its commands
pl_entry:       .word ?
pl_cfile:       .fill PL_MAX
pl_ck:          .fill PL_MAX
pl_cursor:      .byte ?                 ; 1 = the line buffer holds the cursor's line
pl_olddev:      .byte ?
pl_l:           .word ?
pl_names:       .fill PL_MAX * PL_NAME_LEN
pl_menus:       .fill PL_MAX * PL_MENU_LEN
pl_descs:       .fill PL_MAX * PL_DESC_LEN
pl_items:       .fill PL_MAX * 7 + 2    ; the Plugins menu's items
        .send

l_pl_rd:        .null ",P,R"
l_pl_notfound:  .null "The plugin couldn't be loaded"
l_pl_toobig:    .null "The plugin is too big, or isn't one"

; A = which plugin: A/X = its file name
pl_name_of:
        tax
        lda #<pl_names
        sta pl_l
        lda #>pl_names
        sta pl_l+1
-       dex
        bmi +
        clc
        lda pl_l
        adc #PL_NAME_LEN
        sta pl_l
        bcc -
        inc pl_l+1
        bra -
+       lda pl_l
        ldx pl_l+1
        rts

; the window <-> bank 1
l_pl_swap_out:
        lda #<plugin_window
        sta ptr1
        lda #>plugin_window
        sta ptr1+1
        lda #0
        sta ptr1+2
        sta ptr1+3
        lda #<PL_SAVE
        sta ptr2
        lda #>PL_SAVE
        sta ptr2+1
        lda #`PL_SAVE
        sta ptr2+2
        lda #0
        sta ptr2+3
        bra l_pl_copy
l_pl_swap_in:
        lda #<PL_SAVE
        sta ptr1
        lda #>PL_SAVE
        sta ptr1+1
        lda #`PL_SAVE
        sta ptr1+2
        lda #0
        sta ptr1+3
        lda #<plugin_window
        sta ptr2
        lda #>plugin_window
        sta ptr2+1
        lda #0
        sta ptr2+2
        sta ptr2+3
l_pl_copy:
        lda #<PL_WINDOW_LEN
        sta tmp5
        lda #>PL_WINDOW_LEN
        sta tmp5+1
        jmp dma_copy_far

; ed_plugin_run's caller is in the window: it comes back only after the window has
ed_plugin_run:
        lda pl_cfile,x
        sta pl_cur
        lda pl_ck,x
        sta pl_k
        ; its entry: PLUGIN_BASE + 5 + 3 * k
        asl
        adc pl_k
        adc #<(PLUGIN_BASE + 5)
        sta pl_entry
        lda #>(PLUGIN_BASE + 5)
        adc #0
        sta pl_entry+1
        jsr ed_flush
        lda hx_on
        beq +
        jsr hx_leave                    ; (window code: before the swap)
+       jsr tui_cursor_off
        jsr l_pl_swap_out
        lda kst_dev
        sta pl_olddev
        lda #8
        sta kst_dev
        jsr l_pl_load
        bcs l_pl_failed
        lda #0
        sta pl_cursor
        jsr l_pl_call
        jsr ed_flush
        jsr l_pl_back
        ; the cursor's line may have moved or gone
        #CMP16 ed_line, buf_lines
        bcc +
        sec
        lda buf_lines
        sbc #1
        sta ed_line
        lda buf_lines+1
        sbc #0
        sta ed_line+1
+       lda ed_line
        ldx ed_line+1
        jsr buf_read
        lda #0
        sta ed_dirty
        rts
l_pl_call:
        jmp (pl_entry)
l_pl_failed:
        sta ed_err
        stx ed_err+1
l_pl_back:
        jsr l_pl_swap_in
        lda pl_olddev
        sta kst_dev
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
        jmp tui_menu_draw               ; (window code: it's back)

; the plugin's file -> PLUGIN_BASE. Carry set, A/X = a message, if that didn't work.
l_pl_load:
        lda pl_cur
        jsr pl_name_of
        ldy #0
        jsr kst_name_put
        lda #<l_pl_rd
        ldx #>l_pl_rd
        jsr kst_name_raw
        lda #2
        sta kst_sa
        tya
        jsr kst_open
        bcc +
        jsr kst_close
        lda #<l_pl_notfound
        ldx #>l_pl_notfound
        sec
        rts
+       jsr kst_rewind
        ; a PRG for PLUGIN_BASE. (A missing file opens all right: it's the first read that fails.)
        jsr kst_getc
        bcc +
        jsr kst_close
        lda #<l_pl_notfound
        ldx #>l_pl_notfound
        sec
        rts
+       cmp #<PLUGIN_BASE
        bne l_pl_ld_bad
        jsr kst_getc
        bcs l_pl_ld_bad
        cmp #>PLUGIN_BASE
        bne l_pl_ld_bad
        lda #<PLUGIN_BASE
        sta pl_p
        lda #>PLUGIN_BASE
        sta pl_p+1
        ldy #0
l_pl_ld_byte:
        jsr kst_getc
        bcs l_pl_ld_end
        ldy #0
        sta (pl_p),y
        inc pl_p
        bne l_pl_ld_byte
        inc pl_p+1
        lda pl_p+1
        cmp #>(PLUGIN_END + 1)
        bne l_pl_ld_byte
        ; full: there mustn't be more
        jsr kst_getc
        bcc l_pl_ld_bad
l_pl_ld_end:
        jsr kst_close
        ; the header, again: the file may have changed since the scan
        ldx #2
-       lda PLUGIN_BASE,x
        cmp l_pl_magic,x
        bne l_pl_ld_bad2
        dex
        bpl -
        lda PLUGIN_BASE + 3
        cmp #PLUGIN_API + 1
        bcs l_pl_ld_bad2
        lda pl_k
        cmp PLUGIN_BASE + 4
        bcs l_pl_ld_bad2
        lda pl_entry
        sta pl_p
        lda pl_entry+1
        sta pl_p+1
        ldy #0
        lda (pl_p),y
        cmp #$4C                        ; JMP
        bne l_pl_ld_bad2
        clc
        rts
l_pl_ld_bad:
        jsr kst_close
l_pl_ld_bad2:
        lda #<l_pl_toobig
        ldx #>l_pl_toobig
        sec
        rts
l_pl_magic:     .text "MSP"

;---------------------------------------------------------------------------------------
; the plugin interface (the table is in edit_api.asm)
;---------------------------------------------------------------------------------------
; the line buffer is about to be used for something other than the cursor's line
l_api_unload:
        lda pl_cursor
        beq +
        jsr ed_flush
        lda #0
        sta pl_cursor
+       rts

; A/X = a line: carry set unless it's one of the document's
l_api_line:
        sta pl_l
        stx pl_l+1
        jsr l_api_unload
        #CMP16 pl_l, buf_lines
        bcs +
        clc
+       rts

l_api_changed:
        lda #1
        sta ed_modified
        lda #RF_TEXT
        tsb ed_rf
        clc
        rts

api_read_line:
        jsr l_api_line
        bcs l_api_end
        lda pl_l
        ldx pl_l+1
        jsr buf_read
        clc
l_api_end:
        rts

api_write_line:
        jsr l_api_line
        bcs l_api_end
        lda pl_l
        ldx pl_l+1
        jsr buf_write
        jmp l_api_changed

api_insert_line:
        jsr l_api_line
        bcc +
        #CMP16 pl_l, buf_lines          ; (just past the end is all right)
        bne l_api_end
+       jsr buf_alloc
        bcs l_api_end
        sta l_ins_slot
        stx l_ins_slot+1
        jsr buf_write_slot
        lda pl_l
        ldx pl_l+1
        jsr buf_insert
        jmp l_api_changed

api_delete_line:
        jsr l_api_line
        bcs l_api_end
        lda buf_lines+1
        bne +
        lda buf_lines
        cmp #1
        bne +
        ; the only line: it's emptied
        lda #0
        sta ed_buf
        tax
        jsr buf_write
        jmp l_api_changed
+       lda #1
        sta l_buf_n
        lda #0
        sta l_buf_n+1
        lda pl_l
        ldx pl_l+1
        jsr buf_free_lines
        lda pl_l
        ldx pl_l+1
        jsr buf_remove
        jmp l_api_changed

api_new_doc:
        lda #0
        sta pl_cursor
        jsr ed_new_doc
        lda #0
        sta ed_name
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
        rts

api_goto:
        phy
        pha
        phx
        jsr l_api_unload
        jsr ed_sel_clear
        plx
        pla
        jsr ed_goto_clamped
        ply
        sty ed_col
        lda #1
        sta pl_cursor
        rts

; the cursor's line, in the line buffer
l_api_cursor:
        lda pl_cursor
        bne +
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        lda #1
        sta pl_cursor
+       rts

api_type:
        pha
        jsr l_api_cursor
        pla
        jsr ed_typed_byte
        jsr ed_type
        jmp l_api_changed

api_newline:
        jsr l_api_cursor
        jsr ed_enter
        jmp l_api_changed
