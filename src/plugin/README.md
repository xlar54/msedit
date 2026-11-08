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
| `src/plugins/datetime.asm` | An example: types the date and time at the cursor |

The shape of one
----------------

```
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"

        * = PLUGIN_BASE
        #PLUGIN_HEADER "&Sort Lines", "Sorts the selected lines", start

start:
        ...                             ; JSR API_... entries
        rts                             ; back to the editor

        .cerror * > PLUGIN_END + 1, "the plugin is too big"
```

* **Where it runs:** at `$8000`, with up to 16 KB of code and data, `$8000-$BFFF`. For more data, use
  the files or keep it in attic RAM. MSEdit puts its own code from there aside while the plugin runs.
* **Talking to the editor:** only through the `API_*` entries and the `PV_*` variable addresses in
  `msedit_api.inc`. They're at fixed addresses, so a plugin keeps working with later builds of the
  editor. Each variable entry holds the address of the editor's variable: load it into a base-page
  pointer to use it.
* **Versions:** the header says which interface version the plugin needs, `PLUGIN_API`. An editor with
  an older interface doesn't list it.
* **Undo:** everything a plugin does to the document is one step for Undo.
* **The base page:** free to use from `$02` to the editor's `zp_end`, including the library's `tmp0` to
  `tmp7` and `ptr0` to `ptr3`, but nothing is kept there between runs.
* **Files:** use the `API_OPEN` and related entries, not the KERNAL. They go through the editor's
  trampoline, which the KERNAL needs after the editor's takeover.

How MSEdit finds and runs them
------------------------------

At boot it lists drive 8's `*.MSP` files and reads each header: the load address must be `$8000`,
followed by `"MSP"`, the version and a `JMP`, then the menu text and the description. Up to eight are
listed. Choosing one copies the editor's code at `$7xxx-$BFFF` (the plugin window, see `src/main.asm`) to
bank 1, loads the plugin, calls its `JMP`, then copies the editor back and redraws.
