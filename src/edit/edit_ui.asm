;=======================================================================================
; edit/edit_ui.asm - the application: menus and dialogs as data, and the main loop that
; turns keyboard and mouse events into commands.
;=======================================================================================

; command ids (0 means nothing chosen)
CMD_NEW         = 1
CMD_OPEN        = 2
CMD_SAVE        = 3
CMD_SAVEAS      = 4
CMD_PRINT       = 5
CMD_EXIT        = 6
CMD_CUT         = 7
CMD_COPY        = 8
CMD_PASTE       = 9
CMD_CLEAR       = 10
CMD_FIND        = 11
CMD_REPEAT      = 12
CMD_CHANGE      = 13
CMD_DISPLAY     = 14
CMD_STARTED     = 15
CMD_KEYBOARD    = 16
CMD_ABOUT       = 17
CMD_SELALL      = 18
CMD_CHARMAP     = 19
CMD_FORMAT      = 20
CMD_CASE        = 21
CMD_HEX         = 22
CMD_UNDO        = 23
CMD_REDO        = 24
CMD_GOTO        = 25
CMD_STATS       = 26
CMD_PLUGIN      = 27                    ; to 38: the plugins (PL_MAX)

ed_menus:
        .word l_u_mfile
        .byte 2
        .word l_u_file_items
        .byte 0
        .word l_u_medit
        .byte 8
        .word l_u_edit_items
        .byte 6
        .word l_u_msearch
        .byte 15
        .word l_u_search_items
        .byte 13
        .word l_u_moptions
        .byte 24
        .word l_u_options_items
        .byte 22
l_u_menu_plugins:                       ; (edit_plugins.asm puts Help here if there are none)
        .word l_u_mplugins
        .byte 34
        .word pl_items
        .byte 32
l_u_menu_help:
        .word l_u_mhelp
        .byte 74
        .word l_u_help_items
        .byte 62
        .word 0

l_u_mfile:      .null "&File"
l_u_medit:      .null "&Edit"
l_u_msearch:    .null "&Search"
l_u_moptions:   .null "&Options"
l_u_mhelp:      .null "&Help"
l_u_mplugins:   .null "&Plugins"

ITEM    .macro text, short, desc, id
        .word \text, \short, \desc
        .byte \id
        .endmacro
DIVIDER .macro
        .word 1, 0, 0
        .byte 0
        .endmacro

l_u_file_items:
        #ITEM l_u_i_new, 0, l_u_d_new, CMD_NEW
        #ITEM l_u_i_open, 0, l_u_d_open, CMD_OPEN
        #ITEM l_u_i_save, 0, l_u_d_save, CMD_SAVE
        #ITEM l_u_i_saveas, 0, l_u_d_saveas, CMD_SAVEAS
        #DIVIDER
        #ITEM l_u_i_print, 0, l_u_d_print, CMD_PRINT
        #DIVIDER
        #ITEM l_u_i_exit, 0, l_u_d_exit, CMD_EXIT
        .word 0
l_u_edit_items:
        #ITEM l_u_i_undo, l_u_s_undo, l_u_d_undo, CMD_UNDO
        #ITEM l_u_i_redo, l_u_s_redo, l_u_d_redo, CMD_REDO
        #DIVIDER
        #ITEM l_u_i_cut, l_u_s_cut, l_u_d_cut, CMD_CUT
        #ITEM l_u_i_copy, l_u_s_copy, l_u_d_copy, CMD_COPY
        #ITEM l_u_i_paste, l_u_s_paste, l_u_d_paste, CMD_PASTE
        #ITEM l_u_i_clear, l_u_s_clear, l_u_d_clear, CMD_CLEAR
        #DIVIDER
        #ITEM l_u_i_selall, l_u_s_selall, l_u_d_selall, CMD_SELALL
        #ITEM l_u_i_charmap, l_u_s_charmap, l_u_d_charmap, CMD_CHARMAP
        #DIVIDER
        #ITEM l_u_i_case, 0, l_u_d_case, CMD_CASE
        #ITEM l_u_i_hex, l_u_s_hex, l_u_d_hex, CMD_HEX
        .word 0
l_u_search_items:
        #ITEM l_u_i_find, 0, l_u_d_find, CMD_FIND
        #ITEM l_u_i_repeat, l_u_s_repeat, l_u_d_repeat, CMD_REPEAT
        #ITEM l_u_i_change, 0, l_u_d_change, CMD_CHANGE
        #DIVIDER
        #ITEM l_u_i_goto, l_u_s_goto, l_u_d_goto, CMD_GOTO
        .word 0
l_u_options_items:
        #ITEM l_u_i_display, 0, l_u_d_display, CMD_DISPLAY
        #ITEM l_u_i_format, 0, l_u_d_format, CMD_FORMAT
        #ITEM l_u_i_stats, 0, l_u_d_stats, CMD_STATS
        .word 0
l_u_help_items:
        #ITEM l_u_i_started, 0, l_u_d_started, CMD_STARTED
        #ITEM l_u_i_keyboard, 0, l_u_d_keyboard, CMD_KEYBOARD
        #DIVIDER
        #ITEM l_u_i_about, 0, l_u_d_about, CMD_ABOUT
        .word 0

