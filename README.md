MSEdit
===========

A full-screen text editor for the MEGA65 that works like the MS-DOS 6 editor: pull-down menus,
dialogs, a clipboard, find and change, and both the keyboard and a 1351 mouse throughout. The text
lives in attic RAM, so a document can reach about 30,700 lines of up to 255 characters each.

The text user interface is a separate library in [`src/lib/tui/`](src/lib/tui/README.md), for use in other
programs.

This is an independent program. It isn't connected with Microsoft and contains none of its code or
text.

Build
-----

Run `build.bat`. It assembles `src/main.asm` with 64tass and writes `target/MSEdit.d81` with c1541.

Run
---

`run.bat` builds it and starts Xemu. `MSEDIT.HLP` holds the help text: keep it with the program, on
drive 8. Without it the editor still runs, but Help can't open. On a real MEGA65, mount the D81: `AUTOBOOT.C65` starts it, or
`RUN "MSEDIT"`. Open and Save As choose among drives 8 to 11.

The disk also has `MEGA65.TXT`, a short document about the machine to try the editor on. It comes from
`src/assets/mega65.seq`.

Controls
--------

Tap ALT, then a menu's letter and a command's letter. MEGA plus a menu's letter opens that menu.
F1 or HELP opens the help, which lists everything.

The MEGA65 has no PgUp, PgDn, End or Insert keys, and some of the MS-DOS editor's combinations can't
be made, so these differ from it:

| Action | Key |
|---|---|
| Page up, page down | F9, F11 |
| End of line | SHIFT+HOME |
| Top of file, end of file | CTRL+HOME, CTRL+SHIFT+HOME |
| Backspace | INST/DEL |
| Delete at the cursor | CTRL+G or ALT+INST/DEL |
| Insert / overtype | SHIFT+INST/DEL or CTRL+V |
| Cut, copy, paste | MEGA+X, MEGA+C, MEGA+V |
| Undo, redo (an addition) | MEGA+Z, MEGA+Y |
| Go to a line, or an offset in the hex editor (an addition) | MEGA+G |
| The mouse pointer hides while typing, and returns when the mouse moves or clicks (an addition) | |
| A `*` after the name in the title: unsaved changes (an addition) | |
| Lines, words, characters and the room left (an addition) | Options > Statistics |
| Select all (an addition: not in the original) | MEGA+A |
| Change the case of the selection: UPPER, lower, Sentence, Capitalize Each Word, camelCase, tOGGLE (an addition) | Edit > Change Case |
| Switch between the text and hex editors (an addition) | MEGA+B, or Edit > Hex Editor; ESC also goes back |
| In the hex editor: type over the selected byte, insert a byte before it, delete it | Hex digits; INST (SHIFT+DEL); DEL |
| Select | SHIFT + a movement key |
| Next link in help, next field in a dialog | TAB |

The WordStar keys work as in the original: CTRL+S, D, A, F, E, X, R, C, W, Z, G, H, T, V, Y, N, L, P,
CTRL+Q with S, D, E, X, Y, F, A or 0-3, and CTRL+K with 0-3.

**The mouse** works everywhere: menus (click, or press, drag and release), placing the cursor,
dragging to select, double-clicking a word, scroll bars, and every dialog control. The right button
opens help. The pointer appears the first time the mouse moves.

Architecture
------------

| Where | What |
|---|---|
| `src/lib/tui/` | Reusable: screen, events, menus, dialogs, file dialog, help viewer |
| `src/edit/edit_buf.asm` | The text in attic RAM |
| `src/edit/edit_core.asm` | Editing, selection, clipboard and find: no drawing or input |
| `src/edit/edit_view.asm` | Draws the document window and status bar |
| `src/edit/edit_file.asm` | Load, save and directory |
| `src/edit/edit_ui.asm` | Menus and dialogs as data, and the main loop |
| `src/edit/edit_pet.asm` | ASCII and PETSCII: showing, typing and converting |
| `src/edit/edit_undo.asm` | Undo and redo |
| `src/edit/edit_plugin.asm`, `edit_api.asm`, `edit_plugins.asm` | Plugins: running them, the interface table, finding them |
| `src/edit/edit_help.asm` | The help text, assembled by itself into `MSEDIT.HLP` |
| `src/plugin/`, `src/plugins/` | The plugin interface, and the plugins (see `src/plugin/README.md`) |
| `src/lib/` | The MEGA65 library. Used here: `system`, `dma`, `mouse`, `hwsprite`, and `kstream`, new for this project |

