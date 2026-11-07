;=======================================================================================
; edit/edit_help.asm - the help text, for tui_help. Written for this editor and its MEGA65
; keys. Assembled by itself into MSEDIT.HLP (build.bat), which is loaded into bank 1 at boot,
; so it takes no room in the program.
;=======================================================================================

        .cpu "45gs02"
        .include "tui/tui_help_defs.asm"
        .include "edit/edit_help_ids.asm"

        * = ED_HELP_ORG
ed_help_topics:
        .word l_h_t0, l_h_guide
        .word l_h_t1, l_h_start
        .word l_h_t2, l_h_keys
        .word l_h_t3, l_h_move
        .word l_h_t4, l_h_select
        .word l_h_t5, l_h_edit
        .word l_h_t6, l_h_find
        .word l_h_t7, l_h_mouse
        .word l_h_t8, l_h_files
        .word l_h_t9, l_h_petscii

l_h_t0: .null "Quick Guide"
l_h_t1: .null "Getting Started"
l_h_t2: .null "Keyboard"
l_h_t3: .null "Moving Around"
l_h_t4: .null "Selecting"
l_h_t5: .null "Editing and the Clipboard"
l_h_t6: .null "Find and Change"
l_h_t7: .null "The Mouse"
l_h_t8: .null "Files"
l_h_t9: .null "ASCII and PETSCII"

NL      = 13
NAV     .macro
        #HLINK HT_START, "Getting Started"
        .text "  "
        #HLINK HT_KEYS, "Keyboard"
        .text "  "
        #HLINK HLINK_BACK, "Back"
        .byte NL, NL
        .endmacro

l_h_guide:
        .text " Using the editor:", NL, NL
        .text "   - Tap ALT to reach the menu bar, or press MEGA with a menu's letter.", NL
        .text "   - Press a menu or command's bright letter, or use the cursor keys.", NL
        .text "   - F1 or HELP opens this help. ESC closes it.", NL
        .text "   - With a mouse: click the menus, buttons and text. Right-click for help.", NL, NL
        .text " Finding your way round the help:", NL, NL
        .text "   - TAB moves between links. RETURN or F1 follows the one you're on.", NL, NL
        .text "     "
        #HLINK HT_START, "Getting Started"
        .text "   How the editor and its help work", NL
        .text "     "
        #HLINK HT_KEYS, "Keyboard"
        .text "          The keys for moving and editing", NL
        .byte 0

l_h_start:
        #NAV
        .text " Start here:", NL, NL
        .text "     "
        #HLINK HT_FILES, "Files"
        .text "             Opening and saving", NL
        .text "     "
        #HLINK HT_MOUSE, "The Mouse"
        .text "         Everything it can do", NL
        .text "     "
        #HLINK HT_SELECT, "Selecting"
        .text "         Marking text with keys or mouse", NL
        .text "     "
        #HLINK HT_EDIT, "Editing"
        .text "           Typing and the clipboard", NL
        .text "     "
        #HLINK HT_FIND, "Find and Change"
        .text "   Searching and replacing", NL
        .text "     "
        #HLINK HT_PETSCII, "ASCII and PETSCII"
        .text " Which kind of text a file holds", NL, NL
        .text " Dialogs: TAB moves between the fields, SPACE sets a check box, RETURN", NL
        .text " presses the bright button and ESC cancels.", NL
        .byte 0

l_h_keys:
        #NAV
        .text " The MEGA65 has no PgUp, PgDn, End or Insert keys, so:", NL, NL
        .text "     Page up, page down         F9, F11", NL
        .text "     End of line                SHIFT+HOME", NL
        .text "     Top of file                CTRL+HOME", NL
        .text "     End of file                CTRL+SHIFT+HOME", NL
        .text "     Backspace                  INST/DEL", NL
        .text "     Insert / overtype          SHIFT+INST/DEL", NL
        .text "     Delete at the cursor       CTRL+G or ALT+INST/DEL", NL, NL
        .text " More keys:", NL, NL
        .text "     "
        #HLINK HT_MOVE, "Moving Around"
        .text NL
        .text "     "
        #HLINK HT_SELECT, "Selecting"
        .text NL
        .text "     "
        #HLINK HT_EDIT, "Editing and the Clipboard"
        .text NL
        .text "     "
        #HLINK HT_FIND, "Find and Change"
        .byte NL, 0

l_h_move:
        #NAV
        .text "                                  Key             WordStar key", NL
        .text " Character left, right            Cursor keys     CTRL+S, CTRL+D", NL
        .text " Word left, right                 CTRL+cursor     CTRL+A, CTRL+F", NL
        .text " Line up, down                    Cursor keys     CTRL+E, CTRL+X", NL
        .text " Indent, then start of line       HOME", NL
        .text " Start of line                                    CTRL+Q,S", NL
        .text " End of line                      SHIFT+HOME      CTRL+Q,D", NL
        .text " Start of next line               CTRL+RETURN", NL
        .text " Top, bottom of window                            CTRL+Q,E  CTRL+Q,X", NL
        .text " Top of file                      CTRL+HOME", NL
        .text " End of file                      CTRL+SHIFT+HOME", NL
        .text " Page up, down                    F9, F11         CTRL+R, CTRL+C", NL
        .text " Scroll a line up, down           CTRL+cursor up, down  CTRL+W, CTRL+Z", NL
        .text " Scroll a window left, right      CTRL+F9, CTRL+F11", NL
        .text " Set bookmark 0-3                                 CTRL+K,0-3", NL
        .text " Go to bookmark 0-3                               CTRL+Q,0-3", NL
        .byte 0

