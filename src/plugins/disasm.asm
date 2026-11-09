;=======================================================================================
; plugins/disasm.asm - a disassembler for the 45GS02.
;
;   Disassemble Program   a PRG -> a new document of 64tass source, which assembles back
;                         (with ASM.MSP or 64tass) to the same bytes
;
; A BASIC line at $0801 or $2001 (the SYS line) comes out as .byte lines. Then the program
; is read through from there: each instruction a line, anything that isn't one a .byte.
; Addresses that are jumped or branched to, or read and written, get labels (Lxxxx) where a
; line starts there. For the same bytes again: an absolute operand under $100 gets @w, and a
; long branch that a short one would reach is left as .byte, as the assembler would pick
; the other.
;
; The instruction table is the assembler's (plugins/asm_ops.inc). Memory: the program at its
; addresses in PLUGIN_ATTIC, then two bitmaps: where lines can start, and what's a target.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/zp.asm"

ap      = ptr0                          ; 32-bit: the program, a bitmap
wp      = tmp4
wq      = tmp6

IMG_HI  = (PLUGIN_ATTIC >> 16) & $FF    ; $78: the program at PLUGIN_ATTIC + its address
BM_LINE = $00                           ; bitmaps at PLUGIN_ATTIC + $10000 + this * 256:
BM_TGT  = $20                           ;   a line can start here; it's a target
NONE    = $FF

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 1
        #PLUGIN_COMMAND disasm
        #PLUGIN_TEXT "D&isassemble Program...", "Lists a program (a PRG) as 45GS02 source"

msg_discard:    .null "Discard the unsaved changes to this document?"
msg_notprg:     .null "That file couldn't be read"
msg_empty:      .null "That file has no program in it"
msg_big:        .null "The program goes past $FFFF: the rest isn't listed"
msg_mem:        .null "Out of memory: the listing stops there"
msg_working:    .null " Disassembling..."
s_pr:           .null ",P,R"

disasm:
        ldy #PV_MODIFIED - API_VARS
        jsr getpv
        beq +
        lda #<msg_discard
        ldx #>msg_discard
        ldy #2
        jsr API_MSGBOX
        cmp #1
        beq +
        rts
+       lda #0
        jsr API_FILE_DIALOG
        cmp #1
        beq +
        rts
+       lda #<msg_working
        ldx #>msg_working
        jsr API_STATUS
        jsr build_tables
        jsr load
        bcc +
        rts
+       jsr API_NEW_DOC
        lda #0
        sta nlines
        sta nlines+1
        sta full
        jsr find_basic
        ; pass 1: where lines start, and the targets
        lda #0
        sta pass
        jsr clear_maps
        jsr sweep
        ; pass 2: the listing
        inc pass
        jsr header
        jsr sweep
        lda big
        beq +
        lda #<msg_big
        ldx #>msg_big
        ldy #0
        jsr API_MSGBOX
+       lda #0
        tax
        tay
        jmp API_GOTO

;---------------------------------------------------------------------------------------
; the instruction tables, from asm_ops.inc: for each opcode, which mnemonic and mode
;---------------------------------------------------------------------------------------
        .include "plugins/asm_ops.inc"

; four tables of 256: none, $EA (flat), $42 $42 (Q), $42 $42 $EA (flat Q)
build_tables:
        ldx #0
        lda #NONE
-       sta t_mi,x
        sta t_mi+256,x
        sta t_mi+512,x
        sta t_mi+768,x
        inx
        bne -
        lda #0
        sta bt_mi
bt_mnem:
        ; a bit instruction? (rmb smb bbr bbs: 8 opcodes, one for each bit)
        jsr name_ptr
        ldy #1
        lda (wp),y
        sta bt_c1
        iny
        lda (wp),y
        sta bt_c2
        lda #0
        sta bt_bits
        lda bt_c1
        cmp #'m'
        bne +
        lda bt_c2
        cmp #'b'
        bne ++
        inc bt_bits                     ; rmb, smb
        bra ++
+       cmp #'b'
        bne +
        ldy #0
        lda (wp),y
        cmp #'b'
        bne +
        inc bt_bits                     ; bbr, bbs
