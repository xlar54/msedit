;=======================================================================================
; edit/edit_undo.asm - undo and redo.
;
; edit_buf.asm tells this file about every change to the document, as it happens:
;   a line's rewritten: the new text goes to a fresh slot and the old slot joins the history
;   lines are inserted: their place and number are noted
;   lines are removed: their slots join the history instead of being freed
; So undoing never copies text: it puts slots back in the line table. Undoing a change logs the
; opposite change on the other stack, which is all redo is.
;
; The history is two stacks of records in one 64 KB block of attic: undo grows up from the bottom,
; redo down from the top. Old text stays in slots from the document's own pool, so history can
; run the document out of memory. That's never allowed to stop an edit: running out of slots, or
; of room for records, gives up the oldest groups first. Only if the command being logged is all
; that's left does the history go, and then nothing more is logged until the next command.
;
; A group of records, starting with a UE_G holding the cursor, is what one undo takes back. Every
; event starts a new group, unless it continues the typing or deleting of the event before.
;=======================================================================================

UE_TOP          = $FFF0                 ; the redo stack's empty position
UE_REC          = 10                    ; bytes in a record

UE_G            = 1                     ; the start of a group. The state before it:
                                        ;   +1 line, +3 column (hex: +1 the offset's 3 bytes),
                                        ;   +4 selected, +5 anchor line, +7 anchor column, +8 flags
UE_W            = 2                     ; +1 line, +3 the slot it had
UE_I            = 3                     ; +1 line, +3 how many: they were inserted
UE_R            = 4                     ; +1 line, +3 how many: they were removed. The record,
                                        ;   then their slots as words in line order, then the
                                        ;   record again: it can be read from either end.

UE_F_PET        = 1                     ; flags: doc_pet
UE_F_EOL        = 2                     ;   doc_eol, 2 bits
UE_F_HEX        = 8                     ;   the hex editor was showing
UE_F_SET        = 16                    ;   tui_pet_set

UE_K_TYPE       = 1                     ; kinds of event that continue a group
UE_K_BKSP       = 2
UE_K_DEL        = 3

ue_sp:          .word 0                 ; the undo stack
ue_rsp:         .word UE_TOP            ; the redo stack
ue_stk:         .byte 0                 ; which ue_push and ue_pop use: 0 = undo, 1 = redo
ue_tgt:         .byte 0                 ; which changes are logged on
ue_src:         .byte 0                 ; which an undo or redo is taking from
ue_off:         .byte 0                 ; 1 = log nothing until the next event
ue_new:         .byte 0                 ; 1 = the next change starts a group
ue_kind:        .byte 0                 ; the last event's kind
ue_space:       .byte 0                 ; ...and whether it typed a space
ue_tline:       .word 0                 ; where the cursor was left
ue_tcol:        .byte 0
        .section bss
ue_cg:          .fill UE_REC            ; the state at the start of this event: a UE_G
        .send
        .section bss
ue_rec:         .fill UE_REC
        .send
ue_n:           .byte 0
ue_a:           .byte 0
ue_x:           .byte 0
ue_need:        .word 0
ue_at:          .word 0
ue_cnt:         .word 0
ue_i:           .word 0
ue_w:           .word 0
ue_free:        .word 0
ue_gbase:       .word 0                 ; where the group being logged starts: what's below can go
ue_o:           .word 0
ue_e:           .word 0
ue_span:        .word 0                 ; (l_ue_drop's own: it can run in the middle of anything)
ue_di:          .word 0
ue_dcnt:        .word 0

;---------------------------------------------------------------------------------------
; the stacks
;---------------------------------------------------------------------------------------
; A/X = an offset in the block: ue_p points there
l_ue_set_p:
        sta ue_p
        stx ue_p+1
        lda #BUF_T_UNDO
        sta ue_p+2
        lda #8
        sta ue_p+3
        rts

; Y = bytes: ue_rec goes on stack ue_stk
ue_push:
        sty ue_n
        lda ue_stk
        bne l_ue_pu_redo
        lda ue_sp
        ldx ue_sp+1
        jsr l_ue_set_p
        clc
        lda ue_sp
        adc ue_n
        sta ue_sp
        lda ue_sp+1
        adc #0
        sta ue_sp+1
        bra l_ue_pu_copy
l_ue_pu_redo:
        sec
        lda ue_rsp
        sbc ue_n
        sta ue_rsp
        lda ue_rsp+1
        sbc #0
        sta ue_rsp+1
        lda ue_rsp
        ldx ue_rsp+1
        jsr l_ue_set_p
l_ue_pu_copy:
        ldy #0
        ldz #0
-       lda ue_rec,y
        sta [ue_p],z
        inz
        iny
        cpy ue_n
        bne -
        ldz #0
        rts

; Y = bytes: they come off stack ue_stk into ue_rec
ue_pop:
        sty ue_n
        lda ue_stk
        bne l_ue_po_redo
        sec
        lda ue_sp
        sbc ue_n
        sta ue_sp
        lda ue_sp+1
        sbc #0
        sta ue_sp+1
        lda ue_sp
        ldx ue_sp+1
        jsr l_ue_set_p
        bra l_ue_po_copy
l_ue_po_redo:
        lda ue_rsp
        ldx ue_rsp+1
        jsr l_ue_set_p
        clc
        lda ue_rsp
        adc ue_n
        sta ue_rsp
        lda ue_rsp+1
        adc #0
        sta ue_rsp+1
l_ue_po_copy:
        ldy #0
        ldz #0
-       lda [ue_p],z
        sta ue_rec,y
        inz
        iny
        cpy ue_n
        bne -
        ldz #0
        rts

; carry set if stack ue_stk is empty
l_ue_empty:
        lda ue_stk
        bne +
        lda ue_sp
        ora ue_sp+1
        bne l_ue_e_no
        sec
        rts
+       lda ue_rsp+1
        cmp #>UE_TOP
        bne l_ue_e_no
        lda ue_rsp
        cmp #<UE_TOP
        bne l_ue_e_no
        sec
        rts
l_ue_e_no:
        clc
        rts

; A = a stack: empty it, giving back its slots
l_ue_forget:
        sta ue_stk
l_ue_fg:
        jsr l_ue_empty
        bcs l_ue_fg_end
        ldy #UE_REC
        jsr ue_pop
        lda ue_rec
        cmp #UE_W
        bne +
        lda ue_rec+3
        ldx ue_rec+4
        jsr buf_free
        bra l_ue_fg
+       cmp #UE_R
        bne l_ue_fg
        lda ue_rec+3
        sta ue_cnt
        lda ue_rec+4
        sta ue_cnt+1
l_ue_fg_word:
        lda ue_cnt
        ora ue_cnt+1
        bne +
        ldy #UE_REC                     ; (the R's other copy)
        jsr ue_pop
        bra l_ue_fg
+        ldy #2
        jsr ue_pop
        lda ue_rec
        ldx ue_rec+1
        jsr buf_free
        lda ue_cnt
        bne +
        dec ue_cnt+1
+       dec ue_cnt
        bra l_ue_fg_word
l_ue_fg_end:
        rts

; a new document, and no history. Nothing's logged until the next event: it's being loaded.
ue_reset:
        lda #0
        jsr l_ue_forget
        lda #1
        jsr l_ue_forget
        lda #0
        sta ue_gbase
        sta ue_gbase+1
l_ue_stop:
        lda #1
        sta ue_off
        lda #0
        sta ue_kind
        rts

; Slots are needed: give up some history. Carry clear if there was any to give up. Redo first,
; then the oldest undo group; the group being logged only if it's all there is.
ue_reclaim:
        lda #1
        sta ue_stk
        jsr l_ue_empty
        bcs +
        lda #1
        jsr l_ue_forget
        clc
        rts
+       jsr l_ue_drop
        bcc l_ue_rc_end
        lda #0
        sta ue_stk
        jsr l_ue_empty
        bcs l_ue_rc_end
        jsr ue_reset
        clc
l_ue_rc_end:
        rts

; A/X = an offset in the block: its record -> ue_rec
l_ue_read_at:
        jsr l_ue_set_p
        ldy #0
        ldz #0
-       lda [ue_p],z
        sta ue_rec,y
        inz
        iny
        cpy #UE_REC
        bne -
        ldz #0
        rts

; ue_o = a record: ue_o = the one after it. ue_rec = this one.
l_ue_next:
        lda ue_o
        ldx ue_o+1
        jsr l_ue_read_at
        lda ue_rec
        cmp #UE_R
        bne l_ue_nx_one
        ; an R: the record twice, and a word a line
        lda ue_rec+3
        asl
        sta ue_span
        lda ue_rec+4
        rol
        sta ue_span+1
        clc
        lda ue_o
        adc ue_span
        sta ue_o
        lda ue_o+1
        adc ue_span+1
        sta ue_o+1
        clc
        lda ue_o
        adc #UE_REC
        sta ue_o
        bcc l_ue_nx_one
        inc ue_o+1
l_ue_nx_one:
        clc
        lda ue_o
        adc #UE_REC
        sta ue_o
        bcc +
        inc ue_o+1
+       rts

; Give up the oldest undo group, unless it's the group being logged. Carry clear if it went.
l_ue_drop:
        lda ue_sp
        ora ue_sp+1
        beq l_ue_dr_no
        ; where does it end? At the next UE_G, or the top.
        lda #UE_REC                     ; (past its own UE_G)
        sta ue_o
        lda #0
        sta ue_o+1
l_ue_dr_find:
        #CMP16 ue_o, ue_sp
        bcs l_ue_dr_end
        lda ue_o
        ldx ue_o+1
        jsr l_ue_read_at
        lda ue_rec
        cmp #UE_G
        beq l_ue_dr_end
        jsr l_ue_next
        bra l_ue_dr_find
l_ue_dr_end:
        lda ue_o
        sta ue_e
        lda ue_o+1
        sta ue_e+1
        #CMP16 ue_gbase, ue_e
        bcs l_ue_dr_free
l_ue_dr_no:
        sec
        rts
l_ue_dr_free:
        ; its slots go back
        lda #UE_REC
        sta ue_o
        lda #0
        sta ue_o+1
l_ue_dr_rec:
        #CMP16 ue_o, ue_e
        bcs l_ue_dr_move
        lda ue_o
        sta ue_di
        lda ue_o+1
        sta ue_di+1
        jsr l_ue_next
        lda ue_rec
        cmp #UE_W
        bne +
        lda ue_rec+3
        ldx ue_rec+4
        jsr buf_free
        bra l_ue_dr_rec
+       cmp #UE_R
        bne l_ue_dr_rec
        lda ue_rec+3
        sta ue_dcnt
        lda ue_rec+4
        sta ue_dcnt+1
l_ue_dr_word:
        lda ue_dcnt
        ora ue_dcnt+1
        beq l_ue_dr_rec
        clc
        lda ue_di
        adc #UE_REC
        sta ue_di
        bcc +
        inc ue_di+1
+       lda ue_di
        ldx ue_di+1
        jsr l_ue_set_p
        ldz #1
        lda [ue_p],z
        tax
        dez
        lda [ue_p],z
        jsr buf_free
        lda ue_di                        ; (the words follow on: one record's width back for the next)
        sec
        sbc #UE_REC - 2
        sta ue_di
        bcs +
        dec ue_di+1
+       lda ue_dcnt
        bne +
        dec ue_dcnt+1
+       dec ue_dcnt
        bra l_ue_dr_word
l_ue_dr_move:
        ; the rest moves down. (The DMAgic copies upwards, so that doesn't overlap badly.)
        sec
        lda ue_sp
        sbc ue_e
        sta tmp5
        lda ue_sp+1
        sbc ue_e+1
        sta tmp5+1
        ora tmp5
        beq l_ue_dr_done
        lda ue_e
        sta ptr1
        lda ue_e+1
        sta ptr1+1
        lda #BUF_T_UNDO
        sta ptr1+2
        sta ptr2+2
        lda #8
        sta ptr1+3
        sta ptr2+3
        lda #0
        sta ptr2
        sta ptr2+1
        jsr dma_copy_far
l_ue_dr_done:
        sec
        lda ue_sp
        sbc ue_e
        sta ue_sp
        lda ue_sp+1
        sbc ue_e+1
        sta ue_sp+1
        sec
        lda ue_gbase
        sbc ue_e
        sta ue_gbase
        lda ue_gbase+1
        sbc ue_e+1
        sta ue_gbase+1
        clc
        rts

; the target stack has no room for what's next: forget it, and log no more of this command
l_ue_full:
        lda ue_tgt
        jsr l_ue_forget
        jsr l_ue_stop
        sec
        rts

; ue_need bytes on the target stack, or carry set if logging's over for this command
l_ue_room:
        lda ue_tgt
        sta ue_stk
        sec
        lda ue_rsp
        sbc ue_sp
        sta ue_free
        lda ue_rsp+1
        sbc ue_sp+1
        sta ue_free+1
        cmp ue_need+1
        bne +
        lda ue_free
        cmp ue_need
+       bcs l_ue_ro_ok
        ; logging undo, the oldest of it can make room
        lda ue_tgt
        bne l_ue_full
        jsr l_ue_drop
        bcc l_ue_room
        jmp l_ue_full
l_ue_ro_ok:
        clc
        rts

l_ue_room_rec:
        lda #UE_REC
        sta ue_need
        lda #0
        sta ue_need+1
        jmp l_ue_room

;---------------------------------------------------------------------------------------
; logging: edit_buf.asm calls these
;---------------------------------------------------------------------------------------
; Carry set if nothing's to be logged. If this is the command's first change, starts its group.
l_ue_ready:
        lda ue_off
        bne l_ue_rd_no
        lda ue_new
        beq l_ue_rd_yes
        lda #0
        sta ue_new
        ; a new edit: what could have been redone is gone
        lda #1
        jsr l_ue_forget
        jsr l_ue_room_rec
        bcs l_ue_rd_no
        lda ue_sp
        sta ue_gbase
        lda ue_sp+1
        sta ue_gbase+1
        ldx #UE_REC - 1
-       lda ue_cg,x
        sta ue_rec,x
        dex
        bpl -
        ldy #UE_REC
        jsr ue_push
l_ue_rd_yes:
        clc
        rts
l_ue_rd_no:
        sec
        rts

; a change with no text in it, like the document's format: a group of its own, for its UE_G
ue_mark:
        jmp l_ue_ready

; A/X = a line that's about to be written. Keeps A and X.
ue_log_write:
        sta ue_a
        stx ue_x
        jsr l_ue_ready
        bcs l_ue_lw_end
        ; already logged by this group, as the last thing it did?
        lda ue_tgt
        sta ue_stk
        jsr l_ue_empty
        bcs l_ue_lw_new
        ldy #UE_REC
        jsr ue_pop
        ldy #UE_REC
        jsr ue_push
        lda ue_rec
        cmp #UE_W
        bne l_ue_lw_new
        lda ue_rec+1
        cmp ue_a
        bne l_ue_lw_new
        lda ue_rec+2
        cmp ue_x
        beq l_ue_lw_end
l_ue_lw_new:
        jsr l_ue_room_rec
        bcs l_ue_lw_end
l_ue_lw_alloc:
        jsr l_buf_alloc_raw
        bcc +
        jsr ue_reclaim
        bcs l_ue_lw_end                 ; (no history left: the edit uses the line's own slot)
        lda ue_off
        bne l_ue_lw_end
        bra l_ue_lw_alloc
+       sta l_buf_w
        stx l_buf_w+1
        ; the line gets the fresh slot, the history its old one
        lda ue_a
        ldx ue_x
        jsr buf_slot
        sta ue_rec+3
        stx ue_rec+4
        lda ue_a
        sta ue_rec+1
        ldx ue_x
        stx ue_rec+2
        ldy #BUF_T_LINES
        jsr buf_put
        lda #UE_W
        sta ue_rec
        ldy #UE_REC
        jsr ue_push
l_ue_lw_end:
        lda ue_a
        ldx ue_x
        rts

; A/X = where l_buf_n lines are about to be inserted. Keeps A and X.
ue_log_gap:
        sta ue_a
        stx ue_x
        jsr l_ue_ready
        bcs l_ue_lw_end
        jsr l_ue_room_rec
        bcs l_ue_lw_end
        lda #UE_I
        sta ue_rec
        lda ue_a
        sta ue_rec+1
        lda ue_x
        sta ue_rec+2
        lda l_buf_n
        sta ue_rec+3
        lda l_buf_n+1
        sta ue_rec+4
        ldy #UE_REC
        jsr ue_push
        bra l_ue_lw_end

; A/X = where l_buf_n lines are about to be removed. Carry clear if the history's taken their
; slots; carry set, A and X kept, if the caller should free them. Keeps l_buf_n.
ue_log_lines:
        sta ue_a
        stx ue_x
        jsr l_ue_ready
        bcs l_ue_ll_no
        ; room for a word each and the record
        lda l_buf_n
        asl
        sta ue_need
        lda l_buf_n+1
        rol
        sta ue_need+1
        bcs l_ue_ll_full
        clc
        lda ue_need
        adc #UE_REC * 2
        sta ue_need
        bcc +
        inc ue_need+1
+       jsr l_ue_room
        bcc l_ue_ll_go
        bra l_ue_ll_no
l_ue_ll_full:
        jsr l_ue_full
l_ue_ll_no:
        lda ue_a
        ldx ue_x
        sec
        rts
l_ue_ll_go:
        jsr l_ue_ll_head
        ldy #UE_REC
        jsr ue_push
        lda ue_a
        sta ue_i
        lda ue_x
        sta ue_i+1
        lda l_buf_n
        sta ue_cnt
        lda l_buf_n+1
        sta ue_cnt+1
l_ue_ll_word:
        lda ue_cnt
        ora ue_cnt+1
        beq l_ue_ll_rec
        lda ue_i
        ldx ue_i+1
        jsr buf_slot
        sta ue_rec
        stx ue_rec+1
        ldy #2
        jsr ue_push
        inc ue_i
        bne +
        inc ue_i+1
+       lda ue_cnt
        bne +
        dec ue_cnt+1
+       dec ue_cnt
        bra l_ue_ll_word
l_ue_ll_rec:
        jsr l_ue_ll_head
        ldy #UE_REC
        jsr ue_push
        clc
        rts
l_ue_ll_head:
        lda #UE_R
        sta ue_rec
        lda ue_a
        sta ue_rec+1
        lda ue_x
        sta ue_rec+2
        lda l_buf_n
        sta ue_rec+3
        lda l_buf_n+1
        sta ue_rec+4
        rts

;---------------------------------------------------------------------------------------
; events: ed_loop calls these
;---------------------------------------------------------------------------------------
; the state as it is now -> ue_cg
l_ue_capture:
        lda #UE_G
        sta ue_cg
        lda doc_eol
        asl
        ora doc_pet
        ldx tui_pet_set
        beq +
        ora #UE_F_SET
+       ldx hx_on
        beq l_ue_cp_text
        ora #UE_F_HEX
        sta ue_cg+8
        lda hx_off
        sta ue_cg+1
        lda hx_off+1
        sta ue_cg+2
        lda hx_off+2
        sta ue_cg+3
        lda #0
        sta ue_cg+4
        rts
l_ue_cp_text:
        sta ue_cg+8
        lda ed_line
        sta ue_cg+1
        lda ed_line+1
        sta ue_cg+2
        lda ed_col
        sta ue_cg+3
        lda ed_sel
        sta ue_cg+4
        lda ed_al
        sta ue_cg+5
        lda ed_al+1
        sta ue_cg+6
        lda ed_ac
        sta ue_cg+7
        rts

; A = an event, which is kept: it's about to be acted on
ue_event:
        sta ue_a
        lda #0
        sta ue_off
        ; what kind of event?
        ldx #0
        lda ue_a
        cmp #EV_KEY
        bne l_ue_ev_kind
        lda tui_ev_mods
        and #KM_CTRL | KM_MEGA
        bne l_ue_ev_kind
        lda l_u_prefix
        bne l_ue_ev_kind
        lda hx_on
        beq l_ue_ev_text
        ; the second digit of a byte goes with the first
        lda hx_nib
        beq l_ue_ev_kind
        lda tui_ev_key
        cmp #32
        bcc l_ue_ev_kind
        lda #0
        sta ue_kind
        lda ue_a
        rts
l_ue_ev_text:
        lda ed_sel
        bne l_ue_ev_kind
        lda tui_ev_key
        cmp #32
        bcc +
        ldx #UE_K_TYPE
        bra l_ue_ev_kind
+       cmp #TK_BKSP
        bne +
        ldx #UE_K_BKSP
        bra l_ue_ev_kind
+       cmp #TK_DEL
        bne l_ue_ev_kind
        ldx #UE_K_DEL
l_ue_ev_kind:
        ; does it go on from the last one, from where that left the cursor?
        cpx #0
        beq l_ue_ev_group
        cpx ue_kind
        bne l_ue_ev_group
        lda ed_col
        cmp ue_tcol
        bne l_ue_ev_group
        #CMP16 ed_line, ue_tline
        bne l_ue_ev_group
        ; typing: a new word starts a group, so undo goes back a word at a time
        cpx #UE_K_TYPE
        bne l_ue_ev_more
        lda ue_space
        beq l_ue_ev_more
        lda tui_ev_key
        cmp #32
        bne l_ue_ev_group
l_ue_ev_more:
        bra l_ue_ev_end
l_ue_ev_group:
        lda #1
        sta ue_new
        lda ue_sp
        sta ue_gbase
        lda ue_sp+1
        sta ue_gbase+1
        phx
        jsr l_ue_capture
        plx
l_ue_ev_end:
        stx ue_kind
        lda #0
        sta ue_space
        lda ue_a
        cmp #EV_KEY
        bne +
        lda tui_ev_key
        cmp #32
        bne +
        sta ue_space
+       lda ue_a
        rts

; an event's been acted on. The current line goes to attic, so that its change is logged with
; this event and not whatever comes next.
ue_after:
        jsr ed_flush
        lda ed_line
        sta ue_tline
        lda ed_line+1
        sta ue_tline+1
        lda ed_col
        sta ue_tcol
        rts

;---------------------------------------------------------------------------------------
; undo and redo
;---------------------------------------------------------------------------------------
ed_undo:
        lda #0
        sta ue_stk
        jsr l_ue_empty
        bcs l_ue_un_end
        lda #0
        sta ue_src
        lda #1
        sta ue_tgt
        jmp l_ue_run
l_ue_un_end:
        rts

ed_redo:
        lda #1
        sta ue_stk
        jsr l_ue_empty
        bcs l_ue_un_end
        lda #1
        sta ue_src
        lda #0
        sta ue_tgt

; a group comes off ue_src, and what would reverse that goes on ue_tgt
l_ue_run:
        jsr ed_flush
        jsr tui_cursor_off
        lda #0
        sta ue_off
        sta ue_new
        jsr l_ue_capture
        lda ue_sp
        sta ue_gbase
        lda ue_sp+1
        sta ue_gbase+1
        jsr l_ue_room_rec
        bcs l_ue_ru_next
        ldx #UE_REC - 1
-       lda ue_cg,x
        sta ue_rec,x
        dex
        bpl -
        ldy #UE_REC
        jsr ue_push
l_ue_ru_next:
        lda ue_src
        sta ue_stk
        ldy #UE_REC
        jsr ue_pop
        lda ue_rec+1
        sta ue_at
        lda ue_rec+2
        sta ue_at+1
        lda ue_rec+3
        sta ue_cnt
        lda ue_rec+4
        sta ue_cnt+1
        lda ue_rec
        cmp #UE_G
        bne +
        jmp l_ue_ru_group
+       cmp #UE_W
        beq l_ue_ru_w
        cmp #UE_I
        beq l_ue_ru_i

        ; lines were removed: put them back. (buf_open_gap logs that they were inserted.)
        lda ue_cnt
        sta l_buf_n
        lda ue_cnt+1
        sta l_buf_n+1
        lda ue_at
        ldx ue_at+1
        jsr buf_open_gap
        ; the last line's word is on top
        clc
        lda ue_at
        adc ue_cnt
        sta ue_i
        lda ue_at+1
        adc ue_cnt+1
        sta ue_i+1
l_ue_ru_r:
        lda ue_cnt
        ora ue_cnt+1
        bne +
        lda ue_src                      ; (the R's other copy)
        sta ue_stk
        ldy #UE_REC
        jsr ue_pop
        jmp l_ue_ru_next
+        lda ue_i
        bne +
        dec ue_i+1
+       dec ue_i
        lda ue_src
        sta ue_stk
        ldy #2
        jsr ue_pop
        lda ue_rec
        sta l_buf_w
        lda ue_rec+1
        sta l_buf_w+1
        lda ue_i
        ldx ue_i+1
        ldy #BUF_T_LINES
        jsr buf_put
        lda ue_cnt
        bne +
        dec ue_cnt+1
+       dec ue_cnt
        bra l_ue_ru_r

        ; lines were inserted: take them out. (buf_free_lines logs that, and keeps their slots.)
l_ue_ru_i:
        lda ue_cnt
        sta l_buf_n
        lda ue_cnt+1
        sta l_buf_n+1
        lda ue_at
        ldx ue_at+1
        jsr buf_free_lines
        lda ue_at
        ldx ue_at+1
        jsr buf_remove
        jmp l_ue_ru_next

        ; a line was rewritten: swap the slots
l_ue_ru_w:
        lda ue_at
        ldx ue_at+1
        jsr buf_slot
        sta ue_w
        stx ue_w+1
        lda ue_cnt
        sta l_buf_w
        lda ue_cnt+1
        sta l_buf_w+1
        lda ue_at
        ldx ue_at+1
        ldy #BUF_T_LINES
        jsr buf_put
        lda ue_off
        bne l_ue_ru_w_free
        jsr l_ue_room_rec
        bcs l_ue_ru_w_free
        lda #UE_W
        sta ue_rec
        lda ue_at
        sta ue_rec+1
        lda ue_at+1
        sta ue_rec+2
        lda ue_w
        sta ue_rec+3
        lda ue_w+1
        sta ue_rec+4
        ldy #UE_REC
        jsr ue_push
        jmp l_ue_ru_next
l_ue_ru_w_free:
        lda ue_w
        ldx ue_w+1
        jsr buf_free
        jmp l_ue_ru_next

        ; that's the group: back to how things were
l_ue_ru_group:
        lda ue_rec+8
        and #UE_F_PET
        sta doc_pet
        lda ue_rec+8
        lsr
        and #3
        sta doc_eol
        ldx #0
        lda ue_rec+8
        and #UE_F_SET
        beq +
        inx
+       stx tui_pet_set
        lda ue_rec+8
        and #UE_F_HEX
        beq l_ue_rg_text
        lda hx_on
        beq l_ue_rg_clear               ; (left the hex editor since: the text cursor stays)
        lda ue_rec+1
        sta hx_off
        lda ue_rec+2
        sta hx_off+1
        lda ue_rec+3
        sta hx_off+2
        bra l_ue_rg_clear
l_ue_rg_text:
        lda hx_on
        bne l_ue_rg_clear               ; (the same, the other way round)
        lda ue_rec+1
        sta ed_line
        lda ue_rec+2
        sta ed_line+1
        lda ue_rec+3
        sta ed_col
        lda ue_rec+4
        sta ed_sel
        lda ue_rec+5
        sta ed_al
        lda ue_rec+6
        sta ed_al+1
        lda ue_rec+7
        sta ed_ac
        bra l_ue_rg_done
l_ue_rg_clear:
        lda #0
        sta ed_sel
l_ue_rg_done:
        ; the line may have gone, if the cursor wasn't put back
        #CMP16 ed_line, buf_lines
        bcc l_ue_rg_read
        sec
        lda buf_lines
        sbc #1
        sta ed_line
        lda buf_lines+1
        sbc #0
        sta ed_line+1
l_ue_rg_read:
        lda ed_line
        ldx ed_line+1
        jsr buf_read
        lda ue_sp
        sta ue_gbase
        lda ue_sp+1
        sta ue_gbase+1
        lda #0
        sta ed_dirty
        sta ue_tgt
        sta ue_kind
        sta ue_new
        sta hx_nib
        lda #1
        sta ed_modified                 ; (it may no longer match the file, whatever it was)
        lda #RF_TEXT
        tsb ed_rf
        lda hx_on
        beq +
        jmp hx_resync
+       rts