l_h_select:
        #NAV
        .text " Hold SHIFT with a movement key.", NL, NL
        .text "     Characters, lines          SHIFT+cursor keys", NL
        .text "     Words                      SHIFT+CTRL+cursor left, right", NL
        .text "     Pages                      SHIFT+F9, SHIFT+F11", NL, NL
        .text " Or drag with the mouse. Double-click selects a word.", NL
        .text " MEGA+A, or Select All on the Edit menu, selects the whole document.", NL, NL
        .text " Change Case, on the Edit menu, makes the selection upper case, lower", NL
        .text " case, sentence case, capitalized words or camelCase, or toggles it.", NL
        .text " camelCase also removes the spaces, - and _ between words.", NL, NL
        .text " The mouse pointer hides while you type, and comes back when you move it.", NL
        .text " A * after the name in the title means there are unsaved changes.", NL, NL
        .text " MEGA+Z undoes the last change, a word at a time when typing, and MEGA+Y", NL
        .text " puts it back. New and Open start the history again.", NL, NL
        .text " MEGA+B, or Hex Editor on the Edit menu, shows the document's bytes.", NL
        .text " Pick one with the cursor keys or the mouse and type hex digits over", NL
        .text " it. INST puts a new byte before it and DEL removes it; removing a line", NL
        .text " end joins two lines. Typing past the last byte adds to the document.", NL
        .text " ESC or MEGA+B goes back to the text.", NL, NL
        .text " What you type replaces the selection. TAB and SHIFT+TAB indent and", NL
        .text " unindent every selected line.", NL
        .byte 0

l_h_edit:
        #NAV
        .text " Copy to the clipboard          MEGA+C", NL
        .text " Cut to the clipboard           MEGA+X", NL
        .text " Paste from the clipboard       MEGA+V", NL
        .text " Cut the current line           CTRL+Y", NL
        .text " Cut to the end of the line     CTRL+Q,Y", NL, NL
        .text " Backspace                      INST/DEL or CTRL+H", NL
        .text " Delete at the cursor           ALT+INST/DEL or CTRL+G", NL
        .text " Delete the rest of a word      CTRL+T", NL
        .text " Insert / overtype              SHIFT+INST/DEL or CTRL+V", NL
        .text " Line break, cursor stays       CTRL+N", NL
        .text " Pick from all the characters   MEGA+I", NL
        .text " Special character              CTRL+P, then the key", NL, NL
        .text " A line holds up to 255 characters. A paste that won't fit breaks the line", NL
        .text " rather than lose anything. A change that won't fit is skipped.", NL
        .byte 0

l_h_find:
        #NAV
        .text " Find                           CTRL+Q,F or Search menu", NL
        .text " Find again                     F3 or CTRL+L", NL
        .text " Go to a line                   MEGA+G", NL
        .text " Change                         CTRL+Q,A or Search menu", NL, NL
        .text " The word at the cursor, or the selection, starts as the text to find.", NL, NL
        .text " Match Upper/Lowercase finds only the same capitals. Whole Word skips", NL
        .text " matches inside longer words.", NL, NL
        .text " In Change, Find and Verify asks about each match, and Change All doesn't.", NL
        .byte 0

l_h_petscii:
        #NAV
        .text " Each document is ASCII or PETSCII. A new one is PETSCII, upper and lower", NL
        .text " case. Loading a file guesses, and the status bar shows the answer: ASCII,", NL
        .text " PET-L (lower case) or PET-G (graphics).", NL, NL
        .text " Text Format on the Options menu changes it at any time. That only changes", NL
        .text " how the bytes are shown, so a wrong guess does no harm. Tick Convert to", NL
        .text " change the bytes as well.", NL, NL
        .text " Files are saved byte for byte. PETSCII control codes stay in the file and", NL
        .text " show as reversed symbols. In ASCII, bytes above 126 show as a reversed ?.", NL, NL
        .text " Insert Character on the Edit menu (MEGA+I) reaches every character.", NL
        .text " SHIFT+letter types a graphic in the PET-G set.", NL
        .byte 0

l_h_mouse:
        #NAV
        .text " Plug a 1351-compatible mouse into a joystick port. The pointer appears", NL
        .text " the first time the mouse moves.", NL, NL
        .text " Menus       Click, or press and drag to a command and let go.", NL
        .text " Text        Click to place the cursor. Drag to select.", NL
        .text "             Double-click selects a word.", NL
        .text " Scroll bars Click the arrows or the track, or drag the block.", NL
        .text " Dialogs     Click fields, boxes and buttons. Double-click a file to", NL
        .text "             open it.", NL
        .text " Right button  Opens help.", NL
        .byte 0

l_h_files:
        #NAV
        .text " Open and Save As list the files on a drive, with their types. Choose drive", NL
        .text " 8, 9, 10 or 11 with the buttons. Type a name, or a pattern such as T* to", NL
        .text " list only some of them.", NL, NL
        .text " Subdirectories show as DIR or CBM: choose one and press OK to go in, or", NL
        .text " choose .. to go up.", NL, NL
        .text " Save writes a sequential (SEQ) file. Names are 16 characters at most.", NL
        .text " An existing file is only replaced once the new text is safely written, so", NL
        .text " that needs room for both for a moment. MSEDITSAVE.TMP is used for this.", NL, NL
        .text " Text isn't converted: a file is kept as the bytes it contains, and line", NL
        .text " ends stay as they were (CR, LF or CR+LF). A new document uses CR.", NL
        .text " Tabs in an ASCII file become spaces when it's loaded.", NL, NL
        .text " The Display settings are kept in MSEDIT.CFG on drive 8.", NL
        .byte 0

        .cerror * > $6000, "help text would reach the font image in bank 1"
