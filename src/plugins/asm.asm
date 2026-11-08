;=======================================================================================
; plugins/asm.asm - an assembler for the 45GS02, in 64tass's syntax.
;
;   Assemble    this document -> a program (a PRG file), as "64tass --cbm-prg -C" makes it
;
; What it takes, as 64tass does:
;   * every 6502, 65C02, 65CE02 and 45GS02 instruction and addressing mode, including
;     [zp],z, the Q instructions (ldq, adq, asl q...), rmb/smb/bbr/bbs n,zp and long branches
;     (picked by themselves when a short one won't reach), zero page picked when it fits,
;     @b / @w to choose
;   * labels (case sensitive), constants (= and :=, .var), _local labels (from one label to
;     the next), + and - anonymous labels, * = and *
;   * expressions: numbers ($hex, %binary, decimal, 'c'), < and >, + - * / % << >> & | ^
;     ~ ! == != < > <= >= && || and brackets
;   * .byte .char .text .null .word .addr .rta .long .dword (with ? for gaps) .fill .align
;     .enc "none"/"screen", .if .ifne .ifeq .ifpl .ifmi .elsif .else .endif .fi, .macro and
;     .segment (\1, \name, defaults), .rept, .virtual, .logical, .comment, .cerror .error,
;     .cpu, .end
;   * as many passes as it takes to settle, up to MAXPASS
; Not (yet): .include, .binary, .proc/.block scopes, .section, .for, functions.
;
; Memory: the program is built at its own addresses in PLUGIN_ATTIC (64 KB), and the symbols
; and the anonymous labels' addresses take the other 64 KB.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/zp.asm"

; base page: any editor call may change these, so they're set up again after each one
sp      = ptr0                          ; 32-bit: a symbol
ap      = ptr1                          ; 32-bit: the program image
xp      = ptr2                          ; 32-bit: the anonymous labels
wp      = tmp4                          ; 16-bit pointers
wq      = tmp6

IMG     = PLUGIN_ATTIC                  ; the program, at its addresses
SYMS    = PLUGIN_ATTIC + $10000         ; the symbols, from offset 16 up to SYM_END
SYM_END = $C000
ANON_PB = $C0                           ; "+" labels at SYMS + $C000, "-" at SYMS + $E000:
ANON_MB = $E0                           ;   2 bytes each
ANON_MAX = $1000
MAXPASS = 10
FR_MAX  = 8                             ; macros and .repts inside each other
FR_ARGS = 192                           ; room for one macro's arguments
CD_MAX  = 16                            ; .ifs inside each other
VS_MAX  = 8                             ; .virtuals and .logicals inside each other

; a symbol: these offsets
S_NEXT  = 0                             ; word: the next in its hash chain (0 = none)
S_VAL   = 2                             ; dword
S_PASS  = 6                             ; the pass that last defined it
S_FLAGS = 7
S_SCOPE = 8                             ; word: 0 = global, else a macro call's or a label's
S_LEN   = 10
S_NAME  = 11
F_VAR   = 1                             ; can be defined again
F_MACRO = 2                             ; value = the .macro line
F_SEG   = 4                             ; a .segment: no scope of its own

; directive flags
DF_COND  = 1                            ; runs while .if skips lines
DF_MOPEN = 2
DF_MCLOSE = 4
DF_ROPEN = 8
DF_RCLOSE = 16
DF_CCLOSE = 32

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 1
        #PLUGIN_COMMAND asm_main
        #PLUGIN_TEXT "&Assemble...", "Assembles this 64tass source into a program (a PRG)"

asm_main:
        jsr assemble
        bcs +
        jsr save_prg
+       ldz #0
        rts

;---------------------------------------------------------------------------------------
; the editor's variables
;---------------------------------------------------------------------------------------
; Y = a PV_ entry - API_VARS: wq = the variable's address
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

;---------------------------------------------------------------------------------------
; the passes
;---------------------------------------------------------------------------------------
; Carry set if there was an error (it's been shown, and the cursor is on its line).
assemble:
        ldx #0
        txa
-       sta htab_lo,x
        sta htab_hi,x
        inx
        bne -
        lda #16
        sta heap
        lda #0
        sta heap+1
        sta pass
        sta err_nol
        sta nplus
        sta nplus+1
        sta nminus
        sta nminus+1
        ldy #PV_DOC_PET - API_VARS
        jsr getpv
        sta ispet
as_pass:
        inc pass
        jsr pass_init
        jsr show_pass
as_line:
        lda ended
        bne as_end
        jsr more_lines
        bcs as_eof
        jsr read_line
        tsx
        stx line_sp
        jsr do_line
as_next:                                ; (an error comes back here, from any depth)
        ldz #0
        bra as_line
as_eof:
        lda mdef
        beq +
        lda mline
        sta cur
        lda mline+1
        sta cur+1
        lda #<msg_noend
        ldx #>msg_noend
        jsr note_err
+       lda cdepth
        beq +
        ldx #0
        lda cl_lo,x
        sta cur
        lda cl_hi,x
        sta cur+1
        lda #<msg_noendif
        ldx #>msg_noendif
        jsr note_err
+       lda fdepth
        beq as_end
        lda #<msg_noendm
        ldx #>msg_noendm
        jsr note_err
as_end:
        lda changed
        bne as_again
        lda pass
        cmp #1
        bne as_settled
as_again:
        lda pass
        cmp #MAXPASS
        bcc as_pass
        lda #<msg_settle
        ldx #>msg_settle
        sta err_msg
        stx err_msg+1
        lda #0
        sta err_line
        sta err_line+1
        sta err_col
        sta ename
        lda #1
        sta err
        sta err_nol
as_settled:
        lda err
        beq +
        jsr show_error
        sec
        rts
+       clc
        rts

pass_init:
        lda #0
        ldx #0
-       sta pstate,x
        inx
        cpx #pstate_end - pstate
        bne -
        lda nplus
        sta pplus
        lda nplus+1
        sta pplus+1
        lda #0
        sta nplus
        sta nplus+1
        sta nminus
        sta nminus+1
        ; the image: all zeros, 64 KB in two DMA fills
        lda #$00
        sta dma_dst
        jsr dma_go
        lda #$80
        sta dma_dst
        ; (falls into dma_go)
dma_go:
        lda #0
        sta $D702
        sta $D704
        lda #>dma_fill
        sta $D701
        lda #<dma_fill
        sta $D705
        rts
dma_fill:
        .byte $0B                       ; F018B
        .byte $81, IMG >> 20            ; destination megabyte
        .byte $00
        .byte $03                       ; fill
        .word $8000                     ; count
        .word $0000                     ; the value
        .byte $00
dma_dst = * + 1
        .word $0000                     ; destination
        .byte (IMG >> 16) & $0F
        .byte $00
        .word $0000

; carry set once ln is past the document's last line
more_lines:
        ldy #PV_LINES - API_VARS
        jsr pv
        ldy #1
        lda ln+1
        cmp (wq),y
        bne +
        dey
        lda ln
        cmp (wq),y
+       rts

; status bar: " Assembling: pass N"
show_pass:
        lda pass
        ora #'0'
        cmp #'9' + 1
        bcc +
        lda #'+'
+       sta msg_pass_n
        lda #<msg_pass
        ldx #>msg_pass
        jmp API_STATUS
msg_pass:       .text " Assembling: pass "
msg_pass_n:     .null "1"

;---------------------------------------------------------------------------------------
; lines
;---------------------------------------------------------------------------------------
; document line A/X -> raw, rlen, in ASCII
fetch:
        jsr API_READ_LINE
        ldy #PV_BUF - API_VARS
        jsr pv
        ldy #0
        lda (wq),y
        sta rlen
-       cpy rlen
        beq +
        iny
        lda (wq),y
        sta raw-1,y
        bra -
+       lda #0
        sta raw,y
        sta fi
fe_conv:
        ldx fi
        cpx rlen
        beq fe_done
        lda raw,x
        ldy ispet
        beq +
        jsr API_FROM_DOC
        ldx fi
+       cmp #9                          ; a tab is a space
        beq fe_sp
        cmp #0
        bne +
fe_sp:  lda #' '
+       sta raw,x
        inc fi
        bra fe_conv
fe_done:
        rts

; the next line -> lbuf (macro arguments put in)
read_line:
        lda ln
        sta cur
        ldx ln+1
        stx cur+1
        jsr fetch
        inc ln
        bne +
        inc ln+1
+       ; (falls into expand)

; raw -> lbuf, with \1-\9 and \name replaced by the innermost macro call's arguments
expand:
        jsr find_mframe
        bcc ex_subst
        ldx #0
-       lda raw,x
        sta lbuf,x
        beq +
        inx
        bne -
+       rts
ex_subst:
        stx mf
        lda #0
        sta ri
        sta li
ex_loop:
        ldx ri
        lda raw,x
        beq ex_end
        cmp #'\'
        bne ex_copy
        lda raw+1,x
        cmp #'1'
        bcc ex_name
        cmp #'9' + 1
        bcs ex_name
        sec
        sbc #'1'
        inc ri
        inc ri
        jsr arg_by_index
        bcs ex_loop                     ; (none: nothing)
        jsr ex_put_wp
        bra ex_loop
ex_name:
        jsr is_start
        bcs ex_back
        ; the name after the backslash -> nm2
        inx
        ldy #0
-       lda raw,x
        jsr is_word
        bcs +
        sta nm2,y
        iny
        inx
        cpy #31
        bcc -
+       lda #0
        sta nm2,y
        jsr arg_by_name
        bcs ex_back
        stx ri
        jsr ex_put_wp
        bra ex_loop
ex_back:
        lda #'\'
ex_copy:
        jsr ex_put
        inc ri
        bra ex_loop
ex_end:
        ldx li
        lda #0
        sta lbuf,x
        rts
; A -> lbuf (as much as fits)
ex_put:
        ldx li
        cpx #255
        bcs +
        sta lbuf,x
        inc li
+       rts
; the text at wp -> lbuf
ex_put_wp:
        ldy #0
-       lda (wp),y
        beq +
        jsr ex_put
        iny
        bne -
+       rts

; the innermost macro call (not .rept): X = its frame, carry clear. Carry set if none.
find_mframe:
        ldx fdepth
-       dex
        bmi +
        lda fr_type,x
        cmp #3
        beq -
        clc
        rts
+       sec
        rts

; wp = frame mf's argument buffer
frame_buf:
        ldx mf
        lda fr_ab_lo,x
        sta wp
        lda fr_ab_hi,x
        sta wp+1
        rts

; wp past the string there
skip_str:
        ldy #0
-       lda (wp),y
        beq +
        iny
        bne -
+       iny
        tya
        clc
        adc wp
        sta wp
        bcc +
        inc wp+1
+       rts

; A = which argument (from 0): wp = its text. Carry set if there isn't one.
arg_by_index:
        sta ak
        ldx mf
        cmp fr_nargs,x
        bcs +
        jsr frame_buf
-       lda ak
        beq ++
        jsr skip_str                    ; the name
        jsr skip_str                    ; the value
        dec ak
        bra -
+       sec
        rts
+       jsr skip_str                    ; (its name)
        clc
        rts

; nm2 = a parameter's name: wp = its text, carry clear. Carry set if it isn't one.
; Keeps X.
arg_by_name:
        stx ab_x
        jsr frame_buf
        ldx mf
        lda fr_nargs,x
        sta ak
ab_next:
        lda ak
        beq ab_none
        ldy #0
-       lda (wp),y
        cmp nm2,y
        bne ab_skip
        cmp #0
        beq ab_yes
        iny
        bra -
ab_skip:
        jsr skip_str
        jsr skip_str
        dec ak
        bra ab_next
ab_yes:
        jsr skip_str
        ldx ab_x
        clc
        rts
ab_none:
        ldx ab_x
        sec
        rts

;---------------------------------------------------------------------------------------
; a line
;---------------------------------------------------------------------------------------
do_line:
        lda #0
        sta ix
        sta ex_unk
        sta vsp
        lda mdef
        beq dl_cond
        ; in a .macro's body, a .rept that's skipped, or a .comment: just look for its end
        jsr first_dir
        bcs dl_r
        lda mkind
        cmp #1
        bne dl_rept
        lda dflags
        and #DF_MOPEN
        beq +
        inc mdepth
+       lda dflags
        and #DF_MCLOSE
        beq dl_r
        bra dl_close
dl_rept:
        cmp #2
        bne dl_comment
        lda dflags
        and #DF_ROPEN
        beq +
        inc mdepth
+       lda dflags
        and #DF_RCLOSE
        beq dl_r
        bra dl_close
dl_comment:
        lda dflags
        and #DF_CCLOSE
        beq dl_r
dl_close:
        dec mdepth
        bne dl_r
        lda #0
        sta mdef
dl_r:   rts
dl_cond:
        lda skip
        beq dl_line
        ; .if is skipping: only the .if family counts
        jsr first_dir
        bcs dl_r
        lda dflags
        and #DF_COND
        beq dl_r
        jmp (dhand)
dl_line:
        jsr skip_sp
        lda lbuf,x
        bne +
        rts
+       cmp #';'
        bne +
        rts
+       cmp #'*'
        beq dl_org
        cmp #'+'
        beq dl_anon
        cmp #'-'
        beq dl_anon
        jsr is_start
        bcs statement
        ; a word: an instruction, or a label
        jsr read_ident
        jsr find_mnem
        bcs label
        jmp instr
dl_org:
        inc ix
        jsr skip_sp
        lda lbuf,x
        cmp #'='
        beq +
        jmp syntax
+       inc ix
        jsr expr
        jsr need_end
        jsr acc_fits16
        bcc +
        jmp range
+       lda acc
        sta pc
        lda acc+1
        sta pc+1
        lda #0
        sta pc+2
        rts
dl_anon:
        ; + or - alone: an anonymous label
        ldy lbuf+1,x
        beq +
        cpy #' '
        beq +
        cpy #';'
        beq +
        jmp statement
+       inc ix
        cmp #'+'
        bne dl_minus
        lda nplus
        sta an_i
        lda nplus+1
        sta an_i+1
        lda #ANON_PB
        jsr anon_def
        inc nplus
        bne statement
        inc nplus+1
        bra statement
dl_minus:
        lda nminus
        sta an_i
        lda nminus+1
        sta an_i+1
        lda #ANON_MB
        jsr anon_def
        inc nminus
        bne statement
        inc nminus+1
        ; (falls into statement)

; what comes after any label: an instruction, a directive, a macro call or nothing
statement:
        jsr skip_sp
        lda lbuf,x
        bne +
        rts
+       cmp #';'
        bne +
        rts
+       cmp #'.'
        bne +
        jmp directive
+       cmp #'#'
        bne +
        inc ix
        jsr read_name
        jmp mac_call
+       jsr is_start
        bcc +
        jmp syntax
+       jsr read_ident
        jsr find_mnem
        bcs +
        jmp instr
+       lda #<msg_notins
        ldx #>msg_notins
        jmp fail

; nm = a word that isn't an instruction: a label
label:
        jsr copy_lname
        ldx ix
        lda lbuf,x
        cmp #':'
        bne lb_eq
        lda lbuf+1,x
        cmp #'='
        beq lb_var2
        inx
        stx ix
lb_eq:
        jsr skip_sp
        lda lbuf,x
        cmp #'='
        bne lb_colon
        lda lbuf+1,x
        cmp #'='
        beq lb_addr
        inc ix
        ; name = value
        jsr expr
        jsr need_end
        lda #0
        jmp define_lname
lb_colon:
        cmp #':'
        bne lb_dot
        lda lbuf+1,x
        cmp #'='
        bne lb_addr
lb_var2:
        inc ix
        inc ix
        jsr expr
        jsr need_end
        lda #F_VAR
        jmp define_lname
lb_dot:
        cmp #'.'
        bne lb_addr
        ; .macro, .segment and .var are about the label
        lda ix
        sta lb_ix
        inc ix
        jsr read_name
        ldx #0
-       lda lw,x
        cmp s_macro,x
        bne lb_seg
        inx
        cmp #0
        bne -
        lda #F_MACRO
        jmp mac_def
lb_seg:
        ldx #0
-       lda lw,x
        cmp s_segment,x
        bne lb_var
        inx
        cmp #0
        bne -
        lda #F_MACRO | F_SEG
        jmp mac_def
lb_var:
        ldx #0
-       lda lw,x
        cmp s_var,x
        bne lb_back
        inx
        cmp #0
        bne -
        jsr expr
        jsr need_end
        lda #F_VAR
        jmp define_lname
lb_back:
        lda lb_ix
        sta ix
lb_addr:
        ; an address label: here
        lda pc
        sta acc
        lda pc+1
        sta acc+1
        lda pc+2
        sta acc+2
        lda #0
        sta acc+3
        jsr define_lname
        ; a label that isn't _local starts a new scope for _local ones
        lda lname
        cmp #'_'
        beq lb_stmt
        inc scope_seq
        bne +
        inc scope_seq+1
+       lda scope_seq
        sta local_scope
        lda scope_seq+1
        sta local_scope+1
lb_stmt:
        jmp statement
s_macro:        .null "macro"
s_segment:      .null "segment"
s_var:          .null "var"

copy_lname:
        ldx #0
-       lda nm,x
        sta lname,x
        inx
        cpx nm_len
        bcc -
        beq -
        lda nm_len
        sta lname_len
        rts

; lname = acc, A = flags, in this scope (or the _local one)
define_lname:
        sta dflg
        ldx #0
-       lda lname,x
        sta nm,x
        inx
        cpx lname_len
        bcc -
        beq -
        lda lname_len
        sta nm_len
        jsr def_scope
        jmp define

; nscope for defining nm: the label scope for _local, else the innermost macro call's
def_scope:
        lda nm
        cmp #'_'
        bne +
        lda local_scope
        sta nscope
        lda local_scope+1
        sta nscope+1
        rts
+       ldx sc_depth
        beq +
        lda sc_lo-1,x
        sta nscope
        lda sc_hi-1,x
        sta nscope+1
        rts
+       lda #0
        sta nscope
        sta nscope+1
        rts

; A = ANON_PB or ANON_MB, an_i = which: it's here (pc)
anon_def:
        ldx an_i+1
        cpx #>ANON_MAX
        bcc +
        lda #<msg_anons
        ldx #>msg_anons
        jmp fail
+       jsr anon_at
        ldz #0
        lda [xp],z
        cmp pc
        beq +
        lda #1
        sta changed
+       inz
        lda [xp],z
        cmp pc+1
        beq +
        lda #1
        sta changed
+       lda pc+1
        sta [xp],z
        dez
        lda pc
        sta [xp],z
        rts

; A = ANON_PB or ANON_MB, an_i = which: xp = its address
anon_at:
        sta xp+1
        lda an_i
        asl
        sta xp
        lda an_i+1
        rol
        clc
        adc xp+1
        sta xp+1
        lda #<(SYMS >> 16)
        sta xp+2
        lda #>(SYMS >> 16)
        sta xp+3
        rts

; for the skipping states: the line's first directive (after any label), carry clear:
; dflags, dhand, ix after it. Carry set if there's none.
first_dir:
        jsr skip_sp
        lda lbuf,x
        jsr is_start
        bcs fd_dot
        jsr read_ident
        ldx ix
        lda lbuf,x
        cmp #':'
        bne +
        inc ix
+       jsr skip_sp
        lda lbuf,x
fd_dot:
        cmp #'.'
        bne fd_none
        inc ix
        ldx ix
        lda lbuf,x
        jsr is_start
        bcs fd_none
        jsr read_ident
        jmp find_dir
fd_none:
        sec
        rts

;---------------------------------------------------------------------------------------
; scanning
;---------------------------------------------------------------------------------------
; ix past spaces: X = ix, A = the character there
skip_sp:
        ldx ix
-       lda lbuf,x
        cmp #' '
        bne +
        inx
        bra -
+       stx ix
        rts

; carry clear if the statement has ended (nothing but a comment left)
at_end:
        jsr skip_sp
        cmp #0
        beq +
        cmp #';'
        beq +
        sec
        rts
+       clc
        rts

need_end:
        jsr at_end
        bcs syntax
        rts

; A = a character: carry clear if a name can start with it (keeps A)
is_start:
        cmp #'_'
        beq ++
        pha
        ora #$20
        cmp #'a'
        bcc +
        cmp #'z' + 1
        bcs +
        pla
        clc
        rts
+       pla
        sec
        rts
+       clc
        rts

; carry clear if a digit (keeps A)
is_digit:
        cmp #'0'
        bcc +
        cmp #'9' + 1
        bcs +
        clc
        rts
+       sec
        rts

; carry clear if it can be in a name (keeps A)
is_word:
        jsr is_start
        bcc +
        jsr is_digit
+       rts

; A -> lower case
lower:
        cmp #'A'
        bcc +
        cmp #'Z' + 1
        bcs +
        ora #$20
+       rts

; the name at ix -> nm (as it is), lw (lower case), nm_len
read_ident:
        ldy #0
        ldx ix
ri_loop:
        lda lbuf,x
        jsr is_word
        bcs ri_end
        cpy #63
        bcs ri_long
        sta nm,y
        jsr lower
        sta lw,y
        iny
        inx
        bra ri_loop
ri_end:
        sty nm_len
        stx ix
        lda #0
        sta nm,y
        sta lw,y
        rts
ri_long:
        lda #<msg_long
        ldx #>msg_long
        jmp fail

; a name must be here: read_ident, or a syntax error
read_name:
        ldx ix
        lda lbuf,x
        jsr is_start
        bcs syntax
        jmp read_ident

;---------------------------------------------------------------------------------------
; errors
;---------------------------------------------------------------------------------------
syntax:
        lda #<msg_syntax
        ldx #>msg_syntax
        ; (falls into fail)

; A/X = a message: this line's error. The rest of the line is dropped.
fail:
        jsr note_err
        ldx line_sp
        txs
        jmp as_next

range:
        lda #<msg_range
        ldx #>msg_range
        jmp fail

deep:
        lda #<msg_deep
        ldx #>msg_deep
        jmp fail

; A/X = a message (a % in it is nm): the pass's first error, if it hasn't one. Keeps going.
note_err:
        ldy err
        bne ne_r
        sta err_msg
        stx err_msg+1
        lda cur
        sta err_line
        lda cur+1
        sta err_line+1
        lda ix
        sta err_col
        ldx #0
-       lda nm,x
        sta ename,x
        beq +
        inx
        cpx #63
        bcc -
        lda #0
        sta ename,x
+       inc err
ne_r:   rts

; "Line N: " and the message, in a box; the cursor goes to the place
show_error:
        lda err_line
        ldx err_line+1
        ldy err_col
        jsr API_GOTO
        lda #0
        sta mbi
        lda err_nol
        bne se_msg
        lda #<msg_linen
        ldx #>msg_linen
        jsr mb_str
        clc
        lda err_line
        adc #1
        sta num
        lda err_line+1
        adc #0
        sta num+1
        lda #0
        sta num+2
        jsr mb_dec
        lda #':'
        jsr mb_chr
        lda #' '
        jsr mb_chr
se_msg:
        lda err_msg
        sta wq
        lda err_msg+1
        sta wq+1
        ldy #0
se_loop:
        lda (wq),y
        beq se_show
        cmp #'%'
        bne +
        phy
        lda #<ename
        ldx #>ename
        jsr mb_str
        ply
        bra se_next
+       jsr mb_chr
se_next:
        iny
        bra se_loop
se_show:
        lda #<mbuf
        ldx #>mbuf
        ldy #0
        jmp API_MSGBOX

; message building, in mbuf
mb_chr:
        ldx mbi
        cpx #100
        bcs +
        sta mbuf,x
        inc mbi
        lda #0
        sta mbuf+1,x
+       rts
mb_str:
        sta wp
        stx wp+1
        ldy #0
-       lda (wp),y
        beq +
        phy
        jsr mb_chr
        ply
        iny
        bne -
+       rts
; num (24-bit) in decimal
mb_dec:
        lda #0
        sta dlead
        ldx #0
md_digit:
        lda #'0'
        sta ddig
md_sub:
        sec
        lda num
        sbc pow0,x
        sta dt
        lda num+1
        sbc pow1,x
        sta dt+1
        lda num+2
        sbc pow2,x
        bcc md_put
        sta num+2
        lda dt+1
        sta num+1
        lda dt
        sta num
        inc ddig
        bra md_sub
md_put:
        lda ddig
        cmp #'0'
        bne +
        cpx #5
        beq +
        ldy dlead
        beq md_next
+       inc dlead
        phx
        jsr mb_chr
        plx
md_next:
        inx
        cpx #6
        bne md_digit
        rts
pow0:   .byte <100000, <10000, <1000, <100, <10, <1
pow1:   .byte >100000, >10000, >1000, >100, >10, >1
pow2:   .byte 100000 >> 16, 0, 0, 0, 0, 0
; num (16-bit) as $XXXX
mb_hex4:
        lda #'$'
        jsr mb_chr
        lda num+1
        jsr mb_hex2
        lda num
mb_hex2:
        pha
        lsr
        lsr
        lsr
        lsr
        jsr mb_nib
        pla
        and #15
mb_nib:
        cmp #10
        bcc +
        adc #6                          ; (carry set: +7)
+       adc #'0'
        jmp mb_chr

;---------------------------------------------------------------------------------------
; symbols: hashed chains in attic RAM
;---------------------------------------------------------------------------------------
; sp = the symbol at offset A/X
sp_at:
        sta sp
        stx sp+1
        lda #<(SYMS >> 16)
        sta sp+2
        lda #>(SYMS >> 16)
        sta sp+3
        rts

; nm + nscope -> X
hash:
        lda nscope
        eor nscope+1
        ldy #0
-       cpy nm_len
        beq +
        asl
        adc #0
        eor nm,y
        iny
        bra -
+       tax
        rts

; nm in nscope: carry clear and sp = it, so = its offset. Carry set if there's none.
find:
        jsr hash
        stx hx
        lda htab_lo,x
        sta so
        lda htab_hi,x
        sta so+1
fi_loop:
        lda so
        ora so+1
        beq fi_none
        lda so
        ldx so+1
        jsr sp_at
        ldz #S_SCOPE
        lda [sp],z
        cmp nscope
        bne fi_skip
        inz
        lda [sp],z
        cmp nscope+1
        bne fi_skip
        inz
        lda [sp],z
        cmp nm_len
        bne fi_skip
        ldy #0
-       cpy nm_len
        beq fi_found
        inz
        lda [sp],z
        cmp nm,y
        bne fi_skip
        iny
        bra -
fi_found:
        ldz #0
        clc
        rts
fi_skip:
        ldz #S_NEXT
        lda [sp],z
        tax
        inz
        lda [sp],z
        sta so+1
        stx so
        bra fi_loop
fi_none:
        ldz #0
        sec
        rts

; a new symbol, nm in nscope (after find said there's none): sp = it
add:
        clc
        lda heap
        adc #S_NAME
        sta dt
        lda heap+1
        adc #0
        sta dt+1
        clc
        lda dt
        adc nm_len
        sta dt
        bcc +
        inc dt+1
+       lda dt+1
        cmp #>SYM_END
        bcc +
        lda #<msg_full
        ldx #>msg_full
        jmp fail
+       lda heap
        ldx heap+1
        jsr sp_at
        ldx hx
        ldz #S_NEXT
        lda htab_lo,x
        sta [sp],z
        inz
        lda htab_hi,x
        sta [sp],z
        lda #0
-       inz
        sta [sp],z
        cpz #S_FLAGS
        bne -
        inz
        lda nscope
        sta [sp],z
        inz
        lda nscope+1
        sta [sp],z
        inz
        lda nm_len
        sta [sp],z
        ldy #0
-       cpy nm_len
        beq +
        inz
        lda nm,y
        sta [sp],z
        iny
        bra -
+       ldz #0
        ldx hx
        lda heap
        sta htab_lo,x
        sta so
        lda heap+1
        sta htab_hi,x
        sta so+1
        lda dt
        sta heap
        lda dt+1
        sta heap+1
        rts

; define nm in nscope as acc, with flags dflg
define:
        jsr find
        bcc df_old
        jsr add
        lda #1
        sta changed
        bra df_set
df_old:
        ldz #S_PASS
        lda [sp],z
        cmp pass
        bne df_cmp
        ; already this pass: only for a .var, again
        ldz #S_FLAGS
        lda [sp],z
        and dflg
        and #F_VAR
        bne df_set
        ldz #0
        lda #<msg_dup
        ldx #>msg_dup
        jmp fail
df_cmp:
        lda dflg
        and #F_VAR
        bne df_set
        ldz #S_VAL
        ldx #0
-       lda [sp],z
        cmp acc,x
        beq +
        lda #1
        sta changed
+       inz
        inx
        cpx #4
        bne -
df_set:
        ldz #S_VAL
        ldx #0
-       lda acc,x
        sta [sp],z
        inz
        inx
        cpx #4
        bne -
        lda pass
        sta [sp],z                      ; S_PASS
        inz
        lda dflg
        sta [sp],z                      ; S_FLAGS
        ldz #0
        rts

; sp's value -> acc
sym_val:
        ldz #S_VAL
        ldx #0
-       lda [sp],z
        sta acc,x
        inz
        inx
        cpx #4
        bne -
        ldz #0
        rts

; sp's flags -> A
sym_flags:
        ldz #S_FLAGS
        lda [sp],z
        ldz #0
        rts

; nm as it's used here: carry clear and sp = it. The innermost scope first, out to global.
lookup:
        lda nm
        cmp #'_'
        bne lk_chain
        lda local_scope
        sta nscope
        lda local_scope+1
        sta nscope+1
        jmp find
lk_chain:
        lda sc_depth
        sta lk_d
lk_try:
        ldx lk_d
        beq lk_glob
        lda sc_lo-1,x
        sta nscope
        lda sc_hi-1,x
        sta nscope+1
        jsr find
        bcc lk_r
        dec lk_d
        bra lk_try
lk_glob:
        lda #0
        sta nscope
        sta nscope+1
        jmp find
lk_r:   rts

;---------------------------------------------------------------------------------------
; expressions: 32-bit, signed
;---------------------------------------------------------------------------------------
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
        beq pr_pc
        cmp #'"'
        beq pr_chr
        cmp #$27
        beq pr_chr
        jsr is_digit
        bcc pr_dec
        jsr is_start
        bcc pr_sym
        jmp syntax
pr_pc:
        inc ix
        lda pc
        sta acc
        lda pc+1
        sta acc+1
        lda pc+2
        sta acc+2
        lda #0
        sta acc+3
        rts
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
pr_sym:
        jsr read_ident
        jsr lookup
        bcs unknown
        jsr sym_flags
        and #F_MACRO
        beq +
        lda #<msg_ismac
        ldx #>msg_ismac
        jmp fail
+       jmp sym_val
; a name that isn't defined (yet): 0 for now
unknown:
        lda #<msg_undef
        ldx #>msg_undef
unknown_msg:
        jsr note_err
        lda #1
        sta ex_unk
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

; + or - runs at ix, then an end: an anonymous label. Carry clear and acc = it; carry set if
; it isn't one (a sign).
anon_ref:
        sta qch
        ldx ix
        ldy #0
-       lda lbuf,x
        cmp qch
        bne +
        inx
        iny
        bra -
+       cmp #0
        beq ar_yes
        cmp #' '
        beq ar_yes
        cmp #','
        beq ar_yes
        cmp #')'
        beq ar_yes
        cmp #']'
        beq ar_yes
        cmp #';'
        beq ar_yes
        sec
        rts
ar_yes:
        stx ix
        sty an_n
        lda qch
        cmp #'+'
        beq ar_fwd
        ; back: the n-th "-" before here
        sec
        lda nminus
        sbc an_n
        sta an_i
        lda nminus+1
        sbc #0
        sta an_i+1
        bcc ar_none
        lda #ANON_MB
        bra ar_read
ar_fwd:
        ; on: the n-th "+" after here, from the last pass
        clc
        lda nplus
        adc an_n
        sta an_i
        lda nplus+1
        adc #0
        sta an_i+1
        lda an_i
        bne +
        dec an_i+1
+       dec an_i
        lda an_i+1
        cmp pplus+1
        bne +
        lda an_i
        cmp pplus
+       bcs ar_none
        lda #ANON_PB
ar_read:
        jsr anon_at
        jsr acc_clear
        ldz #0
        lda [xp],z
        sta acc
        inz
        lda [xp],z
        sta acc+1
        ldz #0
        clc
        rts
ar_none:
        lda #'+'
        sta nm
        lda #0
        sta nm+1
        lda #<msg_noanon
        ldx #>msg_noanon
        jsr unknown_msg
        clc
        rts

; A = an ASCII character -> in the encoding
; (keeps X)
encode:
        ldy enc
        beq enc_r
        cmp #$40
        bcc enc_r
        cmp #$60
        bcs +
        sbc #$3F                        ; (carry clear: - $40)
        rts
+       cmp #$80
        bcs enc_r
        sbc #$1F                        ; (carry clear: - $20)
enc_r:  rts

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

;---------------------------------------------------------------------------------------
; output
;---------------------------------------------------------------------------------------
; A -> the program at pc (unless in a .virtual). Keeps X and Y.
emit:
        sta eb
        phx
        lda pc+2
        beq +
        lda #<msg_past
        ldx #>msg_past
        jmp fail
+       lda virt
        bne em_pc
        ; where it goes: pc - ldelta
        sec
        lda pc
        sbc ldelta
        sta ap
        lda pc+1
        sbc ldelta+1
        sta ap+1
        lda #<(IMG >> 16)
        sta ap+2
        lda #>(IMG >> 16)
        sta ap+3
        ldz #0
        lda eb
        sta [ap],z
        ; the lowest and highest
        lda out_any
        bne +
        inc out_any
        lda ap
        sta out_lo
        sta out_hi
        lda ap+1
        sta out_lo+1
        sta out_hi+1
        lda #0
        sta out_hi+2
        bra em_hi
+       lda ap+1
        cmp out_lo+1
        bne +
        lda ap
        cmp out_lo
+       bcs em_hi
        lda ap
        sta out_lo
        lda ap+1
        sta out_lo+1
em_hi:
        ; out_hi = the highest + 1
        lda out_hi+2
        bne em_pc
        lda ap+1
        cmp out_hi+1
        bne +
        lda ap
        cmp out_hi
+       bcc em_pc
        clc
        lda ap
        adc #1
        sta out_hi
        lda ap+1
        adc #0
        sta out_hi+1
        lda #0
        adc #0
        sta out_hi+2
em_pc:
        plx
        inc pc
        bne +
        inc pc+1
        bne +
        inc pc+2
+       rts

; pc + A/X, writing nothing (a gap)
gap:
        clc
        adc pc
        sta pc
        txa
        adc pc+1
        sta pc+1
        bcc +
        inc pc+2
+       rts

; acc's low dsz bytes -> the program
emit_acc:
        ldx #0
-       lda acc,x
        jsr emit
        inx
        cpx dsz
        bne -
        rts

;---------------------------------------------------------------------------------------
; instructions
;---------------------------------------------------------------------------------------
        .include "plugins/asm_ops.inc"

; lw (nm_len 3) an instruction: carry clear, mi = which
find_mnem:
        lda nm_len
        cmp #3
        bne fm_no
        lda #<op_names
        sta wp
        lda #>op_names
        sta wp+1
        ldx #0
fm_loop:
        ldy #0
        lda (wp),y
        cmp lw
        bne fm_next
        iny
        lda (wp),y
        cmp lw+1
        bne fm_next
        iny
        lda (wp),y
        cmp lw+2
        bne fm_next
        stx mi
        clc
        rts
fm_next:
        clc
        lda wp
        adc #4
        sta wp
        bcc +
        inc wp+1
+       inx
        cpx #OP_COUNT
        bne fm_loop
fm_no:  sec
        rts

; A = a mode: carry clear if instruction mi has it, with fop and fpre
form:
        sta fmode
        ldx mi
        lda op_nforms,x
        sta fn
        txa
        asl
        tax
        lda op_start,x
        sta wq
        lda op_start+1,x
        sta wq+1
        ldy #0
fo_loop:
        lda fn
        beq fo_no
        lda (wq),y
        and #31
        cmp fmode
        beq fo_yes
        iny
        iny
        dec fn
        bra fo_loop
fo_yes:
        lda (wq),y
        lsr
        lsr
        lsr
        lsr
        lsr
        sta fpre
        iny
        lda (wq),y
        sta fop
        clc
        rts
fo_no:  sec
        rts

; the instruction: fpre's prefix, fop + bitn, then A (0-2) bytes of val
put_ins:
        sta ob
        lda fpre
        beq pi_op
        cmp #1
        beq pi_ea
        lda #$42
        jsr emit
        lda #$42
        jsr emit
        lda fpre
        cmp #3
        bne pi_op
pi_ea:  lda #$EA
        jsr emit
pi_op:  lda fop
        clc
        adc bitn
        jsr emit
        lda ob
        beq pi_r
        lda val
        jsr emit
        lda ob
        cmp #2
        bne pi_r
        lda val+1
        jsr emit
pi_r:   rts

; acc -> val, with ex_unk -> vunk
take_val:
        ldx #3
-       lda acc,x
        sta val,x
        dex
        bpl -
        lda ex_unk
        sta vunk
        rts

nomode:
        ; "lda" isn't in nm any more: put the mnemonic back for the message
        ; wp = op_names + mi * 4 (more than a byte's worth)
        lda mi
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
        ldy #0
-       lda (wp),y
        sta nm,y
        iny
        cpy #4
        bne -
        lda #<msg_mode
        ldx #>msg_mode
        jmp fail

; mi at ix: its operand, and the bytes
instr:
        lda #0
        sta bitn
        sta force
        ; rmb, smb, bbr and bbs: the bit first
        lda lw
        cmp #'b'
        bne +
        lda lw+1
        cmp #'b'
        bne in_mode
        beq in_bit
+       cmp #'r'
        beq +
        cmp #'s'
        bne in_mode
+       lda lw+1
        cmp #'m'
        bne in_mode
in_bit:
        jsr expr
        lda acc+1
        ora acc+2
        ora acc+3
        bne +
        lda acc
        cmp #8
        bcc ++
+       jmp range
+       asl
        asl
        asl
        asl
        sta bitn
        jsr skip_sp
        cmp #','
        beq +
        jmp syntax
+       inc ix
        lda #0
        sta ex_unk
in_mode:
        jsr skip_sp
        cmp #'@'
        bne in_op
        lda lbuf+1,x
        jsr lower
        cmp #'w'
        beq +
        cmp #'b'
        beq +
        jmp syntax
+       sta force
        inc ix
        inc ix
in_op:
        jsr at_end
        bcs in_some
        ; none
        lda #0
        jsr form
        bcc +
        jmp nomode
+       lda #0
        jmp put_ins
in_some:
        lda lbuf,x
        cmp #'#'
        bne +
        jmp in_imm
+       cmp #'['
        bne +
        jmp in_flat
+       cmp #'('
        bne +
        jmp in_ind
+       jsr lower
        cmp #'a'
        beq in_reg
        cmp #'q'
        bne in_plain
in_reg:
        ; a or q on its own: the accumulator
        sta regc
        ldy lbuf+1,x
        beq +
        cpy #' '
        beq +
        cpy #';'
        bne in_plain
+       inc ix
        jsr need_end
        lda regc
        cmp #'q'
        beq +
        lda #0
        jsr form
        bcs in_nomode
        lda #0
        jmp put_ins
+       lda #19
        jsr form
        bcs in_nomode
        lda #0
        jmp put_ins
in_nomode:
        jmp nomode

; an address, maybe with ,x or ,y; or a branch's target
in_plain:
        jsr expr
        jsr take_val
        jsr skip_sp
        cmp #','
        bne in_none
        ; bbr/bbs: zp, then the target
        lda #18
        jsr form
        bcs in_xy
        jmp in_bbr
in_xy:
        inc ix
        jsr skip_sp
        jsr lower
        cmp #'x'
        beq +
        cmp #'y'
        beq ++
        jmp syntax
+       inc ix
        jsr need_end
        lda #4
        ldx #7
        jmp zp_abs
+       inc ix
        jsr need_end
        lda #5
        ldx #8
        jmp zp_abs
in_none:
        jsr need_end
        ; a branch?
        lda #16
        jsr form
        bcc in_branch
        lda #17
        jsr form
        bcc in_branch
        lda #3
        ldx #6
        jmp zp_abs

; the target in val: short if it reaches, else long, if there's a long one
in_branch:
        ; off = val - (pc + 2)
        clc
        lda pc
        adc #2
        sta off
        lda pc+1
        adc #0
        sta off+1
        lda pc+2
        adc #0
        sta off+2
        sec
        lda val
        sbc off
        sta off
        lda val+1
        sbc off+1
        sta off+1
        lda val+2
        sbc off+2
        sta off+2
        lda val+3
        sbc #0
        sta off+3
        lda vunk
        bne br_short
        ; -128 to 127?
        lda off
        bmi +
        lda off+1
        ora off+2
        ora off+3
        beq br_short
        bra br_long
+       lda off+1
        and off+2
        and off+3
        cmp #$FF
        bne br_long
br_short:
        lda #16
        jsr form
        bcs br_long
        lda off
        sta val
        lda #1
        jmp put_ins
br_long:
        lda #17
        jsr form
        bcs br_far
        lda off
        sta val
        lda off+1
        sta val+1
        lda #2
        jmp put_ins
br_far:
        lda #<msg_far
        ldx #>msg_far
        jmp fail

; bbr/bbs n,zp,target: val = zp
in_bbr:
        inc ix
        jsr val_fits8
        bcc +
        jmp range
+       lda val
        sta bb_zp
        jsr expr
        jsr need_end
        ; off = target - (pc + 3)
        clc
        lda pc
        adc #3
        sta off
        lda pc+1
        adc #0
        sta off+1
        sec
        lda acc
        sbc off
        sta val
        lda acc+1
        sbc off+1
        sta off+1
        lda ex_unk
        bne bb_put
        ; -128 to 127
        lda val
        bmi bb_neg
        lda off+1
        beq bb_put
        jmp br_far
bb_neg: lda off+1
        cmp #$FF
        beq bb_put
        jmp br_far
bb_put: lda fop
        clc
        adc bitn
        jsr emit
        lda bb_zp
        jsr emit
        lda val
        jmp emit

; #value
in_imm:
        inc ix
        jsr expr
        jsr need_end
        jsr take_val
        lda #1
        jsr form
        bcs im_word
        jsr acc_fits_s8
        bcs im_word8
        lda #1
        jmp put_ins
im_word8:
        ; too big for a byte: is there a word form?
        lda #2
        jsr form
        bcc im_w
        jmp range
im_word:
        lda #2
        jsr form
        bcc +
        jmp nomode
+       jsr acc_fits_s16
        bcc im_w
        jmp range
im_w:   lda #2
        jmp put_ins

; [zp],z
in_flat:
        inc ix
        jsr expr
        jsr take_val
        jsr skip_sp
        cmp #']'
        bne in_syn
        inc ix
        jsr skip_sp
        cmp #','
        bne in_syn
        inc ix
        jsr skip_sp
        jsr lower
        cmp #'z'
        bne in_syn
        inc ix
        jsr need_end
        lda #15
        jmp zp_only
in_syn: jmp syntax

; (...): an indirect mode, or just an expression in brackets
in_ind:
        lda ix
        sta ind_ix
        inc ix
        jsr expr
        jsr take_val
        jsr skip_sp
        cmp #','
        beq id_comma
        cmp #')'
        bne id_plain
        inc ix
        jsr skip_sp
        cmp #','
        beq id_after
        jsr at_end
        bcs id_plain
        ; (addr): only jmp and jsr have it; (zp) on its own isn't a mode, as in 64tass
        lda #9
        jsr form
        bcc +
        jmp nomode
+
        jsr val_fits16
        bcc +
        jmp range
+       lda #2
        jmp put_ins
id_after:
        ; (zp),y or (zp),z - or (expression),x
        lda lbuf+1,x
        jsr lower
        cmp #'y'
        beq +
        cmp #'z'
        bne id_plain
        inc ix
        inc ix
        jsr need_end
        lda #12
        jmp zp_only
+       inc ix
        inc ix
        jsr need_end
        lda #11
        jmp zp_only
id_comma:
        inc ix
        jsr skip_sp
        jsr lower
        cmp #'x'
        beq id_x
        cmp #'s'
        bne in_syn
        ; (zp,s),y
        inc ix
        jsr skip_sp
        cmp #')'
        bne in_syn
        inc ix
        jsr skip_sp
        cmp #','
        bne in_syn
        inc ix
        jsr skip_sp
        jsr lower
        cmp #'y'
        bne in_syn
        inc ix
        jsr need_end
        lda #13
        jmp zp_only
id_x:
        inc ix
        jsr skip_sp
        cmp #')'
        bne in_syn
        inc ix
        jsr need_end
        lda #10
        ldx #14
        jmp zp_abs
id_plain:
        ; not an indirect mode: the brackets were part of the expression
        lda ind_ix
        sta ix
        lda #0
        sta ex_unk
        jmp in_plain

; carry clear if val is 0-$FFFF (or not known yet)
val_fits16:
        lda vunk
        bne +
        lda val+2
        ora val+3
        bne ++
+       clc
        rts
+       sec
        rts
val_fits8:
        lda vunk
        bne +
        lda val+1
        ora val+2
        ora val+3
        bne ++
+       clc
        rts
+       sec
        rts

; A = a zero page mode: the instruction with val
zp_only:
        jsr form
        bcc +
        jmp nomode
+       jsr val_fits8
        bcc +
        jmp range
+       lda #1
        jmp put_ins

; A = the zero page mode, X = the absolute one: zero page if val fits in it (and is known),
; or @b says so; absolute otherwise, or if @w says so
zp_abs:
        sta mz
        stx ma
        lda force
        cmp #'w'
        beq za_abs
        cmp #'b'
        beq za_zp
        lda vunk
        bne za_try_abs
        jsr val_fits8
        bcs za_try_abs
        lda mz
        jsr form
        bcc za_put_zp
za_try_abs:
        lda ma
        jsr form
        bcc za_put_abs
za_zp:
        lda mz
        jsr form
        bcc za_put_zp
        jmp nomode
za_abs:
        lda ma
        jsr form
        bcc za_put_abs
        jmp nomode
za_put_zp:
        jsr val_fits8
        bcc +
        jmp range
+       lda #1
        jmp put_ins
za_put_abs:
        jsr val_fits16
        bcc +
        jmp range
+       lda #2
        jmp put_ins

;---------------------------------------------------------------------------------------
; directives
;---------------------------------------------------------------------------------------
DIR     .macro name, flags, handler
        .null \name
        .byte \flags
        .word \handler
        .endmacro
dirs:
        #DIR "byte", 0, d_byte
        #DIR "text", 0, d_byte
        #DIR "char", 0, d_char
        #DIR "null", 0, d_null
        #DIR "word", 0, d_word
        #DIR "addr", 0, d_word
        #DIR "rta", 0, d_rta
        #DIR "long", 0, d_long
        #DIR "dword", 0, d_dword
        #DIR "fill", 0, d_fill
        #DIR "align", 0, d_align
        #DIR "if", DF_COND, d_if
        #DIR "ifne", DF_COND, d_if
        #DIR "ifeq", DF_COND, d_ifeq
        #DIR "ifpl", DF_COND, d_ifpl
        #DIR "ifmi", DF_COND, d_ifmi
        #DIR "elsif", DF_COND, d_elsif
        #DIR "else", DF_COND, d_else
        #DIR "endif", DF_COND, d_endif
        #DIR "fi", DF_COND, d_endif
        #DIR "macro", DF_MOPEN, d_noname
        #DIR "segment", DF_MOPEN, d_noname
        #DIR "endm", DF_MCLOSE, d_endm
        #DIR "endmacro", DF_MCLOSE, d_endm
        #DIR "endsegment", DF_MCLOSE, d_endm
        #DIR "rept", DF_ROPEN, d_rept
        #DIR "endrept", DF_RCLOSE, d_endrept
        #DIR "next", DF_RCLOSE, d_endrept
        #DIR "comment", 0, d_comment
        #DIR "endc", DF_CCLOSE, d_ignore
        #DIR "endcomment", DF_CCLOSE, d_ignore
        #DIR "virtual", 0, d_virtual
        #DIR "endv", 0, d_endv
        #DIR "endvirtual", 0, d_endv
        #DIR "logical", 0, d_logical
        #DIR "here", 0, d_here
        #DIR "endlogical", 0, d_here
        #DIR "cerror", 0, d_cerror
        #DIR "error", 0, d_error
        #DIR "cwarn", 0, d_ignore
        #DIR "warn", 0, d_ignore
        #DIR "cpu", 0, d_ignore
        #DIR "enc", 0, d_enc
        #DIR "end", 0, d_end
        #DIR "var", 0, d_noname
        #DIR "as", 0, d_ignore
        #DIR "al", 0, d_ignore
        #DIR "xs", 0, d_ignore
        #DIR "xl", 0, d_ignore
        #DIR "autsiz", 0, d_ignore
        #DIR "mansiz", 0, d_ignore
        .byte 0

; lw = a directive's name: carry clear, dflags and dhand. Carry set if it isn't one.
find_dir:
        lda #<dirs
        sta wq
        lda #>dirs
        sta wq+1
fdr_loop:
        ldy #0
        lda (wq),y
        beq fdr_no
-       lda (wq),y
        cmp lw,y
        bne fdr_skip
        cmp #0
        beq fdr_yes
        iny
        bra -
fdr_skip:
        ; past the name, its flags and its handler
-       lda (wq),y
        beq +
        iny
        bra -
+       tya
        clc
        adc #4
        adc wq
        sta wq
        bcc fdr_loop
        inc wq+1
        bra fdr_loop
fdr_yes:
        iny
        lda (wq),y
        sta dflags
        iny
        lda (wq),y
        sta dhand
        iny
        lda (wq),y
        sta dhand+1
        clc
        rts
fdr_no: sec
        rts

; "." at ix: a directive, or a macro called with a dot
directive:
        inc ix
        jsr read_name
        jsr find_dir
        bcs +
        jmp (dhand)
+       ; a macro?
        jsr lookup
        bcs +
        jsr sym_flags
        and #F_MACRO
        beq +
        jmp mac_called
+       lda #<msg_nodir
        ldx #>msg_nodir
        jmp fail

d_ignore:
        rts
d_end:
        lda #1
        sta ended
        rts
d_noname:
        lda #<msg_noname
        ldx #>msg_noname
        jmp fail

d_byte: lda #1
        ldx #0
        bra data
d_char: lda #1
        ldx #1
        bra data
d_null: jsr d_byte
        lda #0
        jmp emit
d_word: lda #2
        ldx #0
        bra data
d_rta:  lda #2
        ldx #2
        bra data
d_long: lda #3
        ldx #0
        bra data
d_dword:
        lda #4
        ldx #0
; A = bytes per item, X = 0 unsigned, 1 signed, 2 minus one (.rta)
data:
        sta dsz
        stx dkind
        jsr at_end
        bcs da_item
        jmp syntax
da_item:
        lda #0
        sta ex_unk
        jsr skip_sp
        cmp #'?'
        bne da_str
        inc ix
        lda dsz
        ldx #0
        jsr gap
        bra da_next
da_str:
        cmp #'"'
        beq +
        cmp #$27
        bne da_val
+       jsr try_string
        bcc da_next
da_val:
        jsr expr
        lda dkind
        cmp #2
        bne da_range
        ; .rta: the address - 1
        lda acc
        bne da_lo
        lda acc+1
        bne da_mid
        dec acc+2
da_mid: dec acc+1
da_lo:  dec acc
da_range:
        jsr data_range
        jsr emit_acc
da_next:
        jsr skip_sp
        cmp #','
        bne +
        inc ix
        bra da_item
+       jmp need_end

; acc fits in dsz bytes (signed for .char)?
data_range:
        lda ex_unk
        bne dr_ok
        lda dsz
        cmp #4
        beq dr_ok
        cmp #3
        bne +
        lda acc+3
        bne dr_bad
        rts
+       cmp #2
        bne +
        jsr acc_fits16
        bcs dr_bad
        rts
+       lda dkind
        cmp #1
        beq dr_char
        jsr acc_fits8
        bcs dr_bad
dr_ok:  rts
dr_char:
        ; -128 to 127
        lda acc
        bmi +
        lda acc+1
        ora acc+2
        ora acc+3
        bne dr_bad
        rts
+       lda acc+1
        and acc+2
        and acc+3
        cmp #$FF
        bne dr_bad
        rts
dr_bad: jmp range

; a quote at ix: if it's a string on its own (the item ends after it), its characters ->
; the program, carry clear. Carry set if it's a character in an expression.
try_string:
        sta qch
        ldx ix
        inx
-       lda lbuf,x
        bne +
        lda #<msg_quote
        ldx #>msg_quote
        jmp fail
+       cmp qch
        beq +
        inx
        bra -
+       inx
        stx ts_end
        ; what comes after it?
-       lda lbuf,x
        cmp #' '
        bne +
        inx
        bra -
+       cmp #','
        beq ts_yes
        cmp #';'
        beq ts_yes
        cmp #0
        beq ts_yes
        sec
        rts
ts_yes:
        ldx ix
        inx
ts_loop:
        lda lbuf,x
        cmp qch
        beq ts_done
        phx
        jsr encode
        jsr acc_clear_keep
        sta acc
        jsr emit_acc
        plx
        inx
        bra ts_loop
ts_done:
        lda ts_end
        sta ix
        clc
        rts
; acc = 0, keeping A
acc_clear_keep:
        pha
        jsr acc_clear
        pla
        rts

d_fill:
        jsr expr
        jsr acc_fits16
        bcc +
        jmp range
+       lda acc
        sta fill_n
        lda acc+1
        sta fill_n+1
        jsr skip_sp
        cmp #','
        beq fl_val
        jsr need_end
        lda fill_n
        ldx fill_n+1
        jmp gap
fl_val:
        inc ix
        lda #0
        sta ex_unk
        jsr expr
        jsr need_end
        lda #1
        sta dsz
        lda #0
        sta dkind
        jsr data_range
fill_loop:
        lda fill_n
        ora fill_n+1
        beq fl_r
        lda acc
        jsr emit
        lda fill_n
        bne fl_lo
        dec fill_n+1
fl_lo:  dec fill_n
        bra fill_loop
fl_r:   rts

d_align:
        jsr expr
        jsr acc_fits16
        bcs +
        jsr acc_zero
        bne ++
+       jmp range
+       ; pad = (n - pc % n) % n
        ldx #3
-       lda acc,x
        sta lhs,x
        dex
        bpl -
        lda pc
        sta lhs
        lda pc+1
        sta lhs+1
        lda #0
        sta lhs+2
        sta lhs+3
        lda acc
        sta fill_n
        lda acc+1
        sta fill_n+1
        jsr divide
        sec
        lda fill_n
        sbc rem
        sta fill_n
        lda fill_n+1
        sbc rem+1
        sta fill_n+1
        lda rem
        ora rem+1
        bne +
        sta fill_n
        sta fill_n+1
+       jsr skip_sp
        cmp #','
        beq fl_val
        jsr need_end
        lda fill_n
        ldx fill_n+1
        jmp gap

d_enc:
        jsr skip_sp
        cmp #'"'
        bne +
        inc ix
+       jsr read_name
        ldx ix
        lda lbuf,x
        cmp #'"'
        bne +
        inc ix
+       jsr need_end
        ldx #0
-       lda lw,x
        cmp s_none,x
        bne en_screen
        inx
        cmp #0
        bne -
        lda #0
        sta enc
        rts
en_screen:
        ldx #0
-       lda lw,x
        cmp s_screen,x
        bne +
        inx
        cmp #0
        bne -
        lda #1
        sta enc
        rts
+       lda #<msg_enc
        ldx #>msg_enc
        jmp fail
s_none:         .null "none"
s_screen:       .null "screen"

d_cerror:
        jsr expr
        jsr acc_zero
        bne +
        rts
+       lda ex_unk
        beq +
        rts
+       jsr skip_sp
        cmp #','
        beq +
        lda #<msg_user
        ldx #>msg_user
        jmp fail
+       inc ix
d_error:
        ; the message, a string
        jsr skip_sp
        cmp #'"'
        beq +
        cmp #$27
        beq +
        lda #<msg_user
        ldx #>msg_user
        jmp fail
+       sta qch
        ldy #0
        ldx ix
        inx
-       lda lbuf,x
        beq +
        cmp qch
        beq +
        sta nm,y
        inx
        iny
        cpy #60
        bcc -
+       lda #0
        sta nm,y
        lda #<msg_pct
        ldx #>msg_pct
        jmp fail

; .if and the rest
d_if:   lda #0
        bra cond_push
d_ifeq: lda #1
        bra cond_push
d_ifpl: lda #2
        bra cond_push
d_ifmi: lda #3
cond_push:
        sta ckind
        ldx cdepth
        cpx #CD_MAX
        bcc +
        jmp deep
+       lda cur
        sta cl_lo,x
        lda cur+1
        sta cl_hi,x
        lda skip
        beq +
        lda #2                          ; inside a skipped part: all of it is skipped
        sta cst,x
        inc cdepth
        rts
+       jsr cond_eval
        ldx cdepth
        sta cst,x
        inc cdepth
        jmp set_skip

; the condition at ix, ckind: A = 0 if true, 1 if not
cond_eval:
        jsr expr
        jsr need_end
        lda ckind
        beq ce_ne
        cmp #1
        beq ce_eq
        cmp #2
        beq ce_pl
        ; mi: true if negative
        lda acc+3
        bmi ce_true
        bra ce_false
ce_pl:  lda acc+3
        bpl ce_true
        bra ce_false
ce_ne:  jsr acc_zero
        bne ce_true
        bra ce_false
ce_eq:  jsr acc_zero
        beq ce_true
ce_false:
        lda #1
        rts
ce_true:
        lda #0
        rts

set_skip:
        lda #0
        ldx cdepth
        beq +
        lda cst-1,x
+       sta skip
        rts

d_elsif:
        ldx cdepth
        bne +
        jmp no_if
+       lda cst-1,x
        beq cd_done                     ; (it was true: all the rest is skipped)
        cmp #1
        bne cd_r
        ; still looking
        lda #0
        sta ckind
        jsr cond_eval
        ldx cdepth
        sta cst-1,x
        jmp set_skip
cd_done:
        lda #2
        sta cst-1,x
        jmp set_skip
cd_r:   rts

d_else:
        ldx cdepth
        bne +
        jmp no_if
+       lda cst-1,x
        beq cd_done
        cmp #1
        bne cd_r
        lda #0
        sta cst-1,x
        jmp set_skip

d_endif:
        ldx cdepth
        bne +
        jmp no_if
+       dec cdepth
        jmp set_skip
no_if:
        lda #<msg_noif
        ldx #>msg_noif
        jmp fail

d_comment:
        lda #3
        bra skip_block
; A = 1 macro, 2 rept, 3 comment: the lines up to its end are skipped
skip_block:
        sta mkind
        lda #1
        sta mdef
        sta mdepth
        lda cur
        sta mline
        lda cur+1
        sta mline+1
        rts

d_virtual:
        ldx vdepth
        cpx #VS_MAX
        bcc +
        jmp deep
+       lda #1
        sta vk,x
        lda pc
        sta vs_a,x
        lda pc+1
        sta vs_b,x
        lda pc+2
        sta vs_c,x
        lda virt
        sta vs_v,x
        inc vdepth
        lda #1
        sta virt
        jsr at_end
        bcs +
        rts
+       jsr expr
        jsr need_end
        jsr acc_fits16
        bcc +
        jmp range
+       lda acc
        sta pc
        lda acc+1
        sta pc+1
        lda #0
        sta pc+2
        rts
d_endv:
        ldx vdepth
        beq vs_bad
        lda vk-1,x
        cmp #1
        bne vs_bad
        dec vdepth
        dex
        lda vs_a,x
        sta pc
        lda vs_b,x
        sta pc+1
        lda vs_c,x
        sta pc+2
        lda vs_v,x
        sta virt
        rts
vs_bad: lda #<msg_nov
        ldx #>msg_nov
        jmp fail
d_logical:
        ldx vdepth
        cpx #VS_MAX
        bcc +
        jmp deep
+       lda #2
        sta vk,x
        lda ldelta
        sta vs_a,x
        lda ldelta+1
        sta vs_b,x
        inc vdepth
        jsr expr
        jsr need_end
        jsr acc_fits16
        bcc +
        jmp range
+       ; opc = pc - ldelta; ldelta = new - opc; pc = new
        sec
        lda pc
        sbc ldelta
        sta dt
        lda pc+1
        sbc ldelta+1
        sta dt+1
        sec
        lda acc
        sbc dt
        sta ldelta
        lda acc+1
        sbc dt+1
        sta ldelta+1
        lda acc
        sta pc
        lda acc+1
        sta pc+1
        rts
d_here:
        ldx vdepth
        beq vs_bad
        lda vk-1,x
        cmp #2
        bne vs_bad
        dec vdepth
        dex
        ; pc = pc - ldelta + the old ldelta
        sec
        lda pc
        sbc ldelta
        sta dt
        lda pc+1
        sbc ldelta+1
        sta dt+1
        lda vs_a,x
        sta ldelta
        lda vs_b,x
        sta ldelta+1
        clc
        lda dt
        adc ldelta
        sta pc
        lda dt+1
        adc ldelta+1
        sta pc+1
        rts

;---------------------------------------------------------------------------------------
; macros and .rept
;---------------------------------------------------------------------------------------
; lname .macro / .segment: A = its flags. The body is skipped until it's called.
mac_def:
        pha
        lda cur
        sta acc
        lda cur+1
        sta acc+1
        lda #0
        sta acc+2
        sta acc+3
        pla
        jsr define_lname
        lda #1
        jmp skip_block

; #name / .name: call it
mac_call:
        jsr lookup
        bcc +
        lda #<msg_nomac
        ldx #>msg_nomac
        jmp fail
+       jsr sym_flags
        and #F_MACRO
        bne mac_called
        lda #<msg_notmac
        ldx #>msg_notmac
        jmp fail
mac_called:
        jsr sym_flags
        sta mflags
        jsr sym_val
        lda acc
        sta mdl
        lda acc+1
        sta mdl+1
        lda fdepth
        cmp #FR_MAX
        bcc +
        jmp deep
+       jsr call_args
        ; the parameters' names and defaults, from the .macro line
        lda mdl
        ldx mdl+1
        jsr fetch
        jsr build_frame
        ldx fdepth
        lda #1
        sta fr_type,x
        lda mflags
        and #F_SEG
        beq +
        inc fr_type,x                   ; (2: a .segment)
+       lda ln
        sta fr_ret_lo,x
        lda ln+1
        sta fr_ret_hi,x
        lda local_scope
        sta fr_loc_lo,x
        lda local_scope+1
        sta fr_loc_hi,x
        inc fdepth
        lda fr_type,x
        cmp #1
        bne mc_body
        ; a macro's labels are its own
        inc scope_seq
        bne +
        inc scope_seq+1
+       ldx sc_depth
        lda scope_seq
        sta sc_lo,x
        sta local_scope
        lda scope_seq+1
        sta sc_hi,x
        sta local_scope+1
        inc sc_depth
mc_body:
        ; the body: the line after the .macro
        clc
        lda mdl
        adc #1
        sta ln
        lda mdl+1
        adc #0
        sta ln+1
        rts

; the arguments at ix -> cargs, each 0-terminated: cn of them
call_args:
        lda #0
        sta cn
        sta cpos
        jsr at_end
        bcs ca_arg
        rts
ca_arg:
        jsr skip_sp
        lda cpos
        sta cstart
        lda #0
        sta cdep
        sta cq
ca_ch:
        ldx ix
        lda lbuf,x
        beq ca_end
        ldy cq
        bne ca_inq
        cmp #';'
        beq ca_end
        cmp #','
        bne +
        ldy cdep
        beq ca_end
+       cmp #'('
        beq ca_open
        cmp #'['
        beq ca_open
        cmp #')'
        beq ca_close
        cmp #']'
        beq ca_close
        cmp #'"'
        beq ca_q
        cmp #$27
        bne ca_put
ca_q:   sta cq
        bra ca_put
ca_open:
        inc cdep
        bra ca_put
ca_close:
        dec cdep
        bra ca_put
ca_inq:
        cmp cq
        bne ca_put
        ldy #0
        sty cq
ca_put:
        ldy cpos
        cpy #250
        bcc +
        lda #<msg_args
        ldx #>msg_args
        jmp fail
+       sta cargs,y
        inc cpos
        inc ix
        bra ca_ch
ca_end:
        ; without the spaces after it
-       ldy cpos
        cpy cstart
        beq +
        lda cargs-1,y
        cmp #' '
        bne +
        dec cpos
        bra -
+       ldy cpos
        lda #0
        sta cargs,y
        inc cpos
        inc cn
        ldx ix
        lda lbuf,x
        cmp #','
        bne +
        inc ix
        jmp ca_arg
+       rts

; the frame fdepth's arguments: the .macro line in raw gives the names and defaults, cargs
; the values
build_frame:
        lda fdepth
        sta mf
        jsr frame_buf
        lda #0
        sta fpos
        sta bk
        ; past the label and the directive
        ldx #0
-       lda raw,x
        cmp #'.'
        beq +
        cmp #0
        beq bf_extra
        inx
        bra -
+       inx
-       lda raw,x
        jsr is_word
        bcs bf_param
        inx
        bra -
bf_param:
        ; the next parameter: its name
-       lda raw,x
        cmp #' '
        bne +
        inx
        bra -
+       cmp #0
        beq bf_extra
        cmp #';'
        beq bf_extra
        jsr is_start
        bcc +
        jmp syntax
+
-       lda raw,x
        jsr is_word
        bcs +
        jsr bf_put
        inx
        bra -
+       lda #0
        jsr bf_put
        ; its value: the argument, or the default
-       lda raw,x
        cmp #' '
        bne +
        inx
        bra -
+       ldy #0
        sty bf_def
        cmp #'='
        bne +
        inx
        inc bf_def
+       lda bk
        cmp cn
        bcs bf_default
        jsr bf_carg
        jsr bf_skipdef
        bra bf_after
bf_default:
        lda bf_def
        beq +
        jsr bf_copydef
+       lda #0
        jsr bf_put
bf_after:
        inc bk
-       lda raw,x
        cmp #' '
        bne +
        inx
        bra -
+       cmp #','
        bne bf_extra
        inx
        bra bf_param
bf_extra:
        ; arguments past the named ones: \n only
-       lda bk
        cmp cn
        bcs +
        lda #0
        jsr bf_put
        jsr bf_carg
        inc bk
        bra -
+       ldx mf
        lda bk
        sta fr_nargs,x
        rts
; argument bk -> the frame, with its 0
bf_carg:
        phx
        ldy #0
        lda bk
        sta ak
-       lda ak
        beq bc_copy
-       lda cargs,y
        iny
        cmp #0
        bne -
        dec ak
        bra --
bc_copy:
        lda cargs,y
        jsr bf_put
        iny
        cmp #0
        bne bc_copy
        plx
        rts
; the default at raw,x -> the frame, with a 0 after
bf_copydef:
        lda #0
        sta cq
        sta cdep
-       lda raw,x
        beq +
        ldy cq
        bne bd_inq
        cmp #';'
        beq +
        cmp #','
        bne bd_q
        ldy cdep
        beq +
bd_q:   cmp #'"'
        beq bd_setq
        cmp #$27
        bne bd_put
bd_setq:
        sta cq
        bra bd_put
bd_inq: cmp cq
        bne bd_put
        ldy #0
        sty cq
bd_put: jsr bf_put
        inx
        bra -
+       rts
; past the default at raw,x
bf_skipdef:
        lda #0
        sta cq
-       lda raw,x
        beq +
        ldy cq
        bne bs_inq
        cmp #';'
        beq +
        cmp #','
        beq +
        cmp #'"'
        beq bs_q
        cmp #$27
        bne bs_next
bs_q:   sta cq
        bra bs_next
bs_inq: cmp cq
        bne bs_next
        ldy #0
        sty cq
bs_next:
        inx
        bra -
+       rts
; A -> the frame's buffer. Keeps X and Y.
bf_put:
        phy
        ldy fpos
        cpy #FR_ARGS
        bcc +
        lda #<msg_args
        ldx #>msg_args
        jmp fail
+       sta (wp),y
        inc fpos
        ply
        rts

d_endm:
        ldx fdepth
        beq em_bad
        lda fr_type-1,x
        cmp #3
        beq em_bad
        dex
        stx fdepth
        lda fr_ret_lo,x
        sta ln
        lda fr_ret_hi,x
        sta ln+1
        lda fr_type,x
        cmp #1
        bne +
        dec sc_depth
        lda fr_loc_lo,x
        sta local_scope
        lda fr_loc_hi,x
        sta local_scope+1
+       rts
em_bad: lda #<msg_nomacro
        ldx #>msg_nomacro
        jmp fail

d_rept:
        jsr expr
        jsr need_end
        lda acc+3
        bmi rp_none
        lda acc+2
        beq +
        jmp range
+       lda acc
        ora acc+1
        bne +
rp_none:
        lda #2
        jmp skip_block
+       ldx fdepth
        cpx #FR_MAX
        bcc +
        jmp deep
+       lda #3
        sta fr_type,x
        lda ln
        sta fr_ret_lo,x                 ; (where the body starts)
        lda ln+1
        sta fr_ret_hi,x
        lda acc
        sta fr_loc_lo,x                 ; (how many times)
        lda acc+1
        sta fr_loc_hi,x
        inc fdepth
        rts
d_endrept:
        ldx fdepth
        beq rp_bad
        lda fr_type-1,x
        cmp #3
        bne rp_bad
        dex
        lda fr_loc_lo,x
        bne +
        dec fr_loc_hi,x
+       dec fr_loc_lo,x
        lda fr_loc_lo,x
        ora fr_loc_hi,x
        beq +
        lda fr_ret_lo,x
        sta ln
        lda fr_ret_hi,x
        sta ln+1
        rts
+       stx fdepth
        rts
rp_bad: lda #<msg_norept
        ldx #>msg_norept
        jmp fail

;---------------------------------------------------------------------------------------
; saving
;---------------------------------------------------------------------------------------
msg_nothing:    .null "Nothing was assembled: there are no bytes to save"
msg_done1:      .null "Assembled "
msg_done2:      .null " bytes. Save it as a program?"
msg_saving:     .null " Saving..."
msg_saved:      .null " Saved"
msg_writeerr:   .null "Couldn't write the program"
s_at:           .null "@0:"
s_pw:           .null ",P,W"
s_prg:          .null ".prg"

save_prg:
        lda out_any
        bne +
        lda #<msg_nothing
        ldx #>msg_nothing
        ldy #0
        jmp API_MSGBOX
+       ; "Assembled $2001-$27FF: 2047 bytes. Save it as a program?"
        lda #0
        sta mbi
        lda #<msg_done1
        ldx #>msg_done1
        jsr mb_str
        lda out_lo
        sta num
        lda out_lo+1
        sta num+1
        jsr mb_hex4
        lda #'-'
        jsr mb_chr
        sec
        lda out_hi
        sbc #1
        sta num
        lda out_hi+1
        sbc #0
        sta num+1
        jsr mb_hex4
        lda #':'
        jsr mb_chr
        lda #' '
        jsr mb_chr
        sec
        lda out_hi
        sbc out_lo
        sta num
        lda out_hi+1
        sbc out_lo+1
        sta num+1
        lda out_hi+2
        sbc #0
        sta num+2
        jsr mb_dec
        lda #<msg_done2
        ldx #>msg_done2
        jsr mb_str
        lda #<mbuf
        ldx #>mbuf
        ldy #2
        jsr API_MSGBOX
        cmp #1
        beq +
        rts
+       jsr default_name
        lda #1
        jsr API_FILE_DIALOG
        cmp #1
        beq +
        rts
+       lda #<msg_saving
        ldx #>msg_saving
        jsr API_STATUS
        lda #<s_at
        ldx #>s_at
        ldy #0
        jsr API_NAME_RAW
        phy
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        ply
        lda wq
        ldx wq+1
        jsr API_NAME
        lda #<s_pw
        ldx #>s_pw
        jsr API_NAME_RAW
        tya
        pha
        lda #2
        ldy #PV_KST_SA - API_VARS
        jsr setpv
        pla
        jsr API_OPEN
        bcc +
        jsr API_CLOSE
        jmp sv_error
+       lda #0
        sta wpos
        sta werr
        lda out_lo
        jsr put
        lda out_lo+1
        jsr put
        ; the bytes: out_lo up to out_hi
        lda out_lo
        sta sv_p
        lda out_lo+1
        sta sv_p+1
        lda #0
        sta sv_p+2
sv_loop:
        lda sv_p+2
        cmp out_hi+2
        bne +
        lda sv_p+1
        cmp out_hi+1
        bne +
        lda sv_p
        cmp out_hi
+       bcs sv_end
        lda sv_p
        sta ap
        lda sv_p+1
        sta ap+1
        lda #<(IMG >> 16)
        sta ap+2
        lda #>(IMG >> 16)
        sta ap+3
        ldz #0
        lda [ap],z
        jsr put
        inc sv_p
        bne sv_loop
        inc sv_p+1
        bne sv_loop
        inc sv_p+2
        bra sv_loop
sv_end:
        jsr flush
        jsr API_CLOSE
        lda werr
        bne sv_error
        jsr API_DOS_STATUS
        cmp #20
        bcs sv_dos
        lda #<msg_saved
        ldx #>msg_saved
        jmp API_STATUS
sv_dos:
        ldy #PV_KS_BUF - API_VARS
        jsr pv
        lda wq
        ldx wq+1
        ldy #0
        jmp API_MSGBOX
sv_error:
        lda #<msg_writeerr
        ldx #>msg_writeerr
        ldy #0
        jmp API_MSGBOX

; byte A -> the file, through KS_BUF a block at a time
put:
        pha
        ldy #PV_KS_BUF - API_VARS
        jsr pv
        ldy wpos
        pla
        sta (wq),y
        inc wpos
        lda wpos
        cmp #254
        bne +
        jsr flush
+       rts
flush:
        lda wpos
        beq +
        ldy #PV_KST_COUNT - API_VARS
        jsr setpv
        jsr API_WRITE
        lda #0
        sta wpos
        ldy #PV_KST_ST - API_VARS
        jsr getpv
        and #$BF
        beq +
        sta werr
+       rts

; the file dialog starts with the document's name without its extension ("hello.asm" ->
; "hello"), or with ".prg" on the end if it hasn't one, so the source isn't saved over
default_name:
        ldy #PV_NAME - API_VARS
        jsr pv
        lda wq
        sta wp
        lda wq+1
        sta wp+1
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        ldy #0
        sty dn_dot
-       lda (wp),y
        sta (wq),y
        beq +
        cmp #'.'
        bne dn_next
        sty dn_dot
dn_next:
        iny
        cpy #16
        bcc -
        lda #0
        sta (wq),y
+       cpy #0
        beq dn_r                        ; (untitled)
        lda dn_dot
        beq dn_ext
        tay
        lda #0
        sta (wq),y
dn_r:   rts
dn_ext:
        ; no extension: name.prg, cut to fit 16
        cpy #12
        bcc +
        ldy #12
+       ldx #0
-       lda s_prg,x
        sta (wq),y
        beq +
        iny
        inx
        bra -
+       rts

;---------------------------------------------------------------------------------------
; messages: "Line N: " goes in front; % is the name
;---------------------------------------------------------------------------------------
msg_linen:      .null "Line "
msg_syntax:     .null "this isn't understood"
msg_undef:      .null "% isn't defined"
msg_dup:        .null "% is already defined"
msg_notins:     .null "% isn't an instruction"
msg_mode:       .null "% can't be used that way"
msg_range:      .null "the value is out of range"
msg_far:        .null "the branch is too far"
msg_div0:       .null "it divides by zero"
msg_long:       .null "the name is too long"
msg_full:       .null "there are too many symbols"
msg_anons:      .null "there are too many + or - labels"
msg_noanon:     .null "there's no such + or - label"
msg_deep:       .null "too many things are inside each other"
msg_noendif:    .null "this .if has no .endif"
msg_noend:      .null "this has no end (.endm, .endrept or .endc)"
msg_noendm:     .null "a macro or .rept doesn't end"
msg_noif:       .null "there's no .if for this"
msg_nomacro:    .null "there's no macro for this to end"
msg_norept:     .null "there's no .rept for this to end"
msg_nov:        .null "there's no .virtual or .logical for this to end"
msg_nodir:      .null ".% isn't a directive this assembler knows"
msg_noname:     .null "this needs a name in front"
msg_nomac:      .null "there's no macro called %"
msg_notmac:     .null "% isn't a macro"
msg_ismac:      .null "% is a macro, not a value"
msg_args:       .null "the macro's arguments are too long"
msg_quote:      .null "a quote isn't closed"
msg_past:       .null "the program goes past $FFFF"
msg_enc:        .null "the encodings are 'none' and 'screen'"
msg_user:       .null "error"
msg_pct:        .null "%"
msg_settle:     .null "The program doesn't settle: its sizes change every pass"

;---------------------------------------------------------------------------------------
; variables
;---------------------------------------------------------------------------------------
fr_ab_lo:       .byte <(fargs + 0 * FR_ARGS), <(fargs + 1 * FR_ARGS), <(fargs + 2 * FR_ARGS)
                .byte <(fargs + 3 * FR_ARGS), <(fargs + 4 * FR_ARGS), <(fargs + 5 * FR_ARGS)
                .byte <(fargs + 6 * FR_ARGS), <(fargs + 7 * FR_ARGS)
fr_ab_hi:       .byte >(fargs + 0 * FR_ARGS), >(fargs + 1 * FR_ARGS), >(fargs + 2 * FR_ARGS)
                .byte >(fargs + 3 * FR_ARGS), >(fargs + 4 * FR_ARGS), >(fargs + 5 * FR_ARGS)
                .byte >(fargs + 6 * FR_ARGS), >(fargs + 7 * FR_ARGS)

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        ; the rest: after the code, not in the file
        .virtual *
; every pass starts with these at 0
pstate:
pc:             .fill 3
ldelta:         .word ?
virt:           .byte ?
vdepth:         .byte ?
out_any:        .byte ?
out_lo:         .word ?
out_hi:         .fill 3
scope_seq:      .word ?
local_scope:    .word ?
sc_depth:       .byte ?
fdepth:         .byte ?
cdepth:         .byte ?
skip:           .byte ?
mdef:           .byte ?
err:            .byte ?
changed:        .byte ?
ln:             .word ?
ended:          .byte ?
enc:            .byte ?
pstate_end:

pass:           .byte ?
ispet:          .byte ?
heap:           .word ?
nplus:          .word ?
nminus:         .word ?
pplus:          .word ?
cur:            .word ?
line_sp:        .byte ?
rlen:           .byte ?
fi:             .byte ?
ri:             .byte ?
li:             .byte ?
mf:             .byte ?
ak:             .byte ?
ab_x:           .byte ?
ix:             .byte ?
ex_unk:         .byte ?
vsp:            .byte ?
mkind:          .byte ?
mdepth:         .byte ?
mline:          .word ?
dflags:         .byte ?
dhand:          .word ?
nm_len:         .byte ?
lname_len:      .byte ?
lb_ix:          .byte ?
dflg:           .byte ?
nscope:         .word ?
hx:             .byte ?
so:             .word ?
dt:             .word ?
lk_d:           .byte ?
an_i:           .word ?
an_n:           .byte ?
qch:            .byte ?
bi_p:           .byte ?
op_len:         .byte ?
op_id:          .byte ?
acc:            .dword ?
lhs:            .dword ?
quo:            .dword ?
rem:            .dword ?
dvsr:           .dword ?
d_sq:           .byte ?
d_sr:           .byte ?
c_eq:           .byte ?
c_lt:           .byte ?
eb:             .byte ?
dsz:            .byte ?
dkind:          .byte ?
ts_end:         .byte ?
fill_n:         .word ?
mi:             .byte ?
fmode:          .byte ?
fn:             .byte ?
fpre:           .byte ?
fop:            .byte ?
ob:             .byte ?
bitn:           .byte ?
force:          .byte ?
val:            .dword ?
vunk:           .byte ?
off:            .dword ?
bb_zp:          .byte ?
ind_ix:         .byte ?
mz:             .byte ?
ma:             .byte ?
ckind:          .byte ?
mflags:         .byte ?
mdl:            .word ?
cn:             .byte ?
cpos:           .byte ?
cstart:         .byte ?
cdep:           .byte ?
cq:             .byte ?
fpos:           .byte ?
bk:             .byte ?
bf_def:         .byte ?
err_msg:        .word ?
err_line:       .word ?
err_col:        .byte ?
mbi:            .byte ?
num:            .fill 3
dlead:          .byte ?
ddig:           .byte ?
wpos:           .byte ?
werr:           .byte ?
sv_p:           .fill 3
dn_dot:         .byte ?
regc:           .byte ?
err_nol:        .byte ?

htab_lo:        .fill 256
htab_hi:        .fill 256
raw:            .fill 257
lbuf:           .fill 258
nm:             .fill 64
lw:             .fill 64
lname:          .fill 64
nm2:            .fill 32
ename:          .fill 64
mbuf:           .fill 104
vs0:            .fill 32
vs1:            .fill 32
vs2:            .fill 32
vs3:            .fill 32
cst:            .fill CD_MAX
cl_lo:          .fill CD_MAX
cl_hi:          .fill CD_MAX
vk:             .fill VS_MAX
vs_a:           .fill VS_MAX
vs_b:           .fill VS_MAX
vs_c:           .fill VS_MAX
vs_v:           .fill VS_MAX
sc_lo:          .fill FR_MAX
sc_hi:          .fill FR_MAX
fr_type:        .fill FR_MAX
fr_ret_lo:      .fill FR_MAX
fr_ret_hi:      .fill FR_MAX
fr_loc_lo:      .fill FR_MAX
fr_loc_hi:      .fill FR_MAX
fr_nargs:       .fill FR_MAX
cargs:          .fill 256
fargs:          .fill FR_MAX * FR_ARGS
        .cerror * > PLUGIN_END + 1, "the plugin's buffers don't fit"
        .endv
