;=======================================================================================
; MSEdit: a full-screen text editor for keyboard and mouse. See README.md.
;
;   src/edit/   the editor
;   src/lib/    the MEGA65 library, with the text user interface in src/lib/tui/
;               (reusable by other programs: src/lib/tui/README.md)
;=======================================================================================
        .cpu "45gs02"

TUI_CHARSET     = 1                     ; ASCII in the bundled style, PETSCII graphics from ROM

        .include "platform.asm"
        .include "lib/zp.asm"
        .include "lib/tui/tui_zp.asm"
        .include "edit/edit_help_ids.asm"
        .include "plugin/msedit_api.inc"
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
        jmp l_entry
        ; the plugin interface: always here, straight after the entry
        .include "edit/edit_api.asm"
l_entry:
        cld
        jsr kst_capture
        sei                             ; (see kst_capture: only the KERNAL's own jobs take IRQs)
        jsr ed_load_settings            ; (the disk access done in the untouched boot state)
        jsr ed_load_help
        #TAKEOVER
        ; the buffers at $C000 aren't in the program file: clear them, now that it's RAM there
        lda #0
        tax
-       sta $C400,x
        sta $C500,x
        sta $C600,x
        sta $C700,x
        sta $C800,x
        sta $C900,x
        sta $CA00,x
        sta $CB00,x
        sta $CC00,x
        sta $CD00,x
        sta $CE00,x
        sta $CF00,x
        inx
        bne -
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

        .include "lib/tui/tui_screen.asm"
        .include "lib/tui/tui_event.asm"
        .include "lib/tui/tui_dialog.asm"
        .include "lib/tui/tui_file.asm"
        .include "lib/tui/tui_petscii.asm"

        .include "edit/edit_buf.asm"
        .include "edit/edit_core.asm"
        .include "edit/edit_view.asm"
        .include "edit/edit_file.asm"
        .include "edit/edit_pet.asm"
        .include "edit/edit_undo.asm"
        .include "edit/edit_plugin.asm"

        ; The plugin window: from here to $C000 is saved to bank 1 while a plugin runs there. The
        ; code above mustn't use anything in it then (private/tools/window_xref.py checks).
plugin_window:
        .include "edit/edit_ui.asm"
        .include "edit/edit_text.asm"
        .include "edit/edit_hex.asm"
        .include "edit/edit_plugins.asm"
        .include "lib/tui/tui_menu.asm"
        .include "lib/tui/tui_help.asm"
        .include "lib/tui/tui_charmap.asm"
        .include "lib/tui/tui_font_mixed.asm"

        .cerror * > $c000, "program overflows into the line buffers at $C000"

        ; RAM once #TAKEOVER has banked the ROMs out. Not part of the program file. The line buffers
        ; are written before they're read, and the bss section (".section bss" in a module) is
        ; cleared at boot. So nothing here can be used before #TAKEOVER.
        .virtual $C000
ed_buf:         .fill 256               ; the current line
ed_tmp:         .fill 256
ed_tail:        .fill 256
ed_rowbuf:      .fill 257               ; a row being drawn
bss_start:
        .dsection bss                   ; the modules' other buffers, cleared at boot
bss_end:
        .cerror * > $D000, "the buffers at $C000 overflow into I/O space"
        .endv
