;=======================================================================================
; edit/edit_buf.asm - the text, in attic RAM. Needs lib/dma.asm.
;
; Every line is a fixed 256-byte slot: byte 0 = length, then up to 255 characters. A line
; table maps line numbers to slot numbers, so inserting or deleting lines only moves
; two-byte table entries, memory never fragments and any line is one lookup away.
;
; Attic layout:
;   $8000000 - $877FFFF  text slots ($7800 = 30,720 of them)
;   $8780000 - $879FFFF  the plugins' (PLUGIN_ATTIC in plugin/msedit_api.inc): never touched here
;   $87A0000             the undo history (edit_undo.asm)
;   $87B0000             line table (2 bytes a line)
;   $87C0000             clipboard's line table
;   $87D0000             stack of free slots
;   $87E0000             scratch for moving table entries
;   $87F0000             the TUI's saved screens (TUI_LAYER_BASE)
;
; ed_buf holds the current line in chip RAM while it's being edited: ed_buf[0] = length,
; ed_buf[1..] = characters. ed_flush writes it back.
;=======================================================================================

BUF_MAX_SLOTS   = $7800
BUF_T_UNDO      = $7A
BUF_T_LINES     = $7B                   ; address bits 16-23 of each table
BUF_T_CLIP      = $7C
BUF_T_FREE      = $7D
BUF_T_SCRATCH   = $7E
BUF_MAX_LINE    = 255

buf_lines:      .word 1                 ; lines in the document
buf_fresh:      .word 0                 ; next never-used slot
buf_nfree:      .word 0                 ; slots on the free stack
clip_lines:     .word 0                 ; lines on the clipboard
l_buf_w:        .word 0
l_buf_n:        .word 0
l_buf_at:       .word 0

; ptr0 = table Y's entry for index A/X
l_buf_entry:
        sty ptr0+2
        asl
        sta ptr0
        txa
        rol
        sta ptr0+1
        lda #8
        sta ptr0+3
        rts

; A/X = line -> A/X = its slot
buf_slot:
        ldy #BUF_T_LINES
; Y = table, A/X = index -> A/X = entry
buf_get:
        jsr l_buf_entry
        phz
        ldz #1
        lda [ptr0],z
        tax
        dez
        lda [ptr0],z
        plz
        rts

; Y = table, A/X = index; l_buf_w = value to store
buf_put:
        jsr l_buf_entry
        phz
        ldz #0
        lda l_buf_w
        sta [ptr0],z
        inz
        lda l_buf_w+1
        sta [ptr0],z
        plz
        rts

; A/X = slot: ed_lp points at it
buf_slotptr:
        sta ed_lp+1
        stx ed_lp+2
        lda #0
        sta ed_lp
        lda #8
        sta ed_lp+3
        rts

; start with an empty document, nothing on the clipboard
buf_init:
        lda #0
        sta ue_off
        sta ue_new
        sta ue_kind
        sta buf_fresh
        sta buf_fresh+1
        sta buf_nfree
        sta buf_nfree+1
        sta clip_lines
        sta clip_lines+1
        lda #1
        sta buf_lines
        lda #0
        sta buf_lines+1
        jsr buf_alloc_empty
        sta l_buf_w
        stx l_buf_w+1
        lda #0
        tax
        ldy #BUF_T_LINES
        jmp buf_put

; an empty document, keeping what's on the clipboard
buf_clear_doc:
        jsr ue_reset
        lda buf_lines
        sta l_buf_n
        lda buf_lines+1
        sta l_buf_n+1
        lda #0
        tax
        jsr buf_free_lines
        lda #1
        sta buf_lines
        lda #0
        sta buf_lines+1
        jsr buf_alloc_empty
        sta l_buf_w
        stx l_buf_w+1
        lda #0
        tax
        ldy #BUF_T_LINES
        jmp buf_put

; -> A/X = a slot, carry set if there are none left. The undo history gives way if it must.
buf_alloc:
-       jsr l_buf_alloc_raw
        bcc +
        jsr ue_reclaim
        bcc -
        sec
+       rts

