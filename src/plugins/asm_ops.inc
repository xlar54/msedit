; plugins/asm_ops.inc - the 45GS02 instructions, as 64tass assembles them.
; Made by private/tools/asm_optable.py from 64tass itself: don't edit by hand.
;
; op_names: each mnemonic, 4 bytes (0 padded). op_start: where its forms start, op_nforms:
; how many. op_forms: 2 bytes a form: mode + prefix * 32 (1 = $EA, 2 = $42 $42,
; 3 = $42 $42 $EA), then the opcode.

OP_COUNT = 104
op_names:
        .text "adc", 0
        .text "adq", 0
        .text "and", 0
        .text "anq", 0
        .text "asl", 0
        .text "asr", 0
        .text "asw", 0
        .text "bbr", 0
        .text "bbs", 0
        .text "bcc", 0
        .text "bcs", 0
        .text "beq", 0
        .text "bit", 0
        .text "bmi", 0
        .text "bne", 0
        .text "bpl", 0
        .text "bra", 0
        .text "brk", 0
        .text "bsr", 0
        .text "btq", 0
        .text "bvc", 0
        .text "bvs", 0
        .text "clc", 0
        .text "cld", 0
        .text "cle", 0
        .text "cli", 0
        .text "clv", 0
        .text "cmp", 0
        .text "cpq", 0
        .text "cpx", 0
        .text "cpy", 0
        .text "cpz", 0
        .text "dec", 0
        .text "deq", 0
        .text "dew", 0
        .text "dex", 0
        .text "dey", 0
        .text "dez", 0
        .text "eom", 0
        .text "eoq", 0
        .text "eor", 0
        .text "inc", 0
        .text "inq", 0
        .text "inw", 0
        .text "inx", 0
        .text "iny", 0
        .text "inz", 0
        .text "jmp", 0
        .text "jsr", 0
        .text "lda", 0
        .text "ldq", 0
        .text "ldx", 0
        .text "ldy", 0
        .text "ldz", 0
        .text "lsr", 0
        .text "map", 0
        .text "neg", 0
        .text "nop", 0
        .text "ora", 0
        .text "orq", 0
        .text "pha", 0
        .text "php", 0
        .text "phw", 0
        .text "phx", 0
        .text "phy", 0
        .text "phz", 0
        .text "pla", 0
        .text "plp", 0
        .text "plx", 0
        .text "ply", 0
        .text "plz", 0
        .text "rmb", 0
        .text "rol", 0
        .text "ror", 0
        .text "row", 0
        .text "rti", 0
        .text "rtn", 0
        .text "rts", 0
        .text "sbc", 0
        .text "sbq", 0
        .text "sec", 0
        .text "sed", 0
        .text "see", 0
        .text "sei", 0
        .text "smb", 0
        .text "sta", 0
        .text "stq", 0
        .text "stx", 0
        .text "sty", 0
        .text "stz", 0
        .text "tab", 0
        .text "tax", 0
        .text "tay", 0
        .text "taz", 0
        .text "tba", 0
        .text "trb", 0
        .text "tsb", 0
        .text "tsx", 0
        .text "tsy", 0
        .text "txa", 0
        .text "txs", 0
        .text "tya", 0
        .text "tys", 0
        .text "tza", 0