l_u_i_new:      .null "&New"
l_u_i_open:     .null "&Open..."
l_u_i_save:     .null "&Save"
l_u_i_saveas:   .null "Save &As..."
l_u_i_print:    .null "&Print..."
l_u_i_exit:     .null "E&xit"
l_u_i_cut:      .null "Cu&t"
l_u_i_copy:     .null "&Copy"
l_u_i_paste:    .null "&Paste"
l_u_i_clear:    .null "Cl&ear"
l_u_i_charmap:  .null "&Insert Character..."
l_u_s_charmap:  .null "MEGA+I"
l_u_d_charmap:  .null "Picks a character from a table of them all"
l_u_i_format:   .null "Text &Format..."
l_u_i_stats:    .null "&Statistics..."
l_u_d_stats:    .null "Counts the lines, words and characters"
l_u_d_format:   .null "Chooses ASCII or PETSCII for this document"
l_u_i_selall:   .null "Select &All"
l_u_s_selall:   .null "MEGA+A"
l_u_d_selall:   .null "Selects the whole document"
l_u_i_case:     .null "C&hange Case..."
l_u_d_case:     .null "Changes the case of the selected text"
l_u_i_undo:     .null "&Undo"
l_u_s_undo:     .null "MEGA+Z"
l_u_d_undo:     .null "Takes back the last change"
l_u_i_redo:     .null "&Redo"
l_u_s_redo:     .null "MEGA+Y"
l_u_d_redo:     .null "Puts back what Undo took back"
l_u_i_hex:      .null "He&x Editor"
l_u_s_hex:      .null "MEGA+B"
l_u_d_hex:      .null "Switches between the text and hex editors"
l_u_s_cut:      .null "MEGA+X"
l_u_s_copy:     .null "MEGA+C"
l_u_s_paste:    .null "MEGA+V"
l_u_s_clear:    .null "DEL"
l_u_i_find:     .null "&Find..."
l_u_i_repeat:   .null "&Repeat Last Find"
l_u_s_repeat:   .null "F3"
l_u_i_change:   .null "&Change..."
l_u_i_goto:     .null "&Go To Line..."
l_u_s_goto:     .null "MEGA+G"
l_u_d_goto:     .null "Jumps to a line, or in the hex editor to an offset"
l_u_i_display:  .null "&Display..."
l_u_i_started:  .null "&Getting Started"
l_u_i_keyboard: .null "&Keyboard"
l_u_i_about:    .null "&About..."
l_u_d_new:      .null "Starts a new, empty document"
l_u_d_open:     .null "Loads a file from disk"
l_u_d_save:     .null "Writes the document to its file"
l_u_d_saveas:   .null "Writes the document under a new name"
l_u_d_print:    .null "Sends the document or the selection to a printer"
l_u_d_exit:     .null "Leaves the editor for BASIC"
l_u_d_cut:      .null "Moves the selection to the clipboard"
l_u_d_copy:     .null "Puts a copy of the selection on the clipboard"
l_u_d_paste:    .null "Inserts the clipboard at the cursor"
l_u_d_clear:    .null "Removes the selection, leaving the clipboard alone"
l_u_d_find:     .null "Looks for some text"
l_u_d_repeat:   .null "Looks for the same text again"
l_u_d_change:   .null "Replaces text with other text"
l_u_d_display:  .null "Sets the colours, scroll bars and tab stops"
l_u_d_started:  .null "How to use the editor and its help"
l_u_d_keyboard: .null "Lists the keys for moving and editing"
l_u_d_about:    .null "Shows the version"

;---------------------------------------------------------------------------------------
; dialogs
;---------------------------------------------------------------------------------------
l_u_help:       .null "Help"

; welcome
l_u_welcome_dlg:
        #DLG 10, 54, 0, 0
        #DLG_LABEL 2, DLG_AUTO, l_u_w1
        #DLG_LABEL 4, DLG_AUTO, l_u_w2
        #DLG_HLINE 6
        #DLG_BUTTON 7, DLG_AUTO, l_u_w3, ID_OK, 1
        #DLG_BUTTON 7, DLG_AUTO, l_u_w4, 2
        #DLG_END
l_u_w1:         .null "Welcome to MSEdit"
l_u_w2:         .null "A text editor for the MEGA65"
l_u_w3:         .null "RETURN: Quick guide"
l_u_w4:         .null "ESC: Start editing"

; about
l_u_about_dlg:
        #DLG 9, 44, 0, 0
        #DLG_LABEL 2, DLG_AUTO, l_u_a1
        #DLG_LABEL 3, DLG_AUTO, l_u_a2
        #DLG_HLINE 5
        #DLG_BUTTON 6, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_END
l_u_a1:         .null "MSEdit"
l_u_a2:         .null "Version 1.0, text in attic RAM"

; find
l_u_find_dlg:
        #DLG 10, 66, l_u_t_find, 0
        #DLG_LABEL 2, 2, l_u_findwhat
        #DLG_TEXT 2, 14, 48, ed_find, 127, 0
        #DLG_CHECK 4, 6, l_u_matchcase, ed_find_case
        #DLG_CHECK 4, 40, l_u_wholeword, ed_find_word
        #DLG_HLINE 6
        #DLG_BUTTON 7, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_BUTTON 7, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_u_t_find:     .null "Find"
l_u_findwhat:   .null "Find What:"
l_u_matchcase:  .null "Match Upper/Lowercase"
l_u_wholeword:  .null "Whole Word"

; change
ID_VERIFY       = 1
ID_ALL          = 2
l_u_change_dlg:
        #DLG 14, 66, l_u_t_change, 0
        #DLG_LABEL 2, 2, l_u_findwhat
        #DLG_TEXT 2, 14, 48, ed_find, 127, 0
        #DLG_LABEL 5, 2, l_u_changeto
        #DLG_TEXT 5, 14, 48, ed_repl, 127, 0
        #DLG_CHECK 8, 6, l_u_matchcase, ed_find_case
        #DLG_CHECK 8, 40, l_u_wholeword, ed_find_word
        #DLG_HLINE 10
        #DLG_BUTTON 11, DLG_AUTO, l_u_verify, ID_VERIFY, 1
        #DLG_BUTTON 11, DLG_AUTO, l_u_all, ID_ALL
        #DLG_BUTTON 11, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_u_t_change:   .null "Change"
l_u_changeto:   .null "Change To:"
l_u_verify:     .null "Find and Verify"
l_u_all:        .null "Change All"

; a match to confirm
ID_DOCHANGE     = 1
ID_SKIP         = 2
l_u_verify_dlg:
        #DLG 7, 44, l_u_t_change, 0
        #DLG_LABEL 2, DLG_AUTO, l_u_v1
        #DLG_HLINE 3
        #DLG_BUTTON 4, DLG_AUTO, l_u_v_change, ID_DOCHANGE, 1
        #DLG_BUTTON 4, DLG_AUTO, l_u_v_skip, ID_SKIP
        #DLG_BUTTON 4, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_u_v1:         .null "Change this occurrence?"
l_u_v_change:   .null "Change"
l_u_v_skip:     .null "Skip"
l_u_done:       .null "Change complete"
l_u_notfound:   .null "Match not found"

; display
l_u_display_dlg:
        #DLG 22, 58, l_u_t_display, l_u_display_hook
        #DLG_FRAME 1, 2, 13, 54, l_u_t_colors
        #DLG_LABEL 2, 28, l_u_fore
        #DLG_LABEL 2, 42, l_u_back
        #DLG_LIST 4, 28, 11, 8, l_u_fg_item, l_u_fg_state
        #DLG_LIST 4, 42, 11, 8, l_u_bg_item, l_u_bg_state
        #DLG_FRAME 14, 2, 4, 54, l_u_t_opts
        #DLG_CHECK 15, 6, l_u_scrollbars, l_u_sb_var
        #DLG_LABEL 15, 32, l_u_tabstops
        #DLG_TEXT 15, 44, 3, l_u_tabtext, 2, 0
        #DLG_HLINE 18
        #DLG_BUTTON 19, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_BUTTON 19, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_u_t_display:  .null "Display"
l_u_t_colors:   .null "Colours"
l_u_t_opts:     .null "Display Options"
l_u_fore:       .null "Foreground"
l_u_back:       .null "Background"
l_u_scrollbars: .null "Scroll Bars"
l_u_tabstops:   .null "Tab Stops:"
        .section bss
l_u_tabtext:    .fill 4
        .send
