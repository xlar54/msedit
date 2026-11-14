;=======================================================================================
; edit/edit_help.asm - the help text, for tui_help. Written for this editor and its MEGA65
; keys. Assembled by itself into MSEDIT.HLP (build.bat), which is loaded into bank 1 at boot,
; so it takes no room in the program.
;=======================================================================================

        .cpu "45gs02"
        .include "lib/tui/tui_help_defs.asm"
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
        .word l_h_t10, l_h_plugins
        .word l_h_t11, l_h_asm
        .word l_h_t12, l_h_disasm
        .word l_h_t13, l_h_basic
        .word l_h_t14, l_h_calc
        .word l_h_t15, l_h_reflow
        .word l_h_t16, l_h_compare
        .word l_h_t17, l_h_preview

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
l_h_t10: .null "Plugins"
l_h_t11: .null "The Assembler"
l_h_t12: .null "The Disassembler"
l_h_t13: .null "BASIC Programs"
l_h_t14: .null "The Calculator"
l_h_t15: .null "Reflow Paragraphs"
l_h_t16: .null "Compare with File"
l_h_t17: .null "Preview File"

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
        .text "     "
        #HLINK HT_PLUGINS, "Plugins"
        .text "           The extra commands on the Plugins menu", NL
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
        .text " Which kind of text a file holds", NL
        .text "     "
        #HLINK HT_PLUGINS, "Plugins"
        .text "           Assembler, BASIC, calculator and more", NL, NL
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

; the plugins: a page for each, from this one
l_h_plugins:
        #NAV
        .text " Plugins are extra commands, in files named NAME.MSP on drive 8. MSEdit", NL
        .text " finds them when it starts and lists them on the Plugins menu, which isn't", NL
        .text " there if there are none. A plugin's changes are one step for Undo.", NL, NL
        .text "     "
        #HLINK HT_ASM, "The Assembler"
        .text "       Assemble: 64tass source -> a program", NL
        .text "     "
        #HLINK HT_DISASM, "The Disassembler"
        .text "    Disassemble Program: a program -> source", NL
        .text "     "
        #HLINK HT_BASIC, "BASIC Programs"
        .text "      Open and save BASIC 65 programs as text", NL
        .text "     "
        #HLINK HT_CALC, "The Calculator"
        .text "      Calculator and Evaluate Selection", NL
        .text "     "
        #HLINK HT_REFLOW, "Reflow Paragraphs"
        .text "   Word wrap to a width", NL
        .text "     "
        #HLINK HT_COMPARE, "Compare with File"
        .text "   The lines that differ from a file", NL
        .text "     "
        #HLINK HT_PREVIEW, "Preview File"
        .text "        A file's text in a box, without opening it", NL, NL
        .text " Insert Date and Time (DATETIME.MSP) types the date and time at the cursor,", NL
        .text " from the MEGA65's clock, as 2026-11-08 14:30.", NL, NL
        .text " Up to 12 commands are listed. src/plugin/README.md in MSEdit's source says", NL
        .text " how to write a plugin.", NL
        .byte 0

PNAV    .macro
        #HLINK HT_PLUGINS, "Plugins"
        .text "  "
        #HLINK HLINK_BACK, "Back"
        .byte NL, NL
        .endmacro

l_h_asm:
        #PNAV
        .text " Assemble (ASM.MSP) assembles this document, written for 64tass and the", NL
        .text " 45GS02, into a program file (PRG). It makes the same bytes as", NL
        .text " 64tass --cbm-prg -C, and takes as many passes as the program needs.", NL, NL
        .text " If there's an error it says which line, and the cursor goes there. If", NL
        .text " not, it says where the program is and how big, and offers to save it,", NL
        .text " under the document's name without its extension.", NL, NL
        .text " It takes:", NL
        .text "   - every 6502, 65C02, 65CE02 and 45GS02 instruction: [zp],z, ldq,", NL
        .text "     asl q, rmb 3,zp, bbr 3,zp,label. Long branches when they're needed.", NL
        .text "   - labels (capitals count), _local labels, + and - labels, x = 5,", NL
        .text "     x := 5, * = $2001, @b and @w to choose zero page or absolute", NL
        .text "   - numbers: 123 $7B %1111011 'c'. Operators as in C, < and > for", NL
        .text "     the low and high byte. 32-bit, and / rounds down as 64tass's does.", NL
        .text "   - .byte .char .text .null .word .addr .rta .long .dword (? for a", NL
        .text "     gap) .fill .align .enc ""screen"" .if .elsif .else .endif .macro", NL
        .text "     .segment (\1 or \name) .rept .virtual .logical .comment .cerror", NL
        .text "     .error .cpu .end", NL, NL
        .text " Not yet: .include, .binary, .proc and .block, .section, .for.", NL
        .text " Instructions may also be in capitals, which 64tass -C doesn't take.", NL
        .byte 0

