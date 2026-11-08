TODO
====

Test on real hardware first
---------------------------

Everything so far has run only in Xemu. Most likely to differ, in this order:

1. **The ROM font.** Graphics are read from `$29000`. Check PET-G and PET-L on real hardware, and with
   other ROM versions, against what BASIC shows.
2. **Drives and directories.** Xemu can't test DIR-type directories. On a CMD drive or sd2iec, check
   the type column, going in and up, and saving and opening in a subdirectory. On any drive, check that
   choosing an absent drive says so, without hanging.
3. **File access.** `MEGA65_NOTES.md` warns that KERNAL I/O after a takeover can behave differently
   on hardware. Try Open, Save, Save As over an existing file, and a write-protected disk. Check what
   the rename-to-itself test replies, and saving to a full disk: the old file must survive, and
   `MSEDITSAVE.TMP` must be gone afterwards.
4. **Exit to BASIC.** Check READY, that typing works, and the font and colours. The font pointer is
   restored from the value captured at boot; the IRQ state comes from IOINIT.
5. **The keyboard.** The test queue goes through the key mapping but not the `$D610` and `$D611`
   registers. `private/tools/edit_keyprobe.py` has checked the cursor keys and SHIFT in Xemu. Check
   ALT tapped alone, MEGA+letter, CTRL+letter, the cursor keys, and SHIFT and CTRL with each of them.
6. **The mouse.** The queue bypasses `lib/mouse.asm`, so the real mouse hasn't been exercised here.
   Check the pointer's speed and its position, and a click.
7. **Full Colour Mode at 80 columns.** Check for flicker or display errors, and that the sprites line up
   with the text cells.

Features
--------

- [ ] Selecting to the end of a line with the keyboard: SHIFT+HOME is End, so it can't also select.
      It needs a key of its own.
- [ ] Print: try it on a real printer. Tested in Xemu only by printing to a file, and ESC to stop isn't tested.
- [ ] Remember the chosen drive between runs.
- [ ] `MSEDIT.CFG` goes in the current directory of drive 8, which browsing can change.
- [ ] Creating and removing subdirectories (`MD`, `RD`, BASIC's `MKDIR`).
- [ ] CMD partitions (`CP`), and identifying drives with `M-R` if per-drive behaviour is ever needed.
- [ ] Characters above 127 from the keyboard: the queue gives Latin-1.
- [ ] Finding graphics: Find takes what's typed, so only text.
- [ ] Showing PETSCII colour codes as colours.
- [ ] Hold a menu's letter with ALT: not possible from the queue (ALT+F sends nothing). A matrix scan
      could do it.
- [ ] Help as a window to switch to with F6, as in the original.
- [ ] Multiple-column file list in Open.
- [ ] More than 144 files in the Open list.
- [ ] 50-row mode (`/H` in the original).

Library
-------

- [ ] `lib/kfile.asm` has the same exposure `kstream` had: it leaves the program's IRQ vector in RAM
      while the DOS runs. It should restore the boot vectors too.

## Hex editor

- Line ends aren't stored as bytes, so they can be deleted (joining two lines) but not typed over or
  inserted. A typed `0D` goes into the line as a character, and becomes a line end the next time the
  file is loaded.
- A line holds 255 bytes, so inserting into a full line, or joining two that wouldn't fit, is refused.
- It shows the document as it would be saved, which can differ from the file on disk: on loading,
  tabs in ASCII files become spaces, lines over 255 characters are split, and all line ends become
  one kind.

## Undo

- Running out of slots or history space gives up the oldest steps one at a time. A paste that needs
  many slots can take a while when the history holds a lot, as each step is a 64 KB move.
- After an undo the document always counts as changed, even if it's back to what was saved.
- New and Open clear the history, and it isn't kept across files.

## Mouse pointer

- [ ] On real hardware, check `TUI_HIDE_SLOP` (3 mouse counts) against a real mouse's jitter: the pointer shouldn't come back while typing, and shouldn't need much of a nudge.

## Plugins

- [ ] Try one on real hardware: loading from the disk, and the window coming back.
- [ ] Assembler plugin: `.include` and `.binary` (from the disk), `.proc`/`.block` scopes,
      `.section`/`.dsection`, `.for`, 64tass's functions, and a listing or label file.
- [ ] Assembler plugin: try a bigger real program (one of the library's examples, without its
      includes) against 64tass.
- [ ] BASIC plugin: try a program saved by it in BASIC 65 itself (LOAD, LIST, RUN); test on a newer ROM.
- [ ] The resident part must stay below `$8000` (`PLUGIN_BASE`): about 1 KB is left.