l_u_sb_var:     .byte 1
l_u_fg_state:   .word 16, 0, 7
l_u_bg_state:   .word 8, 0, 1
l_u_col_names:
        .word l_u_c0, l_u_c1, l_u_c2, l_u_c3, l_u_c4, l_u_c5, l_u_c6, l_u_c7
        .word l_u_c8, l_u_c9, l_u_c10, l_u_c11, l_u_c12, l_u_c13, l_u_c14, l_u_c15
l_u_c0:         .null "Black"
l_u_c1:         .null "Blue"
l_u_c2:         .null "Green"
l_u_c3:         .null "Cyan"
l_u_c4:         .null "Red"
l_u_c5:         .null "Magenta"
l_u_c6:         .null "Brown"
l_u_c7:         .null "Grey"
l_u_c8:         .null "Dark grey"
l_u_c9:         .null "L.blue"
l_u_c10:        .null "L.green"
l_u_c11:        .null "L.cyan"
l_u_c12:        .null "L.red"
l_u_c13:        .null "L.magenta"
l_u_c14:        .null "Yellow"
l_u_c15:        .null "White"

l_u_fg_item:
l_u_bg_item:
        asl
        tax
        lda l_u_col_names,x
        pha
        lda l_u_col_names+1,x
        tax
        pla
        rts

;---------------------------------------------------------------------------------------
; dialog hooks
;---------------------------------------------------------------------------------------
; show the chosen colours on the sample
l_u_display_hook:
        cmp #DH_LIST
        beq +
        cmp #DH_INIT
        bne ++
+       jsr l_u_paint_sample
+       clc
        rts
l_u_paint_sample:
        lda l_u_bg_state+4
        asl
        asl
        asl
        asl
        ora l_u_fg_state+4
        jsr tui_setattr
        clc
        lda l_dl_top
        adc #6
        tax
        clc
        lda l_dl_left
        adc #5
        tay
        jsr tui_goto
        lda #<l_u_sample2
        ldx #>l_u_sample2
        jsr tui_puts
        clc
        lda l_dl_top
        adc #7
        tax
        clc
        lda l_dl_left
        adc #5
        tay
        jsr tui_goto
        lda #<l_u_sample3
        ldx #>l_u_sample3
        jmp tui_puts
l_u_sample2:    .null " The colours of  "
l_u_sample3:    .null " the text window "

;---------------------------------------------------------------------------------------
; commands
;---------------------------------------------------------------------------------------
; A = a command id
ed_command:
        cmp #0
        bne +
        rts
+       sta l_u_cmd_id
        cmp #CMD_PLUGIN
        bcc +
        sbc #CMD_PLUGIN
        tax
        jmp ed_plugin_run
+       dec a
        asl
        tax
        jsr l_u_cmd_go
        ; the hex editor keeps a count of the document's bytes
        lda hx_on
        beq +
        jmp hx_resync
+       rts
l_u_cmd_go:
        jmp (l_u_cmds,x)
l_u_cmd_id:     .byte 0
l_u_cmds:
        .word cmd_new, cmd_open, cmd_save, cmd_saveas, cmd_print, cmd_exit
        .word cmd_cut, cmd_copy, cmd_paste, cmd_clear
        .word cmd_find, cmd_repeat, cmd_change
        .word cmd_display, cmd_started, cmd_keyboard, cmd_about
        .word ed_select_all, ed_insert_char, ed_format_dialog, ed_change_case, hx_toggle, ed_undo, ed_redo, cmd_goto, ed_stats

cmd_cut:        jmp ed_cut
cmd_copy:
        jsr ed_copy
        rts
cmd_paste:      jmp ed_paste
cmd_clear:      jmp ed_sel_delete

; an unsaved document: offer to save. Carry set = stay where we are.
ed_confirm_save:
        lda ed_dirty
        ora ed_modified
        bne +
        clc
        rts
+       lda #<l_u_notsaved
        ldx #>l_u_notsaved
        ldy #MB_YESNOCANCEL
        jsr tui_msgbox
        cmp #ID_YES
        bne +
        jmp cmd_save                    ; carry set if the save failed or was cancelled
+       cmp #ID_NO
        bne +
        clc
        rts
+       sec
        rts
l_u_notsaved:   .null "Loaded file is not saved. Save it now?"

cmd_new:
        jsr ed_confirm_save
        bcs +
        jsr ed_new_doc
        lda #0
        sta ed_name
        ; a new document is PETSCII, upper and lower case, with CR line ends
        lda #1
        sta doc_eol
        sta doc_pet
        sta tui_pet_set
+       rts

cmd_exit:
        jsr ed_confirm_save
        bcs +
        jsr tui_cursor_off
        jmp kst_to_basic
+       rts

; the document now belongs to the current drive and directory
l_u_doc_here:
        lda tfd_unit
        sta tfd_home_unit
        lda #0
        sta tfd_moved
        rts

cmd_open:
        jsr ed_confirm_save
        bcs l_u_co_end
        lda #'*'
        sta tfd_name
        lda #0
        sta tfd_name+1
        lda #0
        jsr tui_file_dialog
        cmp #ID_OK
        bne l_u_co_end
        lda #<tfd_name
        ldx #>tfd_name
        jsr ed_load_file
        bcc +
        lda tfd_start_unit              ; it didn't load: the document is still from there
        jsr tfd_set_unit
        bra l_u_co_end
+       jsr l_u_doc_here
        ldy #0
-       lda tfd_name,y
        sta ed_name,y
        beq +
        iny
        cpy #TFD_NAME_LEN
        bne -
        lda #0
        sta ed_name,y
+
l_u_co_end:
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
        rts

cmd_save:
        lda ed_name
        beq l_u_cs_ask
        lda tfd_moved                    ; browsing has moved the drive: ask where
        beq +
l_u_cs_ask:
        jmp cmd_saveas
+       lda #<ed_name
        ldx #>ed_name
        jmp ed_save_file

; carry set = cancelled or failed
cmd_saveas:
        ldy #0
-       lda ed_name,y
        sta tfd_name,y
        beq +
        iny
        bra -
+       lda #1
        jsr tui_file_dialog
        cmp #ID_OK
        beq +
        sec
        rts
+       ; replace an existing file only if asked to, unless it's this one already
        lda tfd_moved
        bne l_u_sa_check                ; (the same name, somewhere else, is another file)
        lda tfd_unit
        cmp tfd_home_unit
        bne l_u_sa_check
        lda #<tfd_name
        ldx #>tfd_name
        jsr l_u_same_name
        bcc l_u_sa_write
l_u_sa_check:
        lda #<tfd_name
        ldx #>tfd_name
        jsr kst_exists
        bcs l_u_sa_write
        lda #<l_u_replace
        ldx #>l_u_replace
        ldy #MB_YESNOCANCEL
        jsr tui_msgbox
        cmp #ID_YES
        beq l_u_sa_write
        lda tfd_start_unit
        jsr tfd_set_unit
        sec
        rts
