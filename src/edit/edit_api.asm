;=======================================================================================
; edit/edit_api.asm - the plugin interface's tables, at the addresses in
; src/plugin/msedit_api.inc. Included straight after the program's entry, so that they
; never move.
;=======================================================================================

        .cerror * != API_TABLE - 1, "the plugin interface has moved"
        .byte PLUGIN_API                ; (at API_TABLE - 1: the editor's version)

API_ENTRY .macro at, routine
        .cerror * != \at, "plugin entry out of place"
        jmp \routine
        .endmacro

        #API_ENTRY API_READ_LINE, api_read_line
        #API_ENTRY API_WRITE_LINE, api_write_line
        #API_ENTRY API_INSERT_LINE, api_insert_line
        #API_ENTRY API_DELETE_LINE, api_delete_line
        #API_ENTRY API_NEW_DOC, api_new_doc
        #API_ENTRY API_GOTO, api_goto
        #API_ENTRY API_TYPE, api_type
        #API_ENTRY API_NEWLINE, api_newline
        #API_ENTRY API_SELECTION, ed_sel_norm
        #API_ENTRY API_DIALOG, tui_dialog
        #API_ENTRY API_MSGBOX, tui_msgbox
        #API_ENTRY API_FILE_DIALOG, tui_file_dialog
        #API_ENTRY API_STATUS, ed_show_status
        #API_ENTRY API_OPEN, kst_open
        #API_ENTRY API_GETC, kst_getc
        #API_ENTRY API_WRITE, kst_write
        #API_ENTRY API_CLOSE, kst_close
        #API_ENTRY API_DOS_STATUS, kst_status
        #API_ENTRY API_NAME, kst_name_put
        #API_ENTRY API_NAME_RAW, kst_name_raw
        #API_ENTRY API_REWIND, kst_rewind
        #API_ENTRY API_TO_DOC, ed_typed_byte
        #API_ENTRY API_FROM_DOC, ed_shown_byte

        .cerror * != API_VARS, "plugin variables out of place"
        .word buf_lines, ed_line, ed_col, ed_buf, doc_pet, doc_eol, ed_name, kst_dev
        .word kst_sa, kst_name, KS_BUF, kst_count, kst_st, tfd_name, s0l, ed_modified
        .cerror * != API_VARS_END, "plugin variables: the table is the wrong size"