* **Screen:** 80x25 in Full Colour Mode, so each cell has its own foreground and background. See
  `src/lib/tui/README.md`.
* **Text:** every line is a fixed 256-byte slot in attic RAM, found through a table of slot numbers.
  Inserting and deleting lines only moves table entries, memory never fragments, and any line is one
  lookup away. The current line is edited in chip RAM and written back when the cursor leaves it.
* **Files:** `lib/kstream.asm` streams SEQ and PRG files through the KERNAL, a block at a time, from a
  trampoline below `$2000` that puts the boot environment back for each job.
* **Saving:** renaming a file to its own name tells whether it's on disk, without changing it. An
  existing file is replaced only after the new text has been written in full to `MSEDITSAVE.TMP`, so a
  full disk or a failed write leaves the old file untouched. This briefly needs room for both.
* **Settings:** colours, scroll bars and tab stops are kept in `MSEDIT.CFG` on drive 8, written when
  Display's OK changes them and read once at boot, before the takeover. If the file is missing or
  damaged, the defaults apply.
* **Exit:** returns to BASIC's READY prompt, restoring the base page and stack from the start.

Memory:

| What | Where |
|---|---|
| Program: resident part | `$2001`-about `$7C00`, with the plugin interface at `$2015` |
| Program: plugin window | About `$7C00`-`$BFFF`. Saved to bank 1 at `$1A000` while a plugin runs at `$8000` |
| Line buffers, then other buffers (cleared at boot) | `$C000`-about `$CA50`, not in the program file |
| kstream trampoline, BASIC's saved state, disk buffer | `$1600`-`$1EFF` |
| Screen RAM | `$12000` |
| File list and path | `$13000`-`$13DEF` |
| Help text, loaded at boot | `$14000`-about `$17100` (up to `$19FFF`) |
| Font image, while starting up | `$1A000`-`$1A7FF` (the plugin window's place later) |
| Colour RAM | `$FF80800` |
| Glyphs | `$40000`-`$5FFFF` |
| Text slots | Attic `$8000000`-`$877FFFF` |
| Plugins' own memory | Attic `$8780000`-`$879FFFF` (128 KB) |
| Undo history | Attic `$87A0000` (old text stays in text slots) |
| Line table, clipboard table, free stack, scratch | Attic `$87B0000`, `$87C0000`, `$87D0000`, `$87E0000` |
| Saved screens | Attic `$87F0000` |

Known differences from the MS-DOS editor
----------------------------------------

* The keys in the table above.
* **Print** goes to a Commodore-style printer on device 4 or 5. There's no **Help Path**, as the help is built in.
* **PETSCII:** an addition. Documents can be PETSCII as well as ASCII: see below.
* Open and Save As have one list, with a file type column, and buttons for drives 8 to 11, in place of
  the Files and Dirs/Drives lists. Subdirectories are entries in it, as DIR or CBM, with `..` for the
  parent.
* Help is a window you close before going back to the text, rather than one you switch to with F6.
* File names are forced to upper case as you type, as on DOS. Text isn't converted between ASCII and
  PETSCII, and tabs become spaces on loading.
* Change's Find and Verify goes from the cursor to the end of the document, without wrapping round.
* A saved file is always SEQ, even if it was opened as a PRG.

Plugins
-------

Plugins add commands to a **Plugins** menu, between Options and Help. MSEdit is complete without
them: if there are no `*.MSP` files on drive 8, the menu isn't there. `src/plugin/README.md` says how
to write one. Up to twelve commands are listed, from all of them. The disk comes with eight:

| Plugin | Commands |
|---|---|
| `ASM.MSP` | **Assemble** assembles the document, 64tass source for the 45GS02, into a `PRG`. |
| `DISASM.MSP` | **Disassemble Program** lists a `PRG` as 45GS02 source in a new document. It assembles back, with `ASM.MSP` or 64tass, to the same bytes. |
| `CALC.MSP` | **Calculator** works out an expression and shows it in decimal and hex, to insert at the cursor. **Evaluate Selection** replaces the selected expression with its value. |
| `COMPARE.MSP` | **Compare with File** lists the lines where the document and a file differ, and goes to one. |
| `PREVIEW.MSP` | **Preview File** shows a file's text in a box to scroll through, without opening it. |
| `REFLOW.MSP` | **Reflow Paragraphs** fills paragraphs again to a width (word wrap): the one at the cursor, the selected lines or all of them. |
| `BASIC.MSP` | **Open BASIC Program** lists a tokenized BASIC 65 `PRG` as a new text document. **Save as BASIC Program** tokenizes the document into a `PRG` at `$2001`. |
| `DATETIME.MSP` | **Insert Date and Time** types the date and time at the cursor, from the real-time clock. |

The assembler takes the same source as `64tass --cbm-prg -C`, and makes the same bytes:

* **Instructions:** every 6502, 65C02, 65CE02 and 45GS02 instruction and addressing mode. That
  includes `[zp],z`, the Q instructions (`ldq`, `adq`, `asl q` and so on) and `rmb`/`bbr n,zp`.
  Branches go long when a short one won't reach, and zero page is used where it fits; `@b` and
  `@w` choose.
* **Labels:** labels (case sensitive), constants (`=`, `:=`, `.var`), `_local` labels, `+` and `-`
  anonymous labels, `* =` and `*`.
* **Expressions:** C's operators with 64tass's precedence, division rounding down as 64tass's does,
  `<` and `>`, and numbers in hex, binary, decimal and `'c'`.
* **Directives:** `.byte` `.char` `.text` `.null` `.word` `.addr` `.rta` `.long` `.dword` (with `?`),
  `.fill`, `.align`, `.enc "none"`/`"screen"`, `.if`/`.elsif`/`.else`/`.endif` and `.ifeq` and the
  rest, `.macro` and `.segment` (`\1`, `\name`, defaults), `.rept`, `.virtual`, `.logical`,
  `.comment`, `.cerror`/`.error`, `.cpu`, `.end`.
* **Passes:** as many as it takes for the sizes to settle, up to 10.

Not yet: `.include`, `.binary`, `.proc`/`.block` scopes, `.section`, `.for`, and 64tass's functions.
Mnemonics are also taken in capitals (64tass with `-C` takes them only in lower case). An error is
shown with its line number and the cursor goes to it. If all is well, it says where the program is and
how big, and offers to save it, under the document's name without its extension.

The disassembler lists a BASIC line at `$0801` or `$2001` (the `SYS` line) as `.byte` lines, then
goes through the rest an instruction at a time, with `.byte` for anything that isn't one. Jump, branch
and data addresses inside the program get labels (`L2010`). To come back as the same bytes, an
absolute operand under `$100` is written with `@w`, and a long branch that a short one would reach is
left as `.byte` (the assembler would choose the short one).

The calculator takes the assembler's expressions: 32-bit and signed, 64tass's operators, and numbers
as `123`, `$7B`, `%1111011` or `'c'`. Evaluate Selection writes the value in hex if the expression
starts with `$`, and in decimal otherwise.

Compare with File works as MS-DOS's `FC` does: through both a line at a time, and where they
differ, on to the nearest place within 120 lines of each where two lines in a row match again. The
list shows `- 12  text` for line 12 of the file, missing from the document, and `+ 14  text` for line
14 of the document, not in the file. The file is read as the editor would open it in the document's
format, so a document compared with its own file shows nothing. Files go up to 8192 lines and 64 KB.

Preview judges ASCII or PETSCII from the file's first block, as Open does, and shows the text as
ASCII with a `.` for anything it can't show. A line wider than the box goes on over the next rows.
The cursor keys, F9 and F11, HOME and END, the mouse and the scroll bar move through it; ESC or Close
ends it. Up to 64 KB is shown; a bigger file says it's been cut short.

Reflow takes a paragraph to be the lines between blank ones. The first line keeps its indent, and
the rest take the second line's, so lists and hanging indents stay as they are. Spaces between words
become one, and a word longer than the width gets a line of its own.

The BASIC plugin reads the keyword tables from the machine's own ROM, so it matches the BASIC it
runs. A listed program saves back byte for byte: control codes in strings stay as their bytes (shown
reversed), and tokens the ROM doesn't know stay as theirs. Saving tokenizes the longest keyword at
each place, except in quotes, after `REM` and in `DATA`. The lines are saved in the order of their
numbers, as BASIC keeps them, so they can be typed in any order. Every line needs a number, none may
be over 63999, and none may be used twice; if one is, nothing is saved, and the cursor goes to the
line with a message saying what's wrong (for a number used twice, the other line it's on). The
document gets no name, so File > Save can't overwrite the program with text.