l_u_sa_write:
        lda #<tfd_name
        ldx #>tfd_name
        jsr ed_save_file
        bcc +
        lda tfd_start_unit
        jsr tfd_set_unit
        sec
        rts
+       jsr l_u_doc_here
        ldy #0
-       lda tfd_name,y
        sta ed_name,y
        beq l_u_sa_ok
        iny
        cpy #TFD_NAME_LEN
        bne -
        lda #0
        sta ed_name,y
l_u_sa_ok:
        clc
        rts
l_u_replace:    .null "That file exists. Replace it?"

; carry clear if the string at A/X is the document's name
l_u_same_name:
        sta tui_str
        stx tui_str+1
        ldy #0
-       lda (tui_str),y
        cmp ed_name,y
        bne +
        cmp #0
        beq l_u_sn_yes
        iny
        bra -
+       sec
        rts
l_u_sn_yes:
        clc
        rts

; the selection, or the word at the cursor, goes into the find text
ed_seed_find:
        jsr ed_sel_norm
        bcs l_u_sf_word
        ; a selection on one line only
        #CMP16 s0l, s1l
        bne l_u_sf_end
        ldx s0c
        ldy #0
-       cpx s1c
        bcs l_u_sf_term
        jsr ed_char_at
        bcc l_u_sf_term
        jsr ed_shown_byte
        sta ed_find,y
        inx
        iny
        bpl -
        dey
l_u_sf_term:
        lda #0
        sta ed_find,y
l_u_sf_end:
        rts
l_u_sf_word:
        ldx ed_col
        jsr ed_char_at
        bcc l_u_sf_end
        jsr ed_is_word
        bcc l_u_sf_end
-       cpx #0
        beq +
        lda ed_buf,x
        jsr ed_is_word
        bcc +
        dex
        bra -
+       ldy #0
-       jsr ed_char_at
        bcc l_u_sf_term
        jsr ed_is_word
        bcc l_u_sf_term
        jsr ed_shown_byte
        sta ed_find,y
        inx
        iny
        bpl -
        dey
        bra l_u_sf_term

; Search > Go To Line: a line number, or in the hex editor an offset in hex
l_u_goto_dlg:
        #DLG 8, 38, l_u_t_goto, 0
        #DLG_LABEL 2, 4, l_u_g_line
        #DLG_TEXT 2, 18, 8, l_u_g_buf, 5
        #DLG_HLINE 4
        #DLG_BUTTON 5, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_BUTTON 5, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_u_goto_hex_dlg:
        #DLG 8, 38, l_u_t_goto_hex, 0
        #DLG_LABEL 2, 4, l_u_g_off
        #DLG_TEXT 2, 18, 8, l_u_g_buf, 6
        #DLG_HLINE 4
        #DLG_BUTTON 5, DLG_AUTO, l_u_ok, ID_OK, 1
        #DLG_BUTTON 5, DLG_AUTO, l_u_cancel, 0
        #DLG_END
l_u_t_goto:     .null "Go To Line"
l_u_t_goto_hex: .null "Go To Offset"
l_u_g_line:     .null "Line number:"
l_u_g_off:      .null "Offset (hex):"
l_u_g_bad:      .null "That isn't a number"
        .section bss
l_u_g_buf:      .fill 7
        .send
        .section bss
l_u_g_v:        .fill 3
        .send
l_u_g_base:     .byte 10

cmd_goto:
        lda #0
        sta l_u_g_buf
        lda hx_on
        bne +
        lda #10
        sta l_u_g_base
        lda #<l_u_goto_dlg
        ldx #>l_u_goto_dlg
        bra l_u_gt_ask
+       lda #16
        sta l_u_g_base
        lda #<l_u_goto_hex_dlg
        ldx #>l_u_goto_hex_dlg
l_u_gt_ask:
        jsr tui_dialog
        cmp #ID_OK
        bne l_u_gt_end
        lda l_u_g_buf
        beq l_u_gt_end
        ; value = value * base + digit
        lda #0
        sta l_u_g_v
        sta l_u_g_v+1
        sta l_u_g_v+2
        sta MULTINA+3
        sta MULTINB+1
        sta MULTINB+2
        sta MULTINB+3
        ldx #0
l_u_gt_digit:
        lda l_u_g_buf,x
        beq l_u_gt_go
        cmp #'0'
        bcc l_u_gt_bad
        cmp #'9' + 1
        bcc l_u_gt_num
        ora #$20                        ; (either case)
        cmp #'a'
        bcc l_u_gt_bad
        cmp #'f' + 1
        bcs l_u_gt_bad
        sec
        sbc #'a' - 10 - '0'
l_u_gt_num:
        sec
        sbc #'0'
        cmp l_u_g_base
        bcs l_u_gt_bad
        pha
        lda l_u_g_v
        sta MULTINA
        lda l_u_g_v+1
        sta MULTINA+1
        lda l_u_g_v+2
        sta MULTINA+2
        lda l_u_g_base
        sta MULTINB
        pla
        clc
        adc MULTOUT
        sta l_u_g_v
        lda MULTOUT+1
        adc #0
        sta l_u_g_v+1
        lda MULTOUT+2
        adc #0
        sta l_u_g_v+2
        inx
        bra l_u_gt_digit
l_u_gt_bad:
        lda #<l_u_g_bad
        sta ed_err
        lda #>l_u_g_bad
        sta ed_err+1
l_u_gt_end:
        rts
l_u_gt_go:
        lda hx_on
        beq l_u_gt_line
        lda l_u_g_v
        sta hx_off
        lda l_u_g_v+1
        sta hx_off+1
        lda l_u_g_v+2
        sta hx_off+2
        jsr hx_clamp
        jmp hx_moved
l_u_gt_line:
        jsr ed_sel_clear
        ; numbered from 1. 0 is the first line too, and too big is the last.
        lda l_u_g_v+2
        beq +
        lda #$FF
        sta l_u_g_v
        sta l_u_g_v+1
+       lda l_u_g_v
        ora l_u_g_v+1
        beq l_u_gt_at
        sec
        lda l_u_g_v
        sbc #1
        sta l_u_g_v
        lda l_u_g_v+1
        sbc #0
        sta l_u_g_v+1
l_u_gt_at:
        lda l_u_g_v
        ldx l_u_g_v+1
        jsr ed_goto_clamped
        lda #0
        sta ed_col
        rts

cmd_find:
        jsr ed_seed_find
        lda #<l_u_find_dlg
        ldx #>l_u_find_dlg
        jsr tui_dialog
        cmp #ID_OK
        beq +
        rts
+       lda ed_line
        sta l_f_line
        lda ed_line+1
        sta l_f_line+1
        lda ed_col
        sta l_f_col
        lda #1
        sta l_f_wrap
        jsr ed_find_run
        bcc +
        jmp l_u_say_notfound
