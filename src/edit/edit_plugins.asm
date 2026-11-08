;=======================================================================================
; edit/edit_plugins.asm - finding plugins at boot, and the Plugins menu. In the plugin
; window: it only runs when no plugin is loaded.
;
;   ed_plugins_scan   read the headers of drive 8's *.MSP files, and make the Plugins menu from
;                     their commands, or take it off the bar if there are none
;=======================================================================================

l_ps_pattern:   .null "*.MSP"
l_ps_prg:       .text "PRG"
l_ps_i:         .byte 0
l_ps_n:         .byte 0
l_ps_menu:      .word 0
l_ps_desc:      .word 0
l_ps_cmds:      .byte 0                 ; the commands in this file
l_ps_k:         .byte 0
l_ps_y:         .byte 0                 ; (kst_getc changes X, and filling may change Y)
l_ps_first:     .byte 0                 ; pl_count before this file

ed_plugins_scan:
        lda #0
        sta pl_count
        sta pl_nfiles
        lda #8
        jsr tfd_set_unit
        lda #<l_ps_pattern
        ldx #>l_ps_pattern
        jsr tfd_read_dir
        bcs l_ps_done
        lda #0
        sta l_ps_i
l_ps_entry:
        lda tfd_dir_count+1
        bne +
        lda l_ps_i
        cmp tfd_dir_count
        bcs l_ps_done
+       lda pl_count
        cmp #PL_MAX
        bcs l_ps_done
        lda pl_nfiles
        cmp #PL_MAX
        bcs l_ps_done
        ; a PRG?
        ldx l_ps_i
        jsr tfd_entry_ptr
        ldx #0
        ldz #TFD_NAME_LEN + 1
-       lda [tui_fp],z
        cmp l_ps_prg,x
        bne l_ps_next
        inz
        inx
        cpx #3
        bne -
        ldz #0
        ; its name goes where the next plugin's would
        lda pl_nfiles
        jsr pl_name_of
        sta tui_str
        stx tui_str+1
        ldx l_ps_i
        jsr tfd_entry_name
        jsr l_ps_header
l_ps_next:
        ldz #0
        inc l_ps_i
        bne l_ps_entry
l_ps_done:
        jmp l_ps_menu_make

; open plugin file pl_nfiles and read its header: if it's one for this editor, its commands go
; on the list
l_ps_header:
        lda pl_nfiles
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
        jmp kst_close
+       jsr kst_rewind
        ; the load address, "MSP", the version, how many commands, a JMP for each
        lda pl_count
        sta l_ps_first
        lda #0
        sta l_ps_n
-       jsr kst_getc
        bcs l_ps_h_bad
        ldx l_ps_n
        cmp l_ps_start,x
        bne l_ps_h_bad
        inc l_ps_n
        lda l_ps_n
        cmp #5
        bne -
        jsr kst_getc
        bcs l_ps_h_bad
        cmp #PLUGIN_API + 1
        bcs l_ps_h_bad
        jsr kst_getc
        bcs l_ps_h_bad
        cmp #0
        beq l_ps_h_bad
        cmp #PL_MAX + 1
        bcs l_ps_h_bad
        sta l_ps_cmds
        sta l_ps_n
-       jsr kst_getc
        cmp #$4C
        bne l_ps_h_bad
        jsr kst_getc
        jsr kst_getc
        dec l_ps_n
        bne -
        ; each command's menu text and description, while there's room on the menu
        lda #0
        sta l_ps_k
l_ps_cmd:
        lda l_ps_k
        cmp l_ps_cmds
        beq l_ps_h_good
        lda pl_count
        cmp #PL_MAX
        beq l_ps_h_good
        lda pl_count
        jsr l_ps_menu_at
        sta l_ps_menu
        stx l_ps_menu+1
        lda pl_count
        jsr l_ps_desc_at
        sta l_ps_desc
        stx l_ps_desc+1
        lda l_ps_menu
        ldx l_ps_menu+1
        ldy #PL_MENU_LEN - 1
        jsr l_ps_string
        bcs l_ps_h_bad
        lda l_ps_desc
        ldx l_ps_desc+1
        ldy #PL_DESC_LEN - 1
        jsr l_ps_string
        bcs l_ps_h_bad
        ldx pl_count
        lda pl_nfiles
        sta pl_cfile,x
        lda l_ps_k
        sta pl_ck,x
        inc pl_count
        inc l_ps_k
        bra l_ps_cmd
l_ps_h_good:
        inc pl_nfiles
        jmp kst_close
l_ps_h_bad:
        ; none of this file's commands, then
        lda l_ps_first
        sta pl_count
        jmp kst_close
l_ps_start:     .byte <PLUGIN_BASE, >PLUGIN_BASE
                .text "MSP"

; A = plugin: A/X = its menu text, or its description
l_ps_menu_at:
        ldx #<pl_menus
        stx tui_str
        ldx #>pl_menus
        stx tui_str+1
        ldx #PL_MENU_LEN
        bra l_ps_slot
l_ps_desc_at:
        ldx #<pl_descs
        stx tui_str
        ldx #>pl_descs
        stx tui_str+1
        ldx #PL_DESC_LEN
; A = which, X = the size of each, tui_str = the table: A/X = the entry
l_ps_slot:
        stx l_ps_n
        tax
-       dex
        bmi +
        clc
        lda tui_str
        adc l_ps_n
        sta tui_str
        bcc -
        inc tui_str+1
        bra -
+       lda tui_str
        ldx tui_str+1
        rts

; A/X = a buffer, Y = its room: a zero-terminated string from the file into it, cut to fit.
; Carry set if the file ended.
l_ps_string:
        sta tui_str
        stx tui_str+1
        sty l_ps_n
        lda #0
        sta l_ps_y
-       jsr kst_getc
        bcs l_ps_s_end
        ldy l_ps_y
        cpy l_ps_n
        bcs +                           ; (no room: read to the 0 anyway)
        sta (tui_str),y
        inc l_ps_y
+       cmp #0
        bne -
        ldy l_ps_y
        dey
        lda #0
        sta (tui_str),y
        clc
        rts
l_ps_s_end:
        sec
        rts

; the menu: an item for each plugin, or no Plugins menu
l_ps_menu_make:
        lda pl_count
        bne l_ps_items
        ; Help takes the Plugins menu's place
        ldx #5
-       lda l_u_menu_help,x
        sta l_u_menu_plugins,x
        dex
        bpl -
        lda #0
        sta l_u_menu_plugins + 6
        sta l_u_menu_plugins + 7
        rts
l_ps_items:
        lda #<pl_items
        sta pl_p
        lda #>pl_items
        sta pl_p+1
        lda #0
        sta l_ps_i
l_ps_item:
        lda l_ps_i
        cmp pl_count
        beq l_ps_it_end
        ; ITEM text, no shortcut, description, CMD_PLUGIN + i
        jsr l_ps_menu_at
        ldy #0
        sta (pl_p),y
        iny
        txa
        sta (pl_p),y
        iny
        lda #0
        sta (pl_p),y
        iny
        sta (pl_p),y
        lda l_ps_i
        jsr l_ps_desc_at
        ldy #4
        sta (pl_p),y
        iny
        txa
        sta (pl_p),y
        iny
        clc
        lda l_ps_i
        adc #CMD_PLUGIN
        sta (pl_p),y
        clc
        lda pl_p
        adc #7
        sta pl_p
        bcc +
        inc pl_p+1
+       inc l_ps_i
        bra l_ps_item
l_ps_it_end:
        lda #0
        ldy #0
        sta (pl_p),y
        iny
        sta (pl_p),y
        rts