l_buf_alloc_raw:
        lda buf_nfree
        ora buf_nfree+1
        beq l_buf_a_new
        lda buf_nfree
        bne +
        dec buf_nfree+1
+       dec buf_nfree
        lda buf_nfree
        ldx buf_nfree+1
        ldy #BUF_T_FREE
        jsr buf_get
        clc
        rts
l_buf_a_new:
        lda buf_fresh+1
        cmp #>BUF_MAX_SLOTS
        bcc +
        sec
        rts
+       lda buf_fresh
        ldx buf_fresh+1
        inc buf_fresh
        bne +
        inc buf_fresh+1
+       clc
        rts

; the same, with its length set to 0
buf_alloc_empty:
        jsr buf_alloc
        bcs +
        pha
        phx
        jsr buf_slotptr
        phz
        ldz #0
        lda #0
        sta [ed_lp],z
        plz
        plx
        pla
        clc
+       rts

; A/X = slot to give back
buf_free:
        sta l_buf_w
        stx l_buf_w+1
        lda buf_nfree
        ldx buf_nfree+1
        ldy #BUF_T_FREE
        jsr buf_put
        inc buf_nfree
        bne +
        inc buf_nfree+1
+       rts

; carry set unless there are A slots free
buf_room:
        sta l_buf_n
        lda #0
        sta l_buf_n+1
; carry set unless there are l_buf_n slots free. The undo history gives way if it must.
buf_room_n:
-       jsr l_buf_room
        bcc +
        jsr ue_reclaim
        bcc -
        sec
+       rts

l_buf_room:
        ; available = nfree + (MAX - fresh)
        sec
        lda #<BUF_MAX_SLOTS
        sbc buf_fresh
        sta l_buf_w
        lda #>BUF_MAX_SLOTS
        sbc buf_fresh+1
        sta l_buf_w+1
        clc
        lda l_buf_w
        adc buf_nfree
        sta l_buf_w
        lda l_buf_w+1
        adc buf_nfree+1
        sta l_buf_w+1
        lda l_buf_w+1
        cmp l_buf_n+1
        bcc l_buf_r_no
        bne l_buf_r_yes
        lda l_buf_w
        cmp l_buf_n
        bcc l_buf_r_no
l_buf_r_yes:
        clc
        rts
l_buf_r_no:
        sec
        rts

; set ptr1 = line-table entry A/X (source)
l_buf_src:
        sta ptr1
        stx ptr1+1
        asl ptr1
        rol ptr1+1
        lda #BUF_T_LINES
        sta ptr1+2
        lda #8
        sta ptr1+3
        rts
l_buf_dst:
        sta ptr2
        stx ptr2+1
        asl ptr2
        rol ptr2+1
        lda #BUF_T_LINES
        sta ptr2+2
        lda #8
        sta ptr2+3
        rts
l_buf_scr_src:
        lda #0
        sta ptr1
        sta ptr1+1
        lda #BUF_T_SCRATCH
        sta ptr1+2
        lda #8
        sta ptr1+3
        rts
l_buf_scr_dst:
        lda #0
        sta ptr2
        sta ptr2+1
        lda #BUF_T_SCRATCH
        sta ptr2+2
        lda #8
        sta ptr2+3
        rts

; tmp5 = (buf_lines - l_buf_at) * 2: the entries from the insertion point on
l_buf_tail:
        sec
        lda buf_lines
        sbc l_buf_at
        sta tmp5
        lda buf_lines+1
        sbc l_buf_at+1
        sta tmp5+1
        asl tmp5
        rol tmp5+1
        rts

; open a gap of l_buf_n entries at line A/X. buf_lines grows. (The DMAgic has no overlap
; handling that suits: copy out to scratch and back.)
buf_open_gap:
        jsr ue_log_gap
        sta l_buf_at
        stx l_buf_at+1
        jsr l_buf_tail
        lda tmp5
        ora tmp5+1
        beq l_buf_og_done
        lda tmp5
        pha
        lda tmp5+1
        pha
        lda l_buf_at
        ldx l_buf_at+1
        jsr l_buf_src
        jsr l_buf_scr_dst
        jsr dma_copy_far
        pla
        sta tmp5+1
        pla
        sta tmp5
        jsr l_buf_scr_src
        clc
        lda l_buf_at
        adc l_buf_n
        pha
        lda l_buf_at+1
        adc l_buf_n+1
        tax
        pla
        jsr l_buf_dst
        jsr dma_copy_far