op_start:
        .word op_forms + 0    ; adc
        .word op_forms + 20    ; adq
        .word op_forms + 24    ; and
        .word op_forms + 44    ; anq
        .word op_forms + 48    ; asl
        .word op_forms + 62    ; asr
        .word op_forms + 72    ; asw
        .word op_forms + 74    ; bbr
        .word op_forms + 76    ; bbs
        .word op_forms + 78    ; bcc
        .word op_forms + 82    ; bcs
        .word op_forms + 86    ; beq
        .word op_forms + 90    ; bit
        .word op_forms + 100    ; bmi
        .word op_forms + 104    ; bne
        .word op_forms + 108    ; bpl
        .word op_forms + 112    ; bra
        .word op_forms + 116    ; brk
        .word op_forms + 120    ; bsr
        .word op_forms + 122    ; btq
        .word op_forms + 126    ; bvc
        .word op_forms + 130    ; bvs
        .word op_forms + 134    ; clc
        .word op_forms + 136    ; cld
        .word op_forms + 138    ; cle
        .word op_forms + 140    ; cli
        .word op_forms + 142    ; clv
        .word op_forms + 144    ; cmp
        .word op_forms + 164    ; cpq
        .word op_forms + 168    ; cpx
        .word op_forms + 174    ; cpy
        .word op_forms + 180    ; cpz
        .word op_forms + 186    ; dec
        .word op_forms + 198    ; deq
        .word op_forms + 200    ; dew
        .word op_forms + 202    ; dex
        .word op_forms + 204    ; dey
        .word op_forms + 206    ; dez
        .word op_forms + 208    ; eom
        .word op_forms + 210    ; eoq
        .word op_forms + 214    ; eor
        .word op_forms + 234    ; inc
        .word op_forms + 246    ; inq
        .word op_forms + 248    ; inw
        .word op_forms + 250    ; inx
        .word op_forms + 252    ; iny
        .word op_forms + 254    ; inz
        .word op_forms + 256    ; jmp
        .word op_forms + 262    ; jsr
        .word op_forms + 268    ; lda
        .word op_forms + 290    ; ldq
        .word op_forms + 298    ; ldx
        .word op_forms + 310    ; ldy
        .word op_forms + 322    ; ldz
        .word op_forms + 330    ; lsr
        .word op_forms + 344    ; map
        .word op_forms + 346    ; neg
        .word op_forms + 350    ; nop
        .word op_forms + 352    ; ora
        .word op_forms + 372    ; orq
        .word op_forms + 376    ; pha
        .word op_forms + 378    ; php
        .word op_forms + 380    ; phw
        .word op_forms + 384    ; phx
        .word op_forms + 386    ; phy
        .word op_forms + 388    ; phz
        .word op_forms + 390    ; pla
        .word op_forms + 392    ; plp
        .word op_forms + 394    ; plx
        .word op_forms + 396    ; ply
        .word op_forms + 398    ; plz
        .word op_forms + 400    ; rmb
        .word op_forms + 402    ; rol
        .word op_forms + 416    ; ror
        .word op_forms + 430    ; row
        .word op_forms + 432    ; rti
        .word op_forms + 434    ; rtn
        .word op_forms + 436    ; rts
        .word op_forms + 440    ; sbc
        .word op_forms + 460    ; sbq
        .word op_forms + 464    ; sec
        .word op_forms + 466    ; sed
        .word op_forms + 468    ; see
        .word op_forms + 470    ; sei
        .word op_forms + 472    ; smb
        .word op_forms + 474    ; sta
        .word op_forms + 494    ; stq
        .word op_forms + 498    ; stx
        .word op_forms + 506    ; sty
        .word op_forms + 514    ; stz
        .word op_forms + 522    ; tab
        .word op_forms + 524    ; tax
        .word op_forms + 526    ; tay
        .word op_forms + 528    ; taz
        .word op_forms + 530    ; tba
        .word op_forms + 532    ; trb
        .word op_forms + 536    ; tsb
        .word op_forms + 540    ; tsx
        .word op_forms + 542    ; tsy
        .word op_forms + 544    ; txa
        .word op_forms + 546    ; txs
        .word op_forms + 548    ; tya
        .word op_forms + 550    ; tys
        .word op_forms + 554    ; tza
op_nforms:
        .byte 10, 2, 10, 2, 7, 5, 1, 1, 1, 2, 2, 2, 5, 2, 2, 2, 2, 2, 1, 2, 2, 2, 1, 1, 1, 1, 1, 10, 2, 3, 3, 3, 6, 1, 1, 1, 1, 1, 1, 2, 10, 6, 1, 1, 1, 1, 1, 3, 3, 11, 4, 6, 6, 4, 7, 1, 2, 1, 10, 2, 1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 7, 7, 1, 1, 1, 2, 10, 2, 1, 1, 1, 1, 1, 10, 2, 4, 4, 4, 1, 1, 1, 1, 1, 2, 2, 1, 1, 1, 1, 1, 2, 1