l_h_disasm:
        #PNAV
        .text " Disassemble Program (DISASM.MSP) lists a program file (PRG) as 45GS02", NL
        .text " source, in a new document. Assembled again, with Assemble or 64tass,", NL
        .text " it makes the same bytes.", NL, NL
        .text " A BASIC line at $0801 or $2001 (the SYS line) comes out as .byte lines.", NL
        .text " Then each instruction is a line, and anything that isn't one a .byte.", NL
        .text " Addresses in the program that are jumped or branched to, or read and", NL
        .text " written, get labels such as L2010.", NL, NL
        .text " To come back as the same bytes, an absolute address under $100 gets @w,", NL
        .text " and a long branch that a short one would reach stays as .byte.", NL, NL
        .text " Data inside the code is listed as instructions where its bytes make", NL
        .text " some: it still assembles back the same.", NL
        .byte 0

l_h_basic:
        #PNAV
        .text " BASIC.MSP has two commands:", NL, NL
        .text " Open BASIC Program lists a BASIC 65 program file (PRG) as text, in a new", NL
        .text " PETSCII document: 10 print ""hello"". It has no name, so Save asks for", NL
        .text " one and can't write over the program.", NL, NL
        .text " Save as BASIC Program turns the document back into a program, at $2001.", NL
        .text " The lines are saved in the order of their numbers, so they can be in any", NL
        .text " order. Every line needs a number, none may be over 63999, and none may be", NL
        .text " used twice: if one is, the cursor goes to it and a message says why.", NL
        .text " Keywords can be in either case. ? is PRINT. Text in quotes, after REM and", NL
        .text " in DATA stays as it is.", NL, NL
        .text " The keywords come from the MEGA65's own ROM, so they match its BASIC. A", NL
        .text " program listed and saved again comes back byte for byte.", NL
        .byte 0

l_h_calc:
        #PNAV
        .text " CALC.MSP has two commands:", NL, NL
        .text " Calculator works out an expression, in decimal and hex. Type it and", NL
        .text " press Evaluate. Insert Dec or Insert Hex types the value at the cursor.", NL
        .text " A selection on one line starts as the expression.", NL, NL
        .text " Evaluate Selection replaces the selected expression with its value: in", NL
        .text " hex if it starts with $, in decimal if not.", NL, NL
        .text " The expressions are the assembler's: 123 $7B %1111011 'c', with", NL
        .text " + - * / % << >> & | ^ ~ ! == != < > <= >= && || and brackets. < and >", NL
        .text " in front take the low and high byte. Values are 32-bit and signed, and", NL
        .text " / rounds down: -7/2 is -4.", NL
        .byte 0

l_h_reflow:
        #PNAV
        .text " Reflow Paragraphs (REFLOW.MSP) fills paragraphs again to a width: word", NL
        .text " wrap. Choose the width (10 to 250), and which paragraphs: the one at the", NL
        .text " cursor, the selected lines, or the whole document.", NL, NL
        .text " A paragraph is the lines between blank ones. The first line keeps its", NL
        .text " indent, and the others take the second line's, so lists and hanging", NL
        .text " indents stay as they are. Spaces between words become one, and a word", NL
        .text " longer than the width gets a line of its own.", NL
        .byte 0

l_h_compare:
        #PNAV
        .text " Compare with File (COMPARE.MSP) lists the lines where this document and", NL
        .text " a file differ, as the MS-DOS FC command does. The document isn't changed.", NL, NL
        .text "     -    12  text      line 12 of the file, not in the document", NL
        .text "     +    14  text      line 14 of the document, not in the file", NL, NL
        .text " Go To puts the cursor at the one chosen in the list.", NL, NL
        .text " Where they differ, it looks up to 120 lines ahead in each for two lines", NL
        .text " in a row that match again. The file is read as this document would read", NL
        .text " it, so a document and its own file are the same. Files can have up to", NL
        .text " 8192 lines and 64 KB.", NL
        .byte 0

l_h_preview:
        #PNAV
        .text " Preview File (PREVIEW.MSP) shows a file's text in a box, to read without", NL
        .text " opening it. The document isn't changed.", NL, NL
        .text " Move through it with the cursor keys, F9 and F11, HOME and END, or the", NL
        .text " mouse and the scroll bar. ESC or Close ends it.", NL, NL
        .text " ASCII or PETSCII is judged from the start of the file, as Open judges it,", NL
        .text " and the line above the text says which. What can't be shown is a dot. A", NL
        .text " line wider than the box goes on over the next rows. Up to 64 KB is shown.", NL
        .byte 0

        .cerror * > $A000, "the help would reach the font image and the plugin window in bank 1"