+       ; its forms
        ldx bt_mi
        lda op_nforms,x
        sta bt_n
        txa
        asl
        tax
        lda op_start,x
        sta wq
        lda op_start+1,x
        sta wq+1
bt_form:
        lda bt_n
        beq bt_next
        ldy #0
        lda (wq),y
        sta bt_mode
        iny
        lda (wq),y
        sta bt_op
        lda bt_bits
        beq bt_one
        ; 8 of them, bit n at opcode + n * 16: mode 21 (zp) or 22 (zp, target), + n * 32
        lda bt_mode
        cmp #18
        lda #21
        bcc +
        lda #22
+       sta bt_mode
        ldy #0
-       lda bt_op
        tax
        lda bt_mi
        sta t_mi,x
        lda bt_mode
        sta t_mode,x
        clc
        lda bt_op
        adc #16
        sta bt_op
        clc
        lda bt_mode
        adc #32
        sta bt_mode
        iny
        cpy #8
        bne -
        bra bt_after
bt_one:
        ; table = the prefix: t_mi + prefix * 256
        lda bt_mode
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc #>t_mi
        sta wp+1
        lda #<t_mi
        sta wp
        lda bt_mode
        and #31
        sta bt_m
        ldy bt_op
        ; "inc a" and "asl q" don't replace "inc"-less or Q forms that are already there
        lda bt_m
        cmp #19
        bcc +
        lda (wp),y
        cmp #NONE
        bne bt_after
+       lda bt_mi
        sta (wp),y
        inc wp+1
        inc wp+1
        inc wp+1
        inc wp+1                        ; (t_mode = t_mi + 1024)
        lda bt_m
        sta (wp),y
bt_after:
        clc
        lda wq
        adc #2
        sta wq
        bcc +
        inc wq+1
+       dec bt_n
        bra bt_form
bt_next:
        inc bt_mi
        lda bt_mi
        cmp #OP_COUNT
        beq +
        jmp bt_mnem
+       rts

; wp = mnemonic bt_mi's name
name_ptr:
        lda bt_mi
; A = a mnemonic: wp = its name
name_of:
        sta wp
        lda #0
        sta wp+1
        asl wp
        rol wp+1
        asl wp
        rol wp+1
        clc
        lda wp
        adc #<op_names
        sta wp
        lda wp+1
        adc #>op_names
        sta wp+1
        rts

; carry clear if mnemonic d_mi has mode A
has_mode:
        sta hm_m
        ldx d_mi
        lda op_nforms,x
        sta hm_n
        txa
        asl
        tax
        lda op_start,x
        sta wq
        lda op_start+1,x
        sta wq+1
        ldy #0
-       lda hm_n
        beq +
        lda (wq),y
        and #31
        cmp hm_m
        beq ++
        iny
        iny
        dec hm_n
        bra -
+       sec
        rts
+       clc
        rts

;---------------------------------------------------------------------------------------
; the program
;---------------------------------------------------------------------------------------
; the file in PV_FILE_NAME -> PLUGIN_ATTIC at its address: load, pend (the end, 17 bits).
; Carry set (said) if it can't be.
load:
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        lda wq
        ldx wq+1
        ldy #0
        jsr API_NAME
        lda #<s_pr
        ldx #>s_pr
        jsr API_NAME_RAW
        tya
        pha
        lda #2
        ldy #PV_KST_SA - API_VARS
        jsr setpv
        pla
        jsr API_OPEN
        bcs ld_bad
        jsr API_REWIND
        jsr API_GETC
        bcs ld_bad
        sta load_a
        jsr API_GETC
        bcs ld_bad
        sta load_a+1
        lda load_a
        sta pend
        lda load_a+1
        sta pend+1
        lda #0
        sta pend+2
        sta big
ld_loop:
        jsr API_GETC
        bcs ld_end
        ldx pend+2
        beq +
        lda #1                          ; (past $FFFF)
        sta big
        bra ld_end
+       pha
        lda pend
        sta ap
        lda pend+1
        sta ap+1
        jsr ap_img
        pla
        ldz #0
        sta [ap],z
        inc pend
        bne ld_loop
        inc pend+1
        bne ld_loop
        inc pend+2
        bra ld_loop
