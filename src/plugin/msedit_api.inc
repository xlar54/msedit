;=======================================================================================
; plugin/msedit_api.inc - what an MSEdit plugin includes. Interface version 1.
;
; A plugin is a PRG file named NAME.MSP on drive 8, assembled with --cbm-prg to load at
; PLUGIN_BASE ($8000), up to PLUGIN_END ($BFFF). It starts with a header giving one or more
; commands. MSEdit finds plugins at boot and lists their commands on a Plugins menu, which
; isn't there if there are none. Twelve commands in all, from every plugin, fit on it.
;
; Choosing a command: MSEdit puts the code that was at PLUGIN_BASE aside, loads the plugin
; there, calls the command's entry with JSR, and when it returns with RTS puts everything back
; and redraws. One command run is one step for Undo.
;
; A plugin talks to the editor only through the jump table and the variable table below.
; Their addresses never change: new entries go on the end and raise PLUGIN_API, and a plugin
; whose header asks for a newer version than the editor has isn't listed.
;
; A plugin may use the library's ptr0-ptr2, tmp0-tmp7 and txt_ptr on the base page. Any entry
; may change them, so set them up again after each call. Leave the rest alone: frame_count is
; the interrupt's. API_GETC changes X (and Y when it reads the next block). Don't call the
; KERNAL directly: use the file entries, which go through the editor's trampoline.
;=======================================================================================

PLUGIN_API      = 1                     ; the interface this file describes
PLUGIN_BASE     = $8000
PLUGIN_END      = $BFFF
PLUGIN_ATTIC    = $8780000              ; 128 KB of attic RAM that's the plugins' own, to
PLUGIN_ATTIC_END = $879FFFF             ;   $879FFFF: the editor never touches it

; The header, at PLUGIN_BASE:
;       #PLUGIN_BEGIN 2                         "MSP", the version, how many commands
;       #PLUGIN_COMMAND open                    a JMP to each: PLUGIN_BASE + 5 + 3 * n
;       #PLUGIN_COMMAND save
;       #PLUGIN_TEXT "&Open...", "Loads it"     each one's menu text (an & before a letter
;       #PLUGIN_TEXT "&Save...", "Saves it"     makes it the hot key) and status bar line
PLUGIN_BEGIN .macro count
        .text "MSP"
        .byte PLUGIN_API, \count
        .endmacro
PLUGIN_COMMAND .macro entry
        jmp \entry
        .endmacro
PLUGIN_TEXT .macro menu, desc
        .null \menu
        .null \desc
        .endmacro

;---------------------------------------------------------------------------------------
; entries: JSR to them
;---------------------------------------------------------------------------------------
API_TABLE       = $2016
; the document. A line is in the editor's line buffer (PV_BUF): byte 0 = its length, 0-255,
; then the characters, in the document's own format (PV_DOC_PET).
API_READ_LINE   = API_TABLE + 0         ; A/X = a line (from 0) -> the line buffer. Carry set if
                                        ;   there's no such line.
API_WRITE_LINE  = API_TABLE + 3         ; A/X = a line: the line buffer replaces it. Carry set if
                                        ;   there's no such line.
API_INSERT_LINE = API_TABLE + 6         ; A/X = a line (up to the line count): the line buffer goes
                                        ;   in before it. Carry set if there's no memory.
API_DELETE_LINE = API_TABLE + 9         ; A/X = a line: it goes. (The last line left is emptied.)
API_NEW_DOC     = API_TABLE + 12        ; an empty, untitled document. Asks nothing: ask first.
API_GOTO        = API_TABLE + 15        ; A/X = a line, Y = a column: the cursor goes there, and
                                        ;   any selection goes
API_TYPE        = API_TABLE + 18        ; A = an ASCII character: typed at the cursor, as from the
                                        ;   keyboard (it replaces a selection). Converted to the
                                        ;   document's format.
API_NEWLINE     = API_TABLE + 21        ; RETURN at the cursor
API_SELECTION   = API_TABLE + 24        ; carry clear if there's a selection: PV_SEL is then its
                                        ;   start line (word), column, end line (word), column
; the screen
API_DIALOG      = API_TABLE + 27        ; A/X = a dialog table, made with lib/tui/tui_dialog.inc: A = the
                                        ;   button pressed (0 = cancelled). See lib/tui/tui_dialog.asm
API_MSGBOX      = API_TABLE + 30        ; A/X = text, Y = 0 OK, 1 Yes/No/Cancel, 2 OK/Cancel:
                                        ;   A = 1 OK or Yes, 2 No, 0 Cancel
API_FILE_DIALOG = API_TABLE + 33        ; A = 0 Open, 1 Save: A = 1 and the name in PV_FILE_NAME
                                        ;   if one was chosen, A = 0 if cancelled. (It starts with
                                        ;   PV_FILE_NAME's name. Saving: ask before replacing.)
API_STATUS      = API_TABLE + 36        ; A/X = text for the status bar, until the editor redraws it
; files (lib/kstream.asm: on drive PV_KST_DEV)
API_OPEN        = API_TABLE + 39        ; A = the name's length in PV_KST_NAME, with PV_KST_SA set.
                                        ;   Carry set = failed.
API_GETC        = API_TABLE + 42        ; A = the next byte, carry set at the end. API_REWIND first.
API_WRITE       = API_TABLE + 45        ; PV_KST_COUNT bytes from PV_KS_BUF
API_CLOSE       = API_TABLE + 48
API_DOS_STATUS  = API_TABLE + 51        ; the drive's status into PV_KS_BUF: A = its number
API_NAME        = API_TABLE + 54        ; A/X = a name as typed, Y = where in PV_KST_NAME: Y = the end
API_NAME_RAW    = API_TABLE + 57        ; the same, copied as it is (",S,W" and so on)
API_REWIND      = API_TABLE + 60
; characters
API_TO_DOC      = API_TABLE + 63        ; A = ASCII: A = that character in the document's format
API_FROM_DOC    = API_TABLE + 66        ; and back
API_TABLE_END   = API_TABLE + 69

;---------------------------------------------------------------------------------------
; variables: each entry is the address of one of the editor's variables
;---------------------------------------------------------------------------------------
API_VARS        = API_TABLE_END
PV_LINES        = API_VARS + 0          ; word: how many lines
PV_LINE         = API_VARS + 2          ; word: the cursor's line
PV_COL          = API_VARS + 4          ; byte: the cursor's column
PV_BUF          = API_VARS + 6          ; 256 bytes: the line buffer
PV_DOC_PET      = API_VARS + 8          ; byte: 1 = PETSCII, 0 = ASCII
PV_DOC_EOL      = API_VARS + 10         ; byte: line ends 0 CR+LF, 1 CR, 2 LF
PV_NAME         = API_VARS + 12         ; the document's name, zero-terminated ("" = Untitled)
PV_KST_DEV      = API_VARS + 14         ; byte: the drive
PV_KST_SA       = API_VARS + 16         ; byte: the secondary address for API_OPEN
PV_KST_NAME     = API_VARS + 18         ; 64 bytes: the name for API_OPEN
PV_KS_BUF       = API_VARS + 20         ; 256 bytes
PV_KST_COUNT    = API_VARS + 22         ; byte
PV_KST_ST       = API_VARS + 24         ; byte: the KERNAL's status after a read or write
PV_FILE_NAME    = API_VARS + 26         ; the file dialog's name
PV_SEL          = API_VARS + 28         ; after API_SELECTION
PV_MODIFIED     = API_VARS + 30         ; byte: 1 = unsaved changes
API_VARS_END    = API_VARS + 32