+       rts

cmd_repeat:
        lda ed_find
        bne +
        jmp cmd_find
+       jsr ed_find_next
        bcc +
        jmp l_u_say_notfound
+       rts

l_u_say_notfound:
        jsr ed_refresh
        lda #<l_u_notfound
        ldx #>l_u_notfound
        ldy #MB_OK
        jmp tui_msgbox

cmd_change:
        jsr ed_seed_find
        lda #<l_u_change_dlg
        ldx #>l_u_change_dlg
        jsr tui_dialog
        cmp #ID_ALL
        bne +
        jmp l_u_change_all
+       cmp #ID_VERIFY
        beq +
        rts
+       ; find and verify: from the cursor to the end of the document
        lda ed_line
        sta l_f_line
        lda ed_line+1
        sta l_f_line+1
        lda ed_col
        sta l_f_col
        lda #0
        sta l_f_wrap
        sta l_u_changed
l_u_cv_loop:
        jsr ed_find_run
        bcs l_u_cv_end
        ; show it
        jsr ed_refresh
        lda #<l_u_verify_dlg
        ldx #>l_u_verify_dlg
        jsr tui_dialog
        cmp #ID_DOCHANGE
        bne l_u_cv_notchange
        jsr ed_replace_sel
        bcs l_u_cv_skip                 ; it wouldn't fit: go on past it
        lda #1
        sta l_u_changed
        bra l_u_cv_next
l_u_cv_notchange:
        cmp #ID_SKIP
        bne l_u_cv_cancel
l_u_cv_skip:
        jsr ed_sel_clear
        inc ed_col                      ; past this one
l_u_cv_next:
        jsr ed_flush
        lda ed_line
        sta l_f_line
        lda ed_line+1
        sta l_f_line+1
        lda ed_col
        sta l_f_col
        bra l_u_cv_loop
l_u_cv_cancel:
        jmp ed_sel_clear
l_u_cv_end:
        lda l_u_changed
        bne l_u_say_done
        jmp l_u_say_notfound
l_u_say_done:
        jsr ed_refresh
        lda #<l_u_done
        ldx #>l_u_done
        ldy #MB_OK
        jmp tui_msgbox
l_u_changed:    .byte 0

; change all: from the top, no questions
l_u_change_all:
        lda #0
        sta l_f_line
        sta l_f_line+1
        sta l_f_col
        sta l_f_wrap
        sta l_u_changed
l_u_ca_loop:
        jsr ed_find_run
        bcs l_u_cv_end
        jsr ed_replace_sel
        bcc +
        jsr ed_sel_clear                ; it wouldn't fit: go on past it, or this never ends
        inc ed_col
        bra l_u_ca_next
+       lda #1
        sta l_u_changed
l_u_ca_next:
        jsr ed_flush
        lda ed_line
        sta l_f_line
        lda ed_line+1
        sta l_f_line+1
        lda ed_col
        sta l_f_col
        bra l_u_ca_loop

cmd_display:
        ; load the dialog from the current settings
        lda ed_attr_text
        and #$0F
        sta l_u_fg_state+4
        lda ed_attr_text
        lsr
        lsr
        lsr
        lsr
        and #7
        sta l_u_bg_state+4
        lda #0
        sta l_u_fg_state+2
        sta l_u_bg_state+2
        lda ed_scrollbars
        sta l_u_sb_var
        lda ed_tabs
        jsr l_u_tab_to_text
        lda #<l_u_display_dlg
        ldx #>l_u_display_dlg
        jsr tui_dialog
        cmp #ID_OK
        bne l_u_cd_end
        ; attributes
        lda l_u_bg_state+4
        asl
        asl
        asl
        asl
        ora l_u_fg_state+4
        sta ed_attr_text
        jsr ed_set_sel_attr
        lda l_u_sb_var
        sta ed_scrollbars
        jsr l_u_text_to_tab
        jsr ed_save_settings
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
l_u_cd_end:
        rts

; A = 1-99 -> text
l_u_tab_to_text:
        ldx #0
-       cmp #10
        bcc +
        sbc #10
        inx
        bra -
+       ldy #0
        cpx #0
        beq +
        pha
        txa
        ora #'0'
        sta l_u_tabtext,y
        iny
        pla
+       ora #'0'
        sta l_u_tabtext,y
        iny
        lda #0
        sta l_u_tabtext,y
        rts
l_u_text_to_tab:
        lda #0
        sta l_u_t
        ldy #0
-       lda l_u_tabtext,y
        beq l_u_tt_end
        sec
        sbc #'0'
        bcc l_u_tt_end
        cmp #10
        bcs l_u_tt_end
        pha
        lda l_u_t
        asl
        asl
        adc l_u_t
        asl
        sta l_u_t
        pla
        clc
        adc l_u_t
        sta l_u_t
        iny
        bra -
l_u_tt_end:
        lda l_u_t
        beq +                           ; nonsense keeps the old value
        cmp #65
        bcs +
        sta ed_tabs
+       rts
l_u_t:          .byte 0

cmd_started:
        ldy #HT_START
        bra l_u_help_go
cmd_keyboard:
        ldy #HT_KEYS
l_u_help_go:
        lda ed_help_ok
        bne +
        lda #<l_u_nohelp
        ldx #>l_u_nohelp
        ldy #MB_OK
        jmp tui_msgbox
+       lda #ED_HELP_BANK
        sta tui_help_bank
        lda #<ED_HELP_ORG
        ldx #>ED_HELP_ORG
        jsr tui_help
        lda #RF_FRAME | RF_TEXT
        tsb ed_rf
        rts
l_u_nohelp:     .null "Help needs the file MSEDIT.HLP on drive 8"
cmd_about:
        lda #<l_u_about_dlg
        ldx #>l_u_about_dlg
        jmp tui_dialog

;---------------------------------------------------------------------------------------
; the main loop
;---------------------------------------------------------------------------------------
ed_main:
        jsr buf_init
        jsr ed_new_doc
        jsr ed_plugins_scan
        lda #<ed_menus
        ldx #>ed_menus
        jsr tui_menu_init
        lda #<ed_menu_status
        sta tui_menu_status
        lda #>ed_menu_status
        sta tui_menu_status+1
        jsr tui_menu_draw
        jsr ed_refresh
        ; the welcome box
        lda #<l_u_welcome_dlg
        ldx #>l_u_welcome_dlg
        jsr tui_dialog
        cmp #ID_OK
        bne ed_loop
        ldy #HT_GUIDE
        jsr l_u_help_go
ed_loop:
        jsr ue_after
        jsr ed_report
        jsr ed_update_menu
        jsr ed_refresh
ed_loop_noref:
        jsr tui_wait_event
        jsr ue_event
        cmp #EV_KEY
        bne +
        jsr ed_key
        bra ed_loop
+       cmp #EV_DOWN
        bne +
        jsr ed_m_down
        bra ed_loop
