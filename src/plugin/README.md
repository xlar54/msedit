Writing an MSEdit plugin
========================

A plugin adds a command to MSEdit's **Plugins** menu. The editor works the same without any, and the
menu is only there when there are some.

The files
---------

| File | What |
|---|---|
| `src/plugin/msedit_api.inc` | Everything a plugin needs: the header macro, the entries and the variables, each documented |
| `src/plugins/NAME.asm` | A plugin. `build.bat` assembles each one into `NAME.MSP` and puts it on the disk |
| `src/plugins/datetime.asm` | A small example: types the date and time at the cursor |
| `src/plugins/basic.asm` | A bigger one, with two commands: BASIC 65 programs to text and back |
| `src/plugins/asm.asm` | The biggest: a 64tass-compatible assembler. `asm_ops.inc` is its instruction table, made from 64tass itself |
| `src/plugins/disasm.asm` | The disassembler, from the same table |
| `src/plugins/calc.asm` | The calculator: the assembler's expressions (`expr.inc`), and a dialog |
| `src/plugins/compare.asm` | Compare with File: a dialog with a list, filled from attic RAM by its provider |
| `src/plugins/preview.asm` | Preview File: a file in a scrolling list |
| `src/plugins/reflow.asm` | Word wrap: reading, deleting and inserting lines, and a dialog |
| `src/plugins/expr.inc` | 64tass expressions, for any plugin: what it needs from the plugin is at its top |
| `src/lib/tui/tui_dialog.inc` | The dialog table format, for `API_DIALOG`: include it to make a dialog |

The shape of one
----------------

```
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 2                 ; how many commands
        #PLUGIN_COMMAND sort            ; a JMP to each
        #PLUGIN_COMMAND reverse
        #PLUGIN_TEXT "&Sort Lines", "Sorts the selected lines"         ; each one's menu
        #PLUGIN_TEXT "&Reverse Lines", "Reverses the selected lines"   ; text and description

sort:
        ...                             ; JSR API_... entries
        rts                             ; back to the editor

        .cerror * > PLUGIN_END + 1, "the plugin is too big"
```

* **Where it runs:** at `$8000`, with up to 16 KB of code and data, `$8000-$BFFF`. For more data, use
  the files, or `PLUGIN_ATTIC`: 128 KB of attic RAM that the editor never touches. MSEdit puts its own code from there aside while the plugin runs.
* **Talking to the editor:** only through the `API_*` entries and the `PV_*` variable addresses in
  `msedit_api.inc`. They're at fixed addresses, so a plugin keeps working with later builds of the
  editor. Each variable entry holds the address of the editor's variable: load it into a base-page
  pointer to use it.
* **Versions:** the header says which interface version the plugin needs, `PLUGIN_API`. An editor with
  an older interface doesn't list it.
* **Undo:** everything a plugin does to the document is one step for Undo.
* **The base page:** use the library's `ptr0`-`ptr2`, `tmp0`-`tmp7` and `txt_ptr`. Any entry may change
  them, so set them up again after each call. Leave the rest alone: `frame_count` is the interrupt's.
* **Reading files:** `API_GETC` changes X, and Y when it reads the next block. Keep counters in memory.
* **Files:** use the `API_OPEN` and related entries, not the KERNAL. They go through the editor's
  trampoline, which the KERNAL needs after the editor's takeover.

How MSEdit finds and runs them
------------------------------

At boot it lists drive 8's `*.MSP` files and reads each header: the load address must be `$8000`,
followed by `"MSP"`, the version, how many commands (1-12), a `JMP` for each, then each one's menu text
and description. Up to twelve commands are listed, from all the plugins together. Choosing one copies the editor's code at `$7xxx-$BFFF` (the plugin window, see `src/main.asm`) to
bank 1, loads the plugin, calls its `JMP`, then copies the editor back and redraws.