op_forms:
        .byte 1, $69, 3, $65, 4, $75, 6, $6d, 7, $7d, 8, $79, 10, $61, 11, $71, 12, $72, 47, $72    ; adc
        .byte 67, $65, 70, $6d    ; adq
        .byte 1, $29, 3, $25, 4, $35, 6, $2d, 7, $3d, 8, $39, 10, $21, 11, $31, 12, $32, 47, $32    ; and
        .byte 67, $25, 70, $2d    ; anq
        .byte 0, $0a, 3, $06, 4, $16, 6, $0e, 7, $1e, 83, $0a, 20, $0a    ; asl
        .byte 0, $43, 3, $44, 4, $54, 83, $43, 20, $43    ; asr
        .byte 6, $cb    ; asw
        .byte 18, $0f    ; bbr
        .byte 18, $8f    ; bbs
        .byte 16, $90, 17, $93    ; bcc
        .byte 16, $b0, 17, $b3    ; bcs
        .byte 16, $f0, 17, $f3    ; beq
        .byte 1, $89, 3, $24, 4, $34, 6, $2c, 7, $3c    ; bit
        .byte 16, $30, 17, $33    ; bmi
        .byte 16, $d0, 17, $d3    ; bne
        .byte 16, $10, 17, $13    ; bpl
        .byte 16, $80, 17, $83    ; bra
        .byte 0, $00, 1, $00    ; brk
        .byte 17, $63    ; bsr
        .byte 67, $24, 70, $2c    ; btq
        .byte 16, $50, 17, $53    ; bvc
        .byte 16, $70, 17, $73    ; bvs
        .byte 0, $18    ; clc
        .byte 0, $d8    ; cld
        .byte 0, $02    ; cle
        .byte 0, $58    ; cli
        .byte 0, $b8    ; clv
        .byte 1, $c9, 3, $c5, 4, $d5, 6, $cd, 7, $dd, 8, $d9, 10, $c1, 11, $d1, 12, $d2, 47, $d2    ; cmp
        .byte 67, $c5, 70, $cd    ; cpq
        .byte 1, $e0, 3, $e4, 6, $ec    ; cpx
        .byte 1, $c0, 3, $c4, 6, $cc    ; cpy
        .byte 1, $c2, 3, $d4, 6, $dc    ; cpz
        .byte 3, $c6, 4, $d6, 6, $ce, 7, $de, 83, $3a, 20, $3a    ; dec
        .byte 64, $3a    ; deq
        .byte 3, $c3    ; dew
        .byte 0, $ca    ; dex
        .byte 0, $88    ; dey
        .byte 0, $3b    ; dez
        .byte 0, $ea    ; eom
        .byte 67, $45, 70, $4d    ; eoq
        .byte 1, $49, 3, $45, 4, $55, 6, $4d, 7, $5d, 8, $59, 10, $41, 11, $51, 12, $52, 47, $52    ; eor
        .byte 3, $e6, 4, $f6, 6, $ee, 7, $fe, 83, $1a, 20, $1a    ; inc
        .byte 64, $1a    ; inq
        .byte 3, $e3    ; inw
        .byte 0, $e8    ; inx
        .byte 0, $c8    ; iny
        .byte 0, $1b    ; inz
        .byte 6, $4c, 9, $6c, 14, $7c    ; jmp
        .byte 6, $20, 9, $22, 14, $23    ; jsr
        .byte 1, $a9, 3, $a5, 4, $b5, 6, $ad, 7, $bd, 8, $b9, 10, $a1, 11, $b1, 12, $b2, 13, $e2, 47, $b2    ; lda
        .byte 67, $a5, 70, $ad, 76, $b2, 111, $b2    ; ldq
        .byte 1, $a2, 3, $a6, 5, $b6, 6, $ae, 8, $be, 20, $aa    ; ldx
        .byte 1, $a0, 3, $a4, 4, $b4, 6, $ac, 7, $bc, 20, $a8    ; ldy
        .byte 1, $a3, 6, $ab, 7, $bb, 20, $4b    ; ldz
        .byte 0, $4a, 3, $46, 4, $56, 6, $4e, 7, $5e, 83, $4a, 20, $4a    ; lsr
        .byte 0, $5c    ; map
        .byte 0, $42, 20, $42    ; neg
        .byte 0, $ea    ; nop
        .byte 1, $09, 3, $05, 4, $15, 6, $0d, 7, $1d, 8, $19, 10, $01, 11, $11, 12, $12, 47, $12    ; ora
        .byte 67, $05, 70, $0d    ; orq
        .byte 0, $48    ; pha
        .byte 0, $08    ; php
        .byte 2, $f4, 6, $fc    ; phw
        .byte 0, $da    ; phx
        .byte 0, $5a    ; phy
        .byte 0, $db    ; phz
        .byte 0, $68    ; pla
        .byte 0, $28    ; plp
        .byte 0, $fa    ; plx
        .byte 0, $7a    ; ply
        .byte 0, $fb    ; plz
        .byte 3, $07    ; rmb
        .byte 0, $2a, 3, $26, 4, $36, 6, $2e, 7, $3e, 83, $2a, 20, $2a    ; rol
        .byte 0, $6a, 3, $66, 4, $76, 6, $6e, 7, $7e, 83, $6a, 20, $6a    ; ror
        .byte 6, $eb    ; row
        .byte 0, $40    ; rti
        .byte 1, $62    ; rtn
        .byte 0, $60, 1, $62    ; rts
        .byte 1, $e9, 3, $e5, 4, $f5, 6, $ed, 7, $fd, 8, $f9, 10, $e1, 11, $f1, 12, $f2, 47, $f2    ; sbc
        .byte 67, $e5, 70, $ed    ; sbq
        .byte 0, $38    ; sec
        .byte 0, $f8    ; sed
        .byte 0, $03    ; see
        .byte 0, $78    ; sei
        .byte 3, $87    ; smb
        .byte 3, $85, 4, $95, 6, $8d, 7, $9d, 8, $99, 10, $81, 11, $91, 12, $92, 13, $82, 47, $92    ; sta
        .byte 67, $85, 70, $8d    ; stq
        .byte 3, $86, 5, $96, 6, $8e, 8, $9b    ; stx
        .byte 3, $84, 4, $94, 6, $8c, 7, $8b    ; sty
        .byte 3, $64, 4, $74, 6, $9c, 7, $9e    ; stz
        .byte 0, $5b    ; tab
        .byte 0, $aa    ; tax
        .byte 0, $a8    ; tay
        .byte 0, $4b    ; taz
        .byte 0, $7b    ; tba
        .byte 3, $14, 6, $1c    ; trb
        .byte 3, $04, 6, $0c    ; tsb
        .byte 0, $ba    ; tsx
        .byte 0, $0b    ; tsy
        .byte 0, $8a    ; txa
        .byte 0, $9a    ; txs
        .byte 0, $98    ; tya
        .byte 0, $2b, 6, $f4    ; tys
        .byte 0, $6b    ; tza
