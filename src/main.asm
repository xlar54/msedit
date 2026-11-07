;=======================================================================================
; MSEdit: a full-screen text editor for keyboard and mouse. See README.md.
;
;   src/tui/    the text user interface, reusable by other programs (src/tui/README.md)
;   src/edit/   the editor
;   src/lib/    the MEGA65 library
;=======================================================================================
        .cpu "45gs02"

TUI_CHARSET     = 1                     ; ASCII in the bundled style, PETSCII graphics from ROM

        .include "platform.asm"
        .include "lib/zp.asm"
        .include "tui/tui_zp.asm"
        .include "edit/edit_help_ids.asm"
        .include "zp.asm"

        * = $2001                       ; BASIC stub: BANK 0 : SYS 8210
        .word (+), 2026
        .byte $fe, $02, $30
        .byte ':'
        .byte $9e
        .text "8210"
        .byte 0
+       .word 0

        * = $2012
entry:
        cld
        jsr kst_capture
        sei                             ; (see kst_capture: only the KERNAL's own jobs take IRQs)
        jsr ed_load_settings            ; (the disk access done in the untouched boot state)
        jsr ed_load_help
        #TAKEOVER
        ; real hardware doesn't clear RAM: our base page starts empty. Only ours: the KERNAL
        ; still needs its own at $90-$FF for disk work.
        ldx #$02
        lda #0
-       sta $00,x
        inx
        cpx #zp_end
        bne -
        jsr irq_install
        cli
        jsr tui_init
        jsr tui_event_init
        jmp ed_main

        .include "lib/system.asm"
        .include "lib/dma.asm"
        .include "lib/mouse.asm"
        .include "lib/hwsprite.asm"
        .include "lib/kstream.asm"

        .include "tui/tui_screen.asm"
        .include "tui/tui_event.asm"
        .include "tui/tui_menu.asm"
        .include "tui/tui_dialog.asm"
        .include "tui/tui_file.asm"
        .include "tui/tui_help.asm"
        .include "tui/tui_petscii.asm"
        .include "tui/tui_charmap.asm"

        .include "edit/edit_buf.asm"
        .include "edit/edit_core.asm"
        .include "edit/edit_view.asm"
        .include "edit/edit_file.asm"
        .include "edit/edit_ui.asm"
        .include "edit/edit_text.asm"
        .include "edit/edit_hex.asm"
        .include "edit/edit_undo.asm"

        .include "tui/tui_font_mixed.asm"

        .cerror * > $c000, "program overflows into the line buffers at $C000"

        ; RAM once #TAKEOVER has banked the ROMs out. Not part of the program file: nothing reads
        ; these before writing them. $C401-$CFFF is free for more of the same.
        .virtual $C000
ed_buf:         .fill 256               ; the current line
ed_tmp:         .fill 256
ed_tail:        .fill 256
ed_rowbuf:      .fill 257               ; a row being drawn
        .endv