+       cmp #EV_DRAG
        bne +
        jsr ed_m_drag
        bra ed_loop
+       cmp #EV_UP
        bne +
        jsr ed_m_up
        bra ed_loop_noref
+       cmp #EV_REPEAT
        bne +
        jsr ed_m_repeat
        bra ed_loop
+       cmp #EV_RDOWN
        bne ed_loop_noref
        jsr cmd_started
        bra ed_loop

; a message left by an editing operation
ed_report:
        lda ed_err+1
        beq +
        ldx ed_err+1
        lda ed_err
        ldy #0
        sty ed_err+1
        ldy #MB_OK
        jmp tui_msgbox
+       rts

; grey out what can't be done now
ed_update_menu:
        ldx #1
        jsr ed_sel_norm
        bcc +
        ldx #1                          ; no selection
        bra ++
+       ldx #0
+       stx tui_menu_off + CMD_CUT
        stx tui_menu_off + CMD_COPY
        stx tui_menu_off + CMD_CLEAR
        stx tui_menu_off + CMD_CASE
        lda clip_lines
        ora clip_lines+1
        beq +
        lda #0
        bra ++
+       lda #1
+       sta tui_menu_off + CMD_PASTE
        ; is there anything to undo or redo?
        lda ue_sp
        ora ue_sp+1
        beq +
        lda #0
        bra ++
+       lda #1
+       sta tui_menu_off + CMD_UNDO
        lda ue_rsp
        cmp #<UE_TOP
        bne +
        lda ue_rsp+1
        cmp #>UE_TOP
        bne +
        lda #1
        bra ++
+       lda #0
+       sta tui_menu_off + CMD_REDO
        ; only the text editor has these
        lda hx_on
        sta tui_menu_off + CMD_SELALL
        sta tui_menu_off + CMD_CHARMAP
        sta tui_menu_off + CMD_FIND
        sta tui_menu_off + CMD_REPEAT
        sta tui_menu_off + CMD_CHANGE
        beq +
        sta tui_menu_off + CMD_PASTE
+       rts

;---------------------------------------------------------------------------------------
; keys
;---------------------------------------------------------------------------------------
ed_key:
        ; a key after CTRL+Q, CTRL+K or CTRL+P
        lda l_u_prefix
        beq +
        jmp l_u_prefixed
+       lda tui_ev_key
        cmp #TK_ALT
        bne +
        lda #0
        ldy #0
        jsr tui_menu_run
        jmp ed_command
+       lda tui_ev_mods
        and #KM_MEGA
        beq +
        jmp l_u_mega
+       jsr l_u_type_hide
        lda hx_on
        beq +
        jmp hx_key
+       lda tui_ev_mods
        and #KM_CTRL
        beq +
        jmp l_u_ctrl
+       lda tui_ev_key
        cmp #32
        bcc l_u_special
        ; a character
        jsr ed_typed_byte
        jmp ed_type

l_u_special:
        ; the movement keys take SHIFT for selecting
        ldx #0
-       lda l_u_mov_keys,x
        beq l_u_sp_other
        cmp tui_ev_key
        beq l_u_sp_move
        inx
        bra -
l_u_sp_move:
        txa
        asl
        tax
        lda l_u_mov_rts,x
        sta l_u_vec
        lda l_u_mov_rts+1,x
        sta l_u_vec+1
; run the movement in l_u_vec, selecting if SHIFT is down
l_u_move:
        lda tui_ev_mods
        and #KM_SHIFT
        jsr ed_sel_prep
        jmp (l_u_vec)
l_u_sp_other:
        lda tui_ev_key
        ldx #0
-       ldy l_u_cmd_keys,x
        beq l_u_sp_end
        cmp l_u_cmd_keys,x
        beq +
        inx
        bra -
+       txa
        asl
        tax
        jmp (l_u_cmd_rts,x)
l_u_sp_end:
        rts

l_u_mov_keys:
        .byte TK_UP, TK_DOWN, TK_LEFT, TK_RIGHT, TK_HOME, TK_END, TK_BOF, TK_EOF, TK_PGUP, TK_PGDN, 0
l_u_mov_rts:
        .word ed_up, ed_down, ed_left_key, ed_right, ed_home, ed_end, ed_bof, ed_eof, ed_page_up, ed_page_down
l_u_cmd_keys:
        .byte TK_ENTER, TK_BKSP, TK_DEL, TK_TAB, TK_BTAB, TK_INS, TK_F1, TK_F3, TK_F6, TK_ESC, 0
l_u_cmd_rts:
        .word ed_enter, ed_backspace, ed_delete, ed_tab, ed_unindent_block
        .word ed_toggle_insert, cmd_started, cmd_repeat, ed_nothing, ed_sel_clear

ed_nothing:
        rts
ed_toggle_insert:
        lda ed_overtype
        eor #1
        sta ed_overtype
        rts

; typing hides the mouse pointer, so that it isn't in the way of the text
l_u_type_hide:
        lda tui_ev_mods
        and #KM_CTRL
        bne l_u_th_end
        lda tui_ev_key
        cmp #32
        bcs l_u_th_hide
        ldx #l_u_th_n - 1
-       cmp l_u_th_keys,x
        beq l_u_th_hide
        dex
        bpl -
l_u_th_end:
        rts
l_u_th_hide:
        jmp tui_pointer_hide
l_u_th_keys:
        .byte TK_ENTER, TK_BKSP, TK_DEL, TK_TAB, TK_BTAB, TK_INS
l_u_th_n = * - l_u_th_keys

; MEGA+letter: menus and the clipboard
l_u_mega:
        lda tui_ev_key
        cmp #'B'
        bne +
        jmp hx_toggle
+       cmp #'Z'
        bne +
        jmp ed_undo
+       cmp #'Y'
        bne +
        jmp ed_redo
+       cmp #'G'
        bne +
        jmp cmd_goto
+       ldx hx_on
        bne l_u_mg_menu
        cmp #'X'
        bne +
        jmp ed_cut
+       cmp #'C'
        bne +
        jmp cmd_copy
+       cmp #'V'
        bne +
        jmp ed_paste
+       cmp #'A'
        bne +
        jmp ed_select_all
+       cmp #'I'
        bne +
        jmp ed_insert_char
l_u_mg_menu:
+       jsr tui_menu_key
        bcs +
        ldy #1
        jsr tui_menu_run
        jmp ed_command
+       rts

; the WordStar keys
l_u_ctrl:
        lda tui_ev_key
        ; arrows with CTRL
        cmp #TK_LEFT
        bne +
        lda #<ed_word_left
        sta l_u_vec
        lda #>ed_word_left
        sta l_u_vec+1
        jmp l_u_move
+       cmp #TK_RIGHT
        bne +
        lda #<ed_word_right
        sta l_u_vec
        lda #>ed_word_right
        sta l_u_vec+1
        jmp l_u_move
