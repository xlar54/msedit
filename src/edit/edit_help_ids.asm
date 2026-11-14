;=======================================================================================
; edit/edit_help_ids.asm - shared by the editor and its help file: the topics, and where the
; file goes. Addresses in the file are for bank 1 of chip RAM.
;=======================================================================================
ED_HELP_BANK    = 1
ED_HELP_ORG     = $4000                 ; so $14000: above the file list in bank 1

HT_GUIDE        = 0
HT_START        = 1
HT_KEYS         = 2
HT_MOVE         = 3
HT_SELECT       = 4
HT_EDIT         = 5
HT_FIND         = 6
HT_MOUSE        = 7
HT_FILES        = 8
HT_PETSCII      = 9
HT_PLUGINS      = 10
HT_ASM          = 11
HT_DISASM       = 12
HT_BASIC        = 13
HT_CALC         = 14
HT_REFLOW       = 15
HT_COMPARE      = 16
HT_PREVIEW      = 17