ld_end:
        jsr API_CLOSE
        lda pend
        cmp load_a
        bne +
        lda pend+1
        cmp load_a+1
        bne +
        lda pend+2
        bne +
        lda #<msg_empty
        ldx #>msg_empty
        jmp ld_say
+       clc
        rts
ld_bad:
        jsr API_CLOSE
        lda #<msg_notprg
        ldx #>msg_notprg
ld_say:
        ldy #0
        jsr API_MSGBOX
        sec
        rts

; ap (its low 16 bits set) -> the program's byte there
ap_img:
        lda #IMG_HI
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        rts

; the byte at address A/X -> A. Carry set if it's past the end.
byte_at:
        sta ap
        stx ap+1
        cpx pend+1
        bne +
        cmp pend
+       lda pend+2
        bne ++                          ; (the end is $10000: everything's in)
        bcc ++
        rts
+       clc
+       jsr ap_img
        ldz #0
        lda [ap],z
        clc
        rts

; a BASIC line at the start (at $0801 or $2001)? code = the first address after it
find_basic:
        lda load_a
        sta code
        sta fb_p
        lda load_a+1
        sta code+1
        sta fb_p+1
        lda load_a
        cmp #$01
        bne fb_r
        lda load_a+1
        cmp #$08
        beq +
        cmp #$20
        bne fb_r
+       lda #0
        sta fb_n
fb_line:
        ; the link: 0 is the end
        lda fb_p
        ldx fb_p+1
        jsr byte_at
        bcs fb_r
        sta fb_l
        clc
        lda fb_p
        adc #1
        ldx fb_p+1
        bcc +
        inx
+       jsr byte_at
        bcs fb_r
        sta fb_l+1
        ora fb_l
        beq fb_end
        ; it must go on, by 5 or more
        sec
        lda fb_l
        sbc fb_p
        tax
        lda fb_l+1
        sbc fb_p+1
        bcc fb_r
        bne +
        cpx #5
        bcc fb_r
+       lda fb_l
        sta fb_p
        lda fb_l+1
        sta fb_p+1
        inc fb_n
        lda fb_n
        cmp #64
        bcc fb_line
fb_r:   rts
fb_end:
        clc
        lda fb_p
        adc #2
        sta code
        lda fb_p+1
        adc #0
        sta code+1
        rts

; both bitmaps to 0
clear_maps:
        lda #0
        sta ap
        sta ap+1
        lda #IMG_HI + 1
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        ldz #0
        lda #0
-       sta [ap],z
        inc ap
        bne -
        inc ap+1
        ldx ap+1
        cpx #$40
        bne -
        rts

; A = BM_LINE or BM_TGT, the address in A/X... no: in bm_a: ap = its byte, bm_bit = its bit
bm_at:
        sta bm_base
        lda bm_a+1
        sta ap+1
        lda bm_a
        sta ap
        ; byte = address / 8
        lsr ap+1
        ror ap
        lsr ap+1
        ror ap
        lsr ap+1
        ror ap
        clc
        lda ap+1
        adc bm_base
        sta ap+1
        lda #IMG_HI + 1
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        lda bm_a
        and #7
        tax
        lda bits,x
        sta bm_bit
        ldz #0
        rts
bits:   .byte 1, 2, 4, 8, 16, 32, 64, 128

; mark bm_a in bitmap A
bm_set:
        jsr bm_at
        lda [ap],z
        ora bm_bit
        sta [ap],z
        rts
; Z clear if bm_a is marked in bitmap A
bm_test:
        jsr bm_at
        lda [ap],z
        and bm_bit
        rts

;---------------------------------------------------------------------------------------
; going through it
;---------------------------------------------------------------------------------------
sweep:
        lda load_a
        sta addr
        lda load_a+1
        sta addr+1
        lda #0
        sta addr+2
        sta drun
sw_loop:
        lda full
        bne sw_end
        ; at the end?
        lda addr+2
        cmp pend+2
        bne +
        lda addr+1
        cmp pend+1
        bne +
        lda addr
        cmp pend
+       bcs sw_end
        ; in the BASIC line: data
        lda addr+1
        cmp code+1
        bne +
        lda addr
        cmp code
+       bcc sw_data
        jsr decode
        lda d_len
        beq sw_data
        jsr instruction
        bra sw_next
sw_data:
        lda #1
        sta d_len
        lda addr
        ldx addr+1
        jsr byte_at
        jsr data_byte
sw_next:
        clc
        lda addr
        adc d_len
        sta addr
        bcc sw_loop
        inc addr+1
        bne sw_loop
        inc addr+2
        bra sw_loop
sw_end:
        lda pass
        beq +
        jsr data_flush
+       rts

; the instruction at addr -> d_len (0 = there isn't one), d_mi, d_mode, d_pre, d_lo, d_hi
decode:
        ; up to 6 bytes
        ldx #0
-       stx dx
        clc
        txa
        adc addr
        pha
        lda addr+1
        adc #0
        tax
        pla
        jsr byte_at
        bcs +
        ldx dx
        sta db,x
        inx
        cpx #6
        bne -
        stx dx
+       lda dx
        sta avail
        lda #0
        sta d_len
        ; $42 $42 (Q), then maybe $EA (flat)
        lda db
        cmp #$42
        bne dc_flat
        lda avail
        cmp #3
        bcc dc_base
        lda db+1
        cmp #$42
        bne dc_base
        lda db+2
        cmp #$EA
        bne dc_quad
        lda avail
        cmp #4
        bcc dc_quad
        ldx db+3
        lda t_mi+768,x
        cmp #NONE
        beq dc_quad
        ldy #3
        bra dc_found
dc_quad:
        ldx db+2
        lda t_mi+512,x
        cmp #NONE
        beq dc_base
        ldy #2
        bra dc_found
dc_flat:
        cmp #$EA
        bne dc_base
        lda avail
        cmp #2
        bcc dc_base
        ldx db+1
        lda t_mi+256,x
        cmp #NONE
        beq dc_base
        ldy #1
        bra dc_found
dc_base:
        ldx db
        lda t_mi,x
        cmp #NONE
        bne +
        rts
+       ldy #0
dc_found:
        ; Y = the prefix (also where the opcode is), X = the opcode
        sty d_pre
        sta d_mi
        tya
        clc
        adc #>t_mode
        sta wp+1
        lda #<t_mode
        sta wp
        txa
        tay
        lda (wp),y
        sta d_mode
        and #31
        sta d_m
        tax
        lda d_pre
        clc
        adc #1
        adc op_size,x
        cmp avail
        beq +
        bcs dc_none                     ; (it runs past the end)
+       sta d_len
        ldx d_pre
        lda db+1,x
        sta d_lo
        lda db+2,x
        sta d_hi
        rts
dc_none:
        lda #0
        sta d_len
        rts
; the operand's bytes in each mode
op_size:        .byte 0, 1, 2, 1, 1, 1, 2, 2, 2, 2, 1, 1, 1, 1, 2, 1, 1, 2, 2, 0, 0, 1, 2

; the instruction just decoded: pass 0 marks it, pass 1 writes it
instruction:
        jsr target                      ; -> tgt, has_tgt
        lda pass
        bne in_write
        ; a line starts here, and the target is one
        lda addr
        sta bm_a
        lda addr+1
        sta bm_a+1
        lda #BM_LINE
        jsr bm_set
        lda has_tgt
        beq +
        lda tgt
        sta bm_a
        lda tgt+1
        sta bm_a+1
        lda #BM_TGT
        jsr bm_set
+       rts
in_write:
        ; a long branch a short one reaches: as .byte (the assembler would make it short)
        lda d_m
        cmp #17
        bne in_ok
        lda #16
        jsr has_mode
        bcs in_ok
        lda d_hi
        beq +
        cmp #$FF
        bne in_ok
        lda d_lo
        bmi in_bytes
        bra in_ok
+       lda d_lo
        bmi in_ok
in_bytes:
        jsr data_flush                  ; (its own line, for a label)
        ldx #0
-       stx ib_i
        lda db,x
        jsr data_byte
        ldx ib_i
        inx
        cpx d_len
        bne -
        rts
in_ok:
        jsr data_flush
        jsr line_start
        ; the mnemonic
        lda d_mi
        jsr name_of
        ldy #0
-       lda (wp),y
        beq +
        jsr put
        iny
        cpy #4
        bne -
+       jsr operand
        jmp line_end

; the target of the instruction just decoded, if it has one: tgt, has_tgt
target:
        lda #0
        sta has_tgt
        lda d_m
        cmp #6
        bcc tg_r
        cmp #10
        bcc tg_abs                      ; 6-9
        cmp #14
        beq tg_abs
        cmp #16
        beq tg_rel
        cmp #17
        beq tg_relw
        cmp #22
        beq tg_bbr
tg_r:   rts
tg_abs:
        lda d_lo
        sta tgt
        lda d_hi
        sta tgt+1
        ; (under $100 it's written as a number: see operand)
        beq tg_r
        bra tg_in
tg_rel:
        lda d_lo
        ldx #2
        bra tg_short
tg_bbr:
        lda d_hi
        ldx #3
tg_short:
        ; tgt = addr + X + the signed byte A
        sta tg_b
        stx tg_x
        clc
        lda addr
        adc tg_x
        sta tgt
        lda addr+1
        adc #0
        sta tgt+1
        clc
        lda tgt
        adc tg_b
        sta tgt
        lda tg_b
        and #$80
        beq +
        lda #$FF
+       adc tgt+1
        sta tgt+1
        bra tg_in
tg_relw:
        clc
        lda addr
        adc #2
        sta tgt
        lda addr+1
        adc #0
        sta tgt+1
        clc
        lda tgt
        adc d_lo
        sta tgt
        lda tgt+1
        adc d_hi
        sta tgt+1
tg_in:
        ; inside the program?
        lda tgt+1
        cmp load_a+1
        bne +
        lda tgt
        cmp load_a
+       bcc tg_r
        lda pend+2
        bne tg_yes                      ; (it ends at $10000)
        lda tgt+1
        cmp pend+1
        bne +
        lda tgt
        cmp pend
+       bcs tg_r
tg_yes: lda #1
        sta has_tgt
        rts

; the operand, after the mnemonic
operand:
        ldx d_m
        cpx #21
        bcc op_go
        ; rmb/smb/bbr/bbs: the bit first
        jsr put_sp
        lda d_mode
        lsr
        lsr
        lsr
        lsr
        lsr
        ora #'0'
        jsr put
        lda #','
        jsr put
        lda #'$'
        jsr put
        lda d_lo
        jsr put_hex2
        lda d_m
        cmp #22
        bne op_r
        lda #','
        jsr put
        jmp put_target
op_go:
        txa
        asl
        tax
        jmp (op_tab,x)
op_tab: .word op_r, op_imm, op_immw, op_zp, op_zpx, op_zpy, op_abs, op_absx, op_absy
        .word op_ind, op_indx, op_indy, op_indz, op_inds, op_iabsx, op_flat, op_rel, op_rel
        .word op_r, op_q, op_a
op_r:   rts
op_q:   jsr put_sp
        lda #'q'
        jmp put
op_a:   jsr put_sp
        lda #'a'
        jmp put
op_imm:
        jsr put_sp
        lda #'#'
        jsr put
        jmp put_zp
op_immw:
        jsr put_sp
        lda #'#'
        jsr put
        jmp put_w
op_zp:  jsr put_sp
        jmp put_zp
op_zpx: jsr op_zp
        jmp put_cx
op_zpy: jsr op_zp
        jmp put_cy
op_abs: jsr put_sp
        jmp put_abs
op_absx:
        jsr op_abs
put_cx: lda #','
        jsr put
        lda #'x'
        jmp put
op_absy:
        jsr op_abs
put_cy: lda #','
        jsr put
        lda #'y'
        jmp put
op_ind: jsr put_sp
        lda #'('
        jsr put
        jsr put_addr
        lda #')'
        jmp put
op_indx:
        jsr put_sp
        lda #'('
        jsr put
        jsr put_zp
        jsr put_cx
        lda #')'
        jmp put
op_indy:
        jsr put_sp
        lda #'('
        jsr put
        jsr put_zp
        lda #')'
        jsr put
        jmp put_cy
op_indz:
        jsr put_sp
        lda #'('
        jsr put
        jsr put_zp
        lda #')'
        jsr put
        lda #','
        jsr put
        lda #'z'
        jmp put
op_inds:
        jsr put_sp
        lda #'('
        jsr put
        jsr put_zp
        lda #','
        jsr put
        lda #'s'
        jsr put
        lda #')'
        jsr put
        jmp put_cy
op_iabsx:
        jsr put_sp
        lda #'('
        jsr put
        jsr put_addr
        jsr put_cx
        lda #')'
        jmp put
op_flat:
        jsr put_sp
        lda #'['
        jsr put
        jsr put_zp
        lda #']'
        jsr put
        lda #','
        jsr put
        lda #'z'
        jmp put
op_rel: jsr put_sp
        ; (falls into put_target)

; tgt as a label if a line starts there, else as $xxxx
put_target:
        lda has_tgt
        beq pt_num
        lda tgt
        sta bm_a
        lda tgt+1
        sta bm_a+1
        lda #BM_LINE
        jsr bm_test
        beq pt_num
        lda #'L'
        jsr put
        jmp pt_hex
pt_num: lda #'$'
        jsr put
pt_hex: lda tgt+1
        jsr put_hex2
        lda tgt
        jmp put_hex2

; an absolute operand: under $100, @w $00xx (or the assembler makes it zero page)
put_abs:
        lda d_hi
        bne put_addr
        lda #'@'
        jsr put
        lda #'w'
        jsr put
        jsr put_sp
; the operand word as an address (a label if it's one)
put_addr:
        jsr target
        lda has_tgt
        bne put_target
put_w:
        lda #'$'
        jsr put
        lda d_hi
        jsr put_hex2
        lda d_lo
        jmp put_hex2
put_zp:
        lda #'$'
        jsr put
        lda d_lo
        jmp put_hex2

;---------------------------------------------------------------------------------------
; data: .byte lines of up to 8, broken where a label goes
;---------------------------------------------------------------------------------------
; A = a byte at addr that isn't an instruction (its address: addr + ib_i if from in_bytes)
data_byte:
        ldx pass
        bne +
        ; pass 0: a line can start here
        ldx addr
        stx bm_a
        ldx addr+1
        stx bm_a+1
        pha
        lda #BM_LINE
        jsr bm_set
        pla
        rts
+       sta dbyte
        ; where is it? (in_bytes gives several from one addr: only the first can be a label)
        lda drun
        beq db_new
        cmp #8
        beq db_full
        lda d_len
        cmp #1
        bne db_add                      ; (the rest of a long branch)
        lda addr
        sta bm_a
        lda addr+1
        sta bm_a+1
        lda #BM_TGT
        jsr bm_test
        beq db_add
db_full:
        jsr data_flush
db_new:
        jsr line_start
        lda #'.'
        jsr put
        ldx #0
-       lda s_byte,x
        beq +
        jsr put
        inx
        bra -
+       bra db_val
db_add: lda #','
        jsr put
        jsr put_sp
db_val: lda #'$'
        jsr put
        lda dbyte
        jsr put_hex2
        inc drun
        rts
s_byte: .null "byte "

; a .byte line that's going: to the document
data_flush:
        lda drun
        beq +
        lda #0
        sta drun
        jmp line_end
+       rts

;---------------------------------------------------------------------------------------
; lines out
;---------------------------------------------------------------------------------------
; a new line: the label (if one goes at addr) and up to column 8
line_start:
        lda #0
        sta lpos
        lda addr
        sta bm_a
        lda addr+1
        sta bm_a+1
        lda #BM_TGT
        jsr bm_test
        beq +
        lda #'L'
        jsr put
        lda addr+1
        jsr put_hex2
        lda addr
        jsr put_hex2
+
-       jsr put_sp
        lda lpos
        cmp #8
        bcc -
        rts

put_sp: lda #' '
; A -> the line. Keeps X and Y.
put:
        phx
        ldx lpos
        sta lbuf,x
        inc lpos
        plx
        rts
put_hex2:
        pha
        lsr
        lsr
        lsr
        lsr
        jsr put_nib
        pla
        and #15
put_nib:
        cmp #10
        bcc +
        adc #'a' - '0' - 11             ; (carry set)
+       adc #'0'
        jmp put

; the line -> the document, after the others. Sets full if there's no room.
line_end:
        lda full
        bne le_r
        ; in the document's own format
        lda #0
        sta lc
-       ldx lc
        cpx lpos
        beq +
        lda lbuf,x
        jsr API_TO_DOC
        ldx lc
        sta lbuf,x
        inc lc
        bra -
+       ldy #PV_BUF - API_VARS
        jsr pv
        ldy #0
        lda lpos
        sta (wq),y
-       cpy lpos
        beq +
        lda lbuf,y
        iny
        sta (wq),y
        bra -
+       lda nlines
        ora nlines+1
        bne +
        ; (the new document's one line)
        lda #0
        tax
        jsr API_WRITE_LINE
        bra le_made
+       lda nlines
        ldx nlines+1
        jsr API_INSERT_LINE
        bcc le_made
        lda #1
        sta full
        lda #<msg_mem
        ldx #>msg_mem
        ldy #0
        jmp API_MSGBOX
le_made:
        inc nlines
        bne le_r
        inc nlines+1
le_r:   rts

; the first lines: a comment, .cpu and * =
header:
        lda #0
        sta lpos
        lda #';'
        jsr put
        jsr put_sp
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        ldy #0
-       lda (wq),y
        beq +
        jsr put
        iny
        cpy #20
        bne -
+       ldx #0
-       lda s_by,x
        beq +
        jsr put
        inx
        bra -
+       jsr line_end
        lda #0
        sta lpos
        ldx #0
-       lda s_cpu,x
        beq +
        jsr put
        inx
        bra -
+       jsr line_end
        lda #0
        sta lpos
        ldx #0
-       lda s_org,x
        beq +
        jsr put
        inx
        bra -
+       lda load_a+1
        jsr put_hex2
        lda load_a
        jsr put_hex2
        jmp line_end
s_by:   .null ", disassembled by MSEdit"
s_cpu:  .null '        .cpu "45gs02"'
s_org:  .null "        * = $"

;---------------------------------------------------------------------------------------
; the editor's variables
;---------------------------------------------------------------------------------------
pv:
        lda API_VARS,y
        sta wq
        lda API_VARS+1,y
        sta wq+1
        rts
getpv:
        jsr pv
        ldy #0
        lda (wq),y
        rts
setpv:
        pha
        jsr pv
        pla
        ldy #0
        sta (wq),y
        rts

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        .virtual *
        .align 256
t_mi:           .fill 1024              ; the mnemonic, for each prefix and opcode
t_mode:         .fill 1024              ; the mode (+ the bit * 32 for rmb...bbs)
lbuf:           .fill 256
pass:           .byte ?
full:           .byte ?
big:            .byte ?
load_a:         .word ?
pend:           .fill 3
code:           .word ?
addr:           .fill 3
nlines:         .word ?
db:             .fill 8
dx:             .byte ?
avail:          .byte ?
d_len:          .byte ?
d_pre:          .byte ?
d_mi:           .byte ?
d_mode:         .byte ?
d_m:            .byte ?
d_lo:           .byte ?
d_hi:           .byte ?
tgt:            .word ?
has_tgt:        .byte ?
tg_b:           .byte ?
tg_x:           .byte ?
ib_i:           .byte ?
dbyte:          .byte ?
drun:           .byte ?
lpos:           .byte ?
lc:             .byte ?
bm_a:           .word ?
bm_base:        .byte ?
bm_bit:         .byte ?
fb_p:           .word ?
fb_l:           .word ?
fb_n:           .byte ?
bt_mi:          .byte ?
bt_n:           .byte ?
bt_mode:        .byte ?
bt_m:           .byte ?
bt_op:          .byte ?
bt_bits:        .byte ?
bt_c1:          .byte ?
bt_c2:          .byte ?
hm_m:           .byte ?
hm_n:           .byte ?
        .cerror * > PLUGIN_END + 1, "the plugin's buffers don't fit"
        .endv