+       cmp #TK_UP
        bne +
        jmp ed_scroll_up
+       cmp #TK_DOWN
        bne +
        jmp ed_scroll_down
+       cmp #TK_PGUP
        bne +
        jmp ed_win_left
+       cmp #TK_PGDN
        bne +
        jmp ed_win_right
+       cmp #TK_ENTER
        bne +
        jsr ed_down
        jmp ed_line_start
+       ; letters
        cmp #'Q'
        bne +
        lda #'Q'
        sta l_u_prefix
        rts
+       cmp #'K'
        bne +
        lda #'K'
        sta l_u_prefix
        rts
+       cmp #'P'
        bne +
        lda #'P'
        sta l_u_prefix
        rts
+       ldx #0
-       ldy l_u_ws_keys,x
        beq l_u_cw_end
        cmp l_u_ws_keys,x
        beq +
        inx
        bra -
+       ; a movement?
        cpx #l_u_ws_moves
        bcs +
        txa
        asl
        tax
        lda l_u_ws_rts,x
        sta l_u_vec
        lda l_u_ws_rts+1,x
        sta l_u_vec+1
        jmp l_u_move
+       txa
        asl
        tax
        jmp (l_u_ws_rts,x)
l_u_cw_end:
        rts

l_u_ws_keys:
        .text "SDAFEXRC"
l_u_ws_moves = * - l_u_ws_keys
        .text "HGTVYNLWZ"
        .byte 0
l_u_ws_rts:
        .word ed_left_key, ed_right, ed_word_left, ed_word_right, ed_up, ed_down, ed_page_up, ed_page_down
        .word ed_backspace, ed_delete, ed_del_word, ed_toggle_insert, ed_cut_line, ed_open_line, cmd_repeat
        .word ed_scroll_up, ed_scroll_down

l_u_prefixed:
        ldx l_u_prefix
        lda #0
        sta l_u_prefix
        cpx #'P'
        bne l_u_px_notp
        ; the next key, literally
        lda tui_ev_mods
        and #KM_CTRL
        beq +
        lda tui_ev_key
        sec
        sbc #64
        jmp ed_type
+       lda tui_ev_key
        cmp #TK_ESC
        bne +
        lda #27
        jmp ed_type
+       cmp #32
        bcc l_u_px_end
        jsr ed_typed_byte
        jmp ed_type
l_u_px_notp:
        lda tui_ev_key
        and #$DF                        ; (either case, with or without CTRL)
        cpx #'K'
        bne l_u_px_q
        ; CTRL+K,digit: set a bookmark
        lda tui_ev_key
        sec
        sbc #'0'
        bcc l_u_px_end
        cmp #4
        bcs l_u_px_end
        tax
        lda ed_line
        sta l_u_bm_lo,x
        lda ed_line+1
        sta l_u_bm_hi,x
        lda ed_col
        sta l_u_bm_col,x
        rts
l_u_px_end:
        rts
l_u_px_q:
        ; CTRL+Q,digit: go to a bookmark
        lda tui_ev_key
        sec
        sbc #'0'
        bcc l_u_px_ql
        cmp #4
        bcs l_u_px_ql
        tax
        lda l_u_bm_col,x
        sta ed_col
        lda l_u_bm_lo,x
        pha
        lda l_u_bm_hi,x
        tax
        pla
        jmp ed_goto_clamped
l_u_px_ql:
        lda tui_ev_key
        cmp #'a'
        bcc +
        and #$DF
+       cmp #'S'
        bne +
        lda #<ed_line_start
        ldx #>ed_line_start
        bra l_u_px_mv
+       cmp #'D'
        bne +
        lda #<ed_end
        ldx #>ed_end
        bra l_u_px_mv
+       cmp #'E'
        bne +
        lda #<ed_win_top
        ldx #>ed_win_top
        bra l_u_px_mv
+       cmp #'X'
        bne +
        lda #<ed_win_bottom
        ldx #>ed_win_bottom
        bra l_u_px_mv
+       cmp #'Y'
        bne +
        jmp ed_cut_eol
+       cmp #'F'
        bne +
        jmp cmd_find
+       cmp #'A'
        bne +
        jmp cmd_change
+       rts
l_u_px_mv:
        sta l_u_vec
        stx l_u_vec+1
        jmp l_u_move

l_u_vec:        .word 0
        .section bss
l_u_prefix:     .byte ?
        .send
        .section bss
l_u_bm_lo:      .fill 4
        .send
        .section bss
l_u_bm_hi:      .fill 4
        .send
        .section bss
l_u_bm_col:     .fill 4
        .send

;---------------------------------------------------------------------------------------
; mouse
;---------------------------------------------------------------------------------------
l_u_drag:       .byte 0                 ; 0 none, 1 selecting text, 2 vertical thumb, 3 horizontal
                                        ; thumb, 4 a scroll-bar arrow or track (repeats)

ed_m_down:
        lda #0
        sta l_u_drag
        lda tui_mrow
        bne l_u_md1
        ; the menu bar
        lda tui_mcol
        jsr tui_menu_hit
        bcs l_u_md_end
        ldy #2
        jsr tui_menu_run
        jmp ed_command
l_u_md_end:
        rts
l_u_md1:
        lda hx_on
        beq +
        jmp hx_m_down
+       lda tui_mcol
        cmp #ED_BAR_COL
        bne +
        jmp l_u_vbar
+       lda tui_mrow
        cmp #ED_HBAR_ROW
        bne +
        jmp l_u_hbar
+       jsr l_u_in_text
        bcs l_u_md_end
        ; a click in the text: the cursor goes there
        jsr ed_sel_clear
        jsr l_u_cursor_to_mouse
        lda tui_dbl
        beq +
        jsr ed_select_word
        rts
+       lda #1
        sta l_u_drag
        lda ed_line
        sta ed_al
        lda ed_line+1
        sta ed_al+1
        lda ed_col
        sta ed_ac
        rts

; carry clear if the pointer is in the text area
l_u_in_text:
        lda tui_mrow
        cmp #ED_ROW0
        bcc l_u_it_no
        cmp #ED_ROW0 + ED_H
        bcs l_u_it_no
        lda tui_mcol
        cmp #ED_COL0
        bcc l_u_it_no
        cmp #ED_COL0 + ED_W
        bcs l_u_it_no
        clc
        rts
l_u_it_no:
        sec
        rts

; the cell under the pointer, limited to the text area -> the cursor
l_u_cursor_to_mouse:
        lda tui_mrow
        sec
        sbc #ED_ROW0
        bcs +
        lda #0
+       cmp #ED_H
        bcc +
        lda #ED_H - 1
+       clc
        adc ed_top
        pha
        lda ed_top+1
        adc #0
        tax
        pla
        jsr ed_goto_clamped
        lda tui_mcol
        sec
        sbc #ED_COL0
        bcs +
        lda #0