l_buf_og_done:
        clc
        lda buf_lines
        adc l_buf_n
        sta buf_lines
        lda buf_lines+1
        adc l_buf_n+1
        sta buf_lines+1
        rts

; insert one line, slot l_ins_slot, at line A/X
buf_insert:
        pha
        phx
        lda #1
        sta l_buf_n
        lda #0
        sta l_buf_n+1
        plx
        pla
        pha
        phx
        jsr buf_open_gap
        plx
        pla
        pha
        lda l_ins_slot
        sta l_buf_w
        lda l_ins_slot+1
        sta l_buf_w+1
        pla
        ldy #BUF_T_LINES
        jmp buf_put
l_ins_slot:     .word 0

; remove l_buf_n entries at line A/X (the caller frees the slots)
buf_remove:
        sta l_buf_at
        stx l_buf_at+1
        ; tail starts at at + n
        clc
        adc l_buf_n
        sta l_buf_src_i
        txa
        adc l_buf_n+1
        sta l_buf_src_i+1
        sec
        lda buf_lines
        sbc l_buf_src_i
        sta tmp5
        lda buf_lines+1
        sbc l_buf_src_i+1
        sta tmp5+1
        asl tmp5
        rol tmp5+1
        lda tmp5
        ora tmp5+1
        beq l_buf_rm_done
        ; moving down never overlaps badly: the DMAgic copies upwards
        lda l_buf_src_i
        ldx l_buf_src_i+1
        jsr l_buf_src
        lda l_buf_at
        ldx l_buf_at+1
        jsr l_buf_dst
        jsr dma_copy_far
l_buf_rm_done:
        sec
        lda buf_lines
        sbc l_buf_n
        sta buf_lines
        lda buf_lines+1
        sbc l_buf_n+1
        sta buf_lines+1
        rts
l_buf_src_i:    .word 0

; copy line A/X into ed_buf
buf_read:
        jsr buf_slot
; copy slot A/X into ed_buf
buf_read_slot:
        sta ptr1+1
        stx ptr1+2
        lda #0
        sta ptr1
        lda #8
        sta ptr1+3
        lda #<ed_buf
        sta ptr2
        lda #>ed_buf
        sta ptr2+1
        lda #0
        sta ptr2+2
        sta ptr2+3
        sta tmp5
        lda #1
        sta tmp5+1                      ; 256 bytes
        jmp dma_copy_far

; copy ed_buf into line A/X
buf_write:
        jsr ue_log_write
        jsr buf_slot
; copy ed_buf into slot A/X
buf_write_slot:
        sta ptr2+1
        stx ptr2+2
        lda #0
        sta ptr2
        lda #8
        sta ptr2+3
        lda #<ed_buf
        sta ptr1
        lda #>ed_buf
        sta ptr1+1
        lda #0
        sta ptr1+2
        sta ptr1+3
        sta tmp5
        lda #1
        sta tmp5+1
        jmp dma_copy_far

; give back the slots of l_buf_n lines from line A/X, unless the undo history takes them
buf_free_lines:
        jsr ue_log_lines
        bcs +
        rts
+       sta l_buf_fi
        stx l_buf_fi+1
        lda l_buf_n
        sta l_buf_fn
        lda l_buf_n+1
        sta l_buf_fn+1
l_buf_fl:
        lda l_buf_fn
        ora l_buf_fn+1
        beq l_buf_fl_end
        lda l_buf_fi
        ldx l_buf_fi+1
        jsr buf_slot
        jsr buf_free
        inc l_buf_fi
        bne +
        inc l_buf_fi+1
+       lda l_buf_fn
        bne +
        dec l_buf_fn+1
+       dec l_buf_fn
        bra l_buf_fl
l_buf_fl_end:
        rts
l_buf_fi:       .word 0
l_buf_fn:       .word 0
