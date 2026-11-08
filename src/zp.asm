;=======================================================================================
; Project base-page variables, after the library's (lib/zp.asm) and the TUI's. Keep below
; $90: the program calls the KERNAL for disk work.
;=======================================================================================
        .virtual TUI_ZP_END
ed_lp:          .dword ?                ; the text slot being read
ue_p:           .dword ?                ; the undo history
pl_p:           .word ?                 ; loading a plugin, making the Plugins menu
zp_end:
        .endv
        .cerror zp_end > $90, "base page variables overflow into KERNAL space"
