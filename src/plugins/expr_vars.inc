; plugins/expr_vars.inc - expr.inc's variables: include it where the plugin keeps its own
;   (not in the file: in a .virtual)
acc:            .dword ?
lhs:            .dword ?
quo:            .dword ?
rem:            .dword ?
dvsr:           .dword ?
d_sq:           .byte ?
d_sr:           .byte ?
c_eq:           .byte ?
c_lt:           .byte ?
bi_p:           .byte ?
op_len:         .byte ?
op_id:          .byte ?
qch:            .byte ?
ex_unk:         .byte ?
vsp:            .byte ?
vs0:            .fill 32
vs1:            .fill 32
vs2:            .fill 32
vs3:            .fill 32
