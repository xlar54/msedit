;=======================================================================================
; plugins/expr.inc - 64tass expressions, 32-bit and signed, for the plugins (asm, calc).
;
;   expr        the expression in lbuf at ix -> acc. ex_unk is set if something in it isn't
;               known yet (the includer's hooks say so).
;
; The includer provides: lbuf, ix, skip_sp (X = ix, A = the character), is_digit, is_start,
; syntax and deep (errors: they don't return), msg_div0 and fail, encode (A = a character in
; quotes -> its value), and these hooks, each entered with A = the character at ix:
;   ex_star     a * where a value goes (64tass: the program counter)
;   ex_symbol   a name
;   anon_ref    a run of + or -: carry clear and acc = its value if it's a label, carry set if
;               it's a sign
; and the variables in expr_vars.inc.
;=======================================================================================
OP_LOR = 0
OP_LAND = 1
OP_OR = 2
OP_XOR = 3
OP_AND = 4
OP_EQ = 5
OP_NE = 6
OP_LT = 7
OP_LE = 8
OP_GT = 9
OP_GE = 10
OP_SHL = 11
OP_SHR = 12
OP_ADD = 13
OP_SUB = 14
OP_MUL = 15
OP_DIV = 16
OP_MOD = 17

; each: two characters (0 = one), the operator, its precedence
optab:  .byte '|', '|', OP_LOR, 1,  '&', '&', OP_LAND, 2,  '=', '=', OP_EQ, 6
        .byte '!', '=', OP_NE, 6,  '<', '=', OP_LE, 7,  '>', '=', OP_GE, 7
        .byte '<', '<', OP_SHL, 8,  '>', '>', OP_SHR, 8
        .byte '|', 0, OP_OR, 3,  '^', 0, OP_XOR, 4,  '&', 0, OP_AND, 5
        .byte '<', 0, OP_LT, 7,  '>', 0, OP_GT, 7,  '+', 0, OP_ADD, 9,  '-', 0, OP_SUB, 9
        .byte '*', 0, OP_MUL, 10,  '/', 0, OP_DIV, 10,  '%', 0, OP_MOD, 10
        .byte 0
op_jump:
        .word o_lor, o_land, o_or, o_xor, o_and, o_eq, o_ne, o_lt, o_le, o_gt, o_ge
        .word o_shl, o_shr, o_add, o_sub, o_mul, o_div, o_mod

; the expression at ix -> acc. ex_unk is set if it used something that isn't known yet.
; A < or > in front takes the low or high byte of all of it.
expr:
        jsr skip_sp
        cmp #'<'
        bne ex_hi
        inc ix
        jsr expr
        jmp acc_lo
ex_hi:  cmp #'>'
        bne ex_bin
        inc ix
        jsr expr
        jmp acc_hi
ex_bin: lda #1
; A = the lowest precedence to take
binary:
        pha
        jsr unary
bi_loop:
        jsr skip_sp
        jsr peek_op
        beq bi_done
        sta bi_p
        pla
        pha
        cmp bi_p
        beq bi_take
        bcs bi_done
bi_take:
        lda ix
        clc
        adc op_len
        sta ix
        lda op_id
        pha
        jsr push_acc
        lda bi_p
        clc
        adc #1
        jsr binary
        jsr pop_lhs
        pla
        asl
        tax
        jsr bi_apply
        bra bi_loop
bi_done:
        pla
        rts
bi_apply:
        jmp (op_jump,x)

; the operator at ix: A = its precedence (0 = none, Z set), op_id, op_len
peek_op:
        ldy #0
po_loop:
        lda optab,y
        beq po_none
        ldx ix
        cmp lbuf,x
        bne po_next
        lda optab+1,y
        beq po_one
        cmp lbuf+1,x
        bne po_next
        lda #2
        bra po_yes
po_one: lda #1
po_yes: sta op_len
        lda optab+2,y
        sta op_id
        lda optab+3,y
        rts
po_next:
        iny
        iny
        iny
        iny
        bra po_loop
po_none:
        lda #0
        rts

push_acc:
        ldx vsp
        cpx #32
        bcc +
        jmp deep
+       lda acc
        sta vs0,x
        lda acc+1
        sta vs1,x
        lda acc+2
        sta vs2,x
        lda acc+3
        sta vs3,x
        inc vsp
        rts
pop_lhs:
        dec vsp
        ldx vsp
        lda vs0,x
        sta lhs
        lda vs1,x
        sta lhs+1
        lda vs2,x
        sta lhs+2
        lda vs3,x
        sta lhs+3
        rts

unary:
        jsr skip_sp
        cmp #'-'
        beq un_minus
        cmp #'+'
        beq un_plus
        cmp #'~'
        beq un_not
        cmp #'!'
        beq un_lnot
        cmp #'<'
        beq un_lo
        cmp #'>'
        beq un_hi
        cmp #'('
        beq un_paren
        jmp primary
un_minus:
        jsr anon_ref
        bcc un_r
        inc ix
        jsr unary
        jmp negate
un_plus:
        jsr anon_ref
        bcc un_r
        inc ix
        jmp unary
un_not:
        inc ix
        jsr unary
        ldx #3
-       lda acc,x
        eor #$FF
        sta acc,x
        dex
        bpl -
        rts
un_lnot:
        inc ix
        jsr unary
        jsr acc_zero
        beq set_true
        bra set_false
un_lo:
        inc ix
        jsr unary
        jmp acc_lo
un_hi:
        inc ix
        jsr unary
        jmp acc_hi
un_paren:
        inc ix
        jsr expr
        jsr skip_sp
        cmp #')'
        beq +
        jmp syntax
+       inc ix
un_r:   rts

set_true:
        lda #1
        bra +
set_false:
        lda #0
+       sta acc
        lda #0
        sta acc+1
        sta acc+2
        sta acc+3
        rts

; Z set if acc is 0
acc_zero:
        lda acc
        ora acc+1
        ora acc+2
        ora acc+3
        rts
acc_lo:
        lda #0
        sta acc+1
        sta acc+2
        sta acc+3
        rts
acc_hi:
        lda acc+1
        sta acc
        jmp acc_lo
negate:
        sec
        ldx #0
-       lda #0
        sbc acc,x
        sta acc,x
        inx
        txa
        eor #4
        bne -
        rts

primary:
        cmp #'$'
        beq pr_hex
        cmp #'%'
        beq pr_bin
        cmp #'*'
        bne +
        jmp ex_star
+
        cmp #'"'
        beq pr_chr
        cmp #$27
        beq pr_chr
        jsr is_digit
        bcc pr_dec
        jsr is_start
        bcs +
        jmp ex_symbol
+       jmp syntax
pr_hex:
        inc ix
        jsr acc_clear
        ldy #0
ph_loop:
        ldx ix
        lda lbuf,x
        jsr hexval
        bcs ph_end
        pha
        jsr shl4
        pla
        ora acc
        sta acc
        inc ix
        iny
        bra ph_loop
ph_end:
        cpy #0
        bne +
        jmp syntax
+       rts
pr_bin:
        inc ix
        jsr acc_clear
        ldy #0
pb_loop:
        ldx ix
        lda lbuf,x
        cmp #'0'
        beq +
        cmp #'1'
        bne ph_end
+       lsr                             ; the bit -> carry
        rol acc
        rol acc+1
        rol acc+2
        rol acc+3
        inc ix
        iny
        bra pb_loop
pr_dec:
        jsr acc_clear
pd_loop:
        ldx ix
        lda lbuf,x
        jsr is_digit
        bcs pd_end
        and #15
        pha
        jsr mul10
        pla
        clc
        adc acc
        sta acc
        bcc +
        inc acc+1
        bne +
        inc acc+2
        bne +
        inc acc+3
+       inc ix
        bra pd_loop
pd_end: rts
pr_chr:
        sta qch
        ldx ix
        lda lbuf+1,x
        bne +
        jmp syntax
+       lda lbuf+2,x
        cmp qch
        beq +
        jmp syntax
+       jsr acc_clear
        lda lbuf+1,x
        jsr encode
        sta acc
        lda ix
        clc
        adc #3
        sta ix
        rts
acc_clear:
        lda #0
        sta acc
        sta acc+1
        sta acc+2
        sta acc+3
        rts

; A = a character: its hex digit's value, carry clear. Carry set if it isn't one.
hexval:
        jsr is_digit
        bcs +
        and #15
        rts
+       ora #$20
        cmp #'a'
        bcc +
        cmp #'f' + 1
        bcs +
        sbc #'a' - 11                   ; (carry clear: - ('a' - 10))
        clc
        rts
+       sec
        rts

shl4:
        ldx #4
-       asl acc
        rol acc+1
        rol acc+2
        rol acc+3
        dex
        bne -
        rts

mul10:
        ldx #3
-       lda acc,x
        sta lhs,x
        dex
        bpl -
        jsr shl1
        jsr shl1                        ; * 4
        clc
        ldx #0
-       lda acc,x
        adc lhs,x
        sta acc,x
        inx
        txa
        eor #4
        bne -
        ; * 5, then * 2
shl1:   asl acc
        rol acc+1
        rol acc+2
        rol acc+3
        rts

o_lor:
        jsr lhs_zero
        beq o_r
lhs_to_acc:
        ldx #3
-       lda lhs,x
        sta acc,x
        dex
        bpl -
o_r:    rts
o_land:
        jsr lhs_zero
        beq lhs_to_acc
        rts
o_or:
        ldx #3
-       lda lhs,x
        ora acc,x
        sta acc,x
        dex
        bpl -
        rts
o_xor:
        ldx #3
-       lda lhs,x
        eor acc,x
        sta acc,x
        dex
        bpl -
        rts
o_and:
        ldx #3
-       lda lhs,x
        and acc,x
        sta acc,x
        dex
        bpl -
        rts
o_eq:
        jsr compare
        lda c_eq
        jmp set_bool
o_ne:
        jsr compare
        lda c_eq
        eor #1
        jmp set_bool
o_lt:
        jsr compare
        lda c_lt
        jmp set_bool
o_ge:
        jsr compare
        lda c_lt
        eor #1
        jmp set_bool
o_gt:
        jsr compare
        lda c_lt
        ora c_eq
        eor #1
        jmp set_bool
o_le:
        jsr compare
        lda c_lt
        ora c_eq
set_bool:
        sta acc
        jmp acc_lo
o_add:
        clc
        ldx #0
-       lda lhs,x
        adc acc,x
        sta acc,x
        inx
        txa
        eor #4
        bne -
        rts
o_sub:
        sec
        ldx #0
-       lda lhs,x
        sbc acc,x
        sta acc,x
        inx
        txa
        eor #4
        bne -
        rts
o_mul:
        ldx #3
-       lda lhs,x
        sta $D770,x
        lda acc,x
        sta $D774,x
        dex
        bpl -
        nop
        nop
        ldx #3
-       lda $D778,x
        sta acc,x
        dex
        bpl -
        rts
o_shl:
        jsr shift_n
-       dey
        bmi lhs_to_acc
        asl lhs
        rol lhs+1
        rol lhs+2
        rol lhs+3
        bra -
o_shr:
        jsr shift_n
-       dey
        bmi lhs_to_acc
        lda lhs+3
        cmp #$80
        ror lhs+3
        ror lhs+2
        ror lhs+1
        ror lhs
        bra -
; Y = the shift count, 0-32
shift_n:
        ldy #32
        lda acc+1
        ora acc+2
        ora acc+3
        bne +
        lda acc
        cmp #32
        bcs +
        tay
+       rts
o_div:
        jsr divide_floor
        ldx #3
-       lda quo,x
        sta acc,x
        dex
        bpl -
        rts
o_mod:
        jsr divide_floor
        ldx #3
-       lda rem,x
        sta acc,x
        dex
        bpl -
        rts

; lhs / acc rounded down, as 64tass does (-7 / 2 = -4, 7 % -3 = -2): quo, rem
divide_floor:
        ldx #3
-       lda acc,x
        sta dvsr,x
        dex
        bpl -
        jsr divide
        lda d_sq
        beq +
        sec
        ldx #0
-       lda #0
        sbc quo,x
        sta quo,x
        inx
        txa
        eor #4
        bne -
+       lda d_sr
        beq +
        sec
        ldx #0
-       lda #0
        sbc rem,x
        sta rem,x
        inx
        txa
        eor #4
        bne -
+       ; the signs differ and there's a remainder: one lower, and the remainder from there
        lda d_sq
        beq df_r
        lda rem
        ora rem+1
        ora rem+2
        ora rem+3
        beq df_r
        clc                             ; (quo - 1: the borrow does it)
        ldx #0
-       lda quo,x
        sbc #0
        sta quo,x
        inx
        txa
        eor #4
        bne -
        clc
        ldx #0
-       lda rem,x
        adc dvsr,x
        sta rem,x
        inx
        txa
        eor #4
        bne -
df_r:   rts

; lhs / acc: quo, rem, truncated; d_sq = the quotient's sign, d_sr = the remainder's
divide:
        jsr acc_zero
        bne +
        lda ex_unk
        bne dv_unk
        lda #<msg_div0
        ldx #>msg_div0
        jmp fail
dv_unk: lda #1
        sta acc
+       lda lhs+3
        and #$80
        sta d_sr
        beq +
        jsr lhs_neg
+       lda acc+3
        and #$80
        eor d_sr
        sta d_sq
        lda acc+3
        bpl +
        jsr negate
+       ldx #3
-       lda lhs,x
        sta $D770,x
        lda acc,x
        sta $D774,x
        dex
        bpl -
-       bit $D70F
        bmi -
        ; (all of it first: writing MULTINA changes it)
        ldx #3
-       lda $D76C,x
        sta quo,x
        dex
        bpl -
        ldx #3
-       lda quo,x
        sta $D770,x
        dex
        bpl -
        nop
        nop
        ; rem = lhs - quo * acc
        sec
        ldx #0
-       lda lhs,x
        sbc $D778,x
        sta rem,x
        inx
        txa
        eor #4
        bne -
        rts
lhs_neg:
        sec
        ldx #0
-       lda #0
        sbc lhs,x
        sta lhs,x
        inx
        txa
        eor #4
        bne -
        rts
lhs_zero:
        lda lhs
        ora lhs+1
        ora lhs+2
        ora lhs+3
        rts

; lhs against acc, signed: c_eq, c_lt (1 or 0)
compare:
        lda #0
        sta c_eq
        lda lhs
        cmp acc
        bne +
        lda lhs+1
        cmp acc+1
        bne +
        lda lhs+2
        cmp acc+2
        bne +
        lda lhs+3
        cmp acc+3
        bne +
        inc c_eq
+       sec
        lda lhs
        sbc acc
        lda lhs+1
        sbc acc+1
        lda lhs+2
        sbc acc+2
        lda lhs+3
        sbc acc+3
        bvc +
        eor #$80
+       asl
        lda #0
        rol
        sta c_lt
        rts

; carry clear if acc is 0-$FFFF (or not known yet)
acc_fits16:
        lda ex_unk
        bne +
        lda acc+2
        ora acc+3
        bne ++
+       clc
        rts
+       sec
        rts
; carry clear if acc is 0-255 (or not known yet)
acc_fits8:
        lda ex_unk
        bne +
        lda acc+1
        ora acc+2
        ora acc+3
        bne ++
+       clc
        rts
+       sec
        rts
; carry clear if acc is -128-255
acc_fits_s8:
        jsr acc_fits8
        bcc +
        lda acc+1
        and acc+2
        and acc+3
        cmp #$FF
        bne ++
        lda acc
        bpl ++
        clc
+       rts
+       sec
        rts
; carry clear if acc is -32768-65535
acc_fits_s16:
        jsr acc_fits16
        bcc +
        lda acc+2
        and acc+3
        cmp #$FF
        bne ++
        lda acc+1
        bpl ++
        clc
+       rts
+       sec
        rts