ASCII and PETSCII
-----------------

Each document is ASCII or PETSCII. A new one is PETSCII, upper and lower case, with CR line ends.
Loading guesses from the first block, and takes PETSCII if nothing says otherwise. The status bar shows
`ASCII`, `PET-L` or `PET-G`. Options > Text Format changes it at any time: that only changes how the
bytes show, unless Convert is ticked. Files are always saved byte for byte, so a wrong guess does no
harm, except that tabs in a file loaded as ASCII have already become spaces.

Control codes stay in the file and show reversed, as in quote mode. Edit > Insert Character (MEGA+I)
reaches every character, and pasting between the two formats converts, warning about anything with no
equivalent.

The font: letters, digits, punctuation and lines keep the bundled style. PETSCII's graphics are read
from the ROM font at `$29000` at startup. CP437 characters above 127 aren't shown (a reversed `?`), but
those bytes are saved unchanged. A program using the TUI can have the whole CP437 font instead:
`TUI_CHARSET = 0`, the default.

Testing
-------

Tested in Xemu only: `private/tools/edit_test.py` plays keys and mouse events through the TUI's test
queue and checks the screen, the editor's state and the files on the disk image.

**Not yet tested on real hardware.** See `TODO.md` for what to check first.

Note: this is a 45GS02 target. `STZ` stores the Z register, not zero; use `LDA #0 / STA`. See
`docs/MEGA65_NOTES.md` for MEGA65 programming notes, and `.claude/CLAUDE.md` for the short list of
gotchas.

`tools/` holds only the scripts the build needs. `private/` is gitignored. It holds local notes,
the library examples, test and development tools, temporary data and the MEGA65 book, so none of
them are published.

Licence
-------

MSEdit is free software, under the GNU General Public License, version 3: see [`LICENSE`](LICENSE).
You may use, change and share it, and anything made from it, under the same terms.

Bundled tools
-------------

The repo root includes two Windows command-line tools that `build.bat` runs:

| Tool | Used for | Project | Source |
|---|---|---|---|
| `64tass.exe` (v1.60.3243) | Assembler | [64tass](https://tass64.sourceforge.net/) | [SourceForge](https://sourceforge.net/projects/tass64/) |
| `c1541.exe` (VICE 3.9) | Writes the D81 | [VICE](https://vice-emu.sourceforge.io/) | [GitHub mirror](https://github.com/VICE-Team/svn-mirror) |

These are separate projects by their own authors, distributed under the GNU GPL, and included
unmodified so that the project builds without installing anything else. Their licences apply to them,
not to this project.

The font in `src/lib/tui/tui_font.asm` comes from the author's `mega-ip` project, which labels it "IBM PC
CGA ROM, public domain".