+       cmp #ED_W
        bcc +
        lda #ED_W - 1
+       clc
        adc ed_left
        bcc +
        lda #255
+       sta ed_col
        rts

ed_m_drag:
        lda hx_on
        beq +
        jmp hx_m_drag
+       lda l_u_drag
        cmp #1
        bne +
        jmp l_u_drag_sel
+       cmp #2
        bne +
        jmp l_u_vthumb
+       cmp #3
        bne +
        jmp l_u_hthumb
+       rts

l_u_drag_sel:
        lda #1
        sta ed_sel
        jsr l_u_cursor_to_mouse
        lda #RF_TEXT
        tsb ed_rf
        rts

ed_m_up:
        lda #0
        sta l_u_drag
        ; a selection that came to nothing goes
        jsr ed_sel_norm
        bcc +
        lda #0
        sta ed_sel
+       rts

ed_m_repeat:
        lda hx_on
        beq +
        jmp hx_m_repeat
+       lda l_u_drag
        cmp #1
        bne l_u_mr2
        ; dragging against an edge scrolls
        lda tui_mrow
        cmp #ED_ROW0
        bcs +
        jsr ed_scroll_up
        jsr ed_up
        jmp l_u_drag_sel
+       cmp #ED_ROW0 + ED_H
        bcc +
        jsr ed_scroll_down
        jsr ed_down
        jmp l_u_drag_sel
+       rts
l_u_mr2:
        cmp #4
        bne +
        lda tui_mcol
        cmp #ED_BAR_COL
        bne l_u_mr_h
        jmp l_u_vbar_act
l_u_mr_h:
        jmp l_u_hbar_act
+       rts

; the vertical scroll bar: rows ED_ROW0 .. ED_ROW0 + ED_H - 1
l_u_vbar:
        lda tui_mrow
        cmp #ED_ROW0
        bcc l_u_vb_end
        cmp #ED_ROW0 + ED_H
        bcs l_u_vb_end
        jsr l_u_on_vthumb
        bcc +
        lda #4
        sta l_u_drag
        jmp l_u_vbar_act
+       lda #2
        sta l_u_drag
l_u_vb_end:
        rts

; carry clear if the pointer is on the thumb
l_u_on_vthumb:
        jsr l_u_vsb_load
        lda #ED_H - 2
        jsr tui_sb_thumb
        clc
        adc #ED_ROW0 + 1
        cmp tui_mrow
        beq +
        sec
        rts
+       clc
        rts

l_u_vsb_load:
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
        rts

l_u_vbar_act:
        jsr ed_sel_clear
        lda tui_mrow
        cmp #ED_ROW0
        bne +
        lda #1
        jmp ed_lines_up
+       cmp #ED_ROW0 + ED_H - 1
        bne +
        lda #1
        jmp ed_lines_down
+       ; the track: a page towards the pointer
        jsr l_u_vsb_load
        lda #ED_H - 2
        jsr tui_sb_thumb
        clc
        adc #ED_ROW0 + 1
        cmp tui_mrow
        bcc +
        jmp ed_page_up
+       jmp ed_page_down

; dragging: the row picks a line
l_u_vthumb:
        ; line = (row - first) * (lines - 1) / (cells - 1)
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
        sta MULTINB+2
        sta MULTINB+3
        sec
        lda buf_lines
        sbc #1
        sta MULTINB
        lda buf_lines+1
        sbc #0
        sta MULTINB+1
        lda MULTOUT                     ; (copied out first: it changes with its inputs)
        ldx MULTOUT+1
        ldy MULTOUT+2
        sta MULTINA
        stx MULTINA+1
        sty MULTINA+2
        lda #0
        sta MULTINA+3
        lda #ED_H - 3
        sta MULTINB
        lda #0
        sta MULTINB+1
-       bit DIVBUSY
        bmi -
        lda DIVOUT+4
        ldx DIVOUT+5
        jsr ed_goto_clamped
        jmp ed_sel_clear

; the horizontal scroll bar: columns ED_COL0 .. ED_COL0 + ED_W - 1
l_u_hbar:
        lda tui_mcol
        cmp #ED_COL0
        bcc l_u_hb_end
        cmp #ED_COL0 + ED_W
        bcs l_u_hb_end
        jsr l_u_on_hthumb
        bcc +
        lda #4
        sta l_u_drag
        jmp l_u_hbar_act
+       lda #3
        sta l_u_drag
l_u_hb_end:
        rts

l_u_hsb_load:
        lda ed_left
        sta tui_sb_pos
        lda #0
        sta tui_sb_pos+1
        sta tui_sb_range+1
        lda #255 - ED_W
        sta tui_sb_range
        rts
l_u_on_hthumb:
        jsr l_u_hsb_load
        lda #ED_W - 2
        jsr tui_sb_thumb
        clc
        adc #ED_COL0 + 1
        cmp tui_mcol
        beq +
        sec
        rts
+       clc
        rts

l_u_hbar_act:
        lda tui_mcol
        cmp #ED_COL0
        bne +
        lda ed_left
        beq l_u_ha_end
        dec ed_left
        jmp l_u_ha_cursor
+       cmp #ED_COL0 + ED_W - 1
        bne +
        lda ed_left
        cmp #255 - ED_W
        bcs l_u_ha_end
        inc ed_left
        jmp l_u_ha_cursor
+       jsr l_u_hsb_load
        lda #ED_W - 2
        jsr tui_sb_thumb
        clc
        adc #ED_COL0 + 1
        cmp tui_mcol
        bcc +
        jmp ed_win_left
+       jmp ed_win_right
l_u_ha_end:
        rts
; the cursor stays inside the window as it moves sideways
l_u_ha_cursor:
        lda ed_col
        cmp ed_left
        bcs +
        lda ed_left
        sta ed_col
+       sec
        lda ed_col
        sbc ed_left
        cmp #ED_W
        bcc +
        clc
        lda ed_left
        adc #ED_W - 1
        sta ed_col
+       lda #RF_TEXT
        tsb ed_rf
        rts

l_u_hthumb:
        ; left = (col - first) * range / (cells - 1)
        sec
        lda tui_mcol
        sbc #ED_COL0 + 1
        bcs +
        lda #0
+       cmp #ED_W - 3
        bcc +
        lda #ED_W - 3
+       sta MULTINA
        lda #0
        sta MULTINA+1
        sta MULTINA+2
        sta MULTINA+3
        sta MULTINB+1
        sta MULTINB+2
        sta MULTINB+3
        lda #255 - ED_W
        sta MULTINB
        lda MULTOUT
        ldx MULTOUT+1
        sta MULTINA
        stx MULTINA+1
        lda #0
        sta MULTINA+2
        lda #ED_W - 3
        sta MULTINB
-       bit DIVBUSY
        bmi -
        lda DIVOUT+4
        sta ed_left
        jmp l_u_ha_cursor
