;=======================================================================================
; plugins/compare.asm - compares this document with a file, as MS-DOS's FC does.
;
;   Compare with File   a file -> a list of the lines that differ: "- 12  text" is line 12
;                       of the file, not in the document; "+ 14  text" is line 14 of the
;                       document, not in the file. Go To puts the cursor on one.
;
; The file is read as the editor would open it in this document's format (an ASCII document
; splits it at CR, LF or CR+LF and turns tabs into spaces; a PETSCII one splits at CR), so
; comparing a document with its own file finds nothing.
;
; How: through both, a line at a time. Where they differ, the nearest place within RESYNC
; lines of each where two lines in a row match again ends the difference, as FC does.
; Lines are compared by a 16-bit hash first, then byte by byte.
;
; Memory, in PLUGIN_ATTIC: the file's lines (64 KB), then their offsets and hashes, the
; document's hashes, and the differences.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "lib/tui/tui_dialog.inc"
        .include "lib/zp.asm"

ap      = ptr0                          ; 32-bit: attic
wp      = tmp4
wq      = tmp6

A_TEXT  = (PLUGIN_ATTIC >> 16) & $FF    ; $78: bank of the file's text
A_MORE  = A_TEXT + 1                    ; $79: the rest, at these pages:
P_OFFS  = $00                           ;   the file's line offsets, 2 bytes each
P_FHASH = $40                           ;   the file's hashes
P_DHASH = $80                           ;   the document's
P_DIFF  = $C0                           ;   the differences, 5 bytes each: type, document
                                        ;   line, file line
MAXL    = 8192
MAXD    = 3270                          ; differences listed
RESYNC  = 120
ID_GOTO = 1

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 1
        #PLUGIN_COMMAND compare
        #PLUGIN_TEXT "Com&pare with File...", "Lists the lines that differ from a file"

dlg:
        #DLG 22, 78, t_title, 0
        #DLG_LABEL 1, 2, summary
        #DLG_LIST 3, 2, 74, 14, item, lstate   ; (its frame takes the rows round it)
        #DLG_HLINE 18
        #DLG_BUTTON 19, DLG_AUTO, t_goto, ID_GOTO, 1
        #DLG_BUTTON 19, DLG_AUTO, t_close, 0
        #DLG_END
t_title:        .null "Compare with File"
t_goto:         .null "Go To"
t_close:        .null "Close"
msg_doc_big:    .null "This document is too long to compare: up to 8192 lines"
msg_file_big:   .null "That file is too big to compare: up to 8192 lines, 64 KB"
msg_noread:     .null "That file couldn't be read"
msg_same:       .null "They're the same"
msg_working:    .null " Comparing..."
s_differ:       .null " lines differ.  - only in "
s_differ1:      .null " line differs.  - only in "
s_plus:         .null ",  + only here"
s_more:         .null " (the first ones)"
s_sr:           .null ",S,R"
s_pr:           .null ",P,R"

compare:
        ; the document's size
        ldy #PV_LINES - API_VARS
        jsr getword
        sta nd
        stx nd+1
        cpx #>MAXL + 1
        bcc +
        lda #<msg_doc_big
        ldx #>msg_doc_big
        jmp say
+       lda #0
        jsr API_FILE_DIALOG
        cmp #1
        beq +
        rts
+       lda #<msg_working
        ldx #>msg_working
        jsr API_STATUS
        ldy #PV_DOC_PET - API_VARS
        jsr getpv
        sta ispet
        jsr load_file
        bcc +
        rts
+       jsr hash_doc
        jsr diff
        lda ndiff
        ora ndiff+1
        bne +
        lda #<msg_same
        ldx #>msg_same
        jmp say
+       jsr make_summary
        lda ndiff
        sta lstate
        lda ndiff+1
        sta lstate+1
        lda #0
        sta lstate+2
        sta lstate+3
        sta lstate+4
        sta lstate+5
        lda #<dlg
        ldx #>dlg
        jsr API_DIALOG
        cmp #ID_GOTO
        beq +
        rts
+       ; the cursor to the chosen one's place in the document
        lda lstate+4
        ldx lstate+5
        jsr diff_at
        ldz #1
        lda [ap],z
        sta gl
        inz
        lda [ap],z
        sta gl+1
        ldz #0
        ; (past the end: the last line)
        lda gl+1
        cmp nd+1
        bne +
        lda gl
        cmp nd
+       bcc +
        lda nd
        sec
        sbc #1
        sta gl
        lda nd+1
        sbc #0
        sta gl+1
+       lda gl
        ldx gl+1
        ldy #0
        jmp API_GOTO

;---------------------------------------------------------------------------------------
; the file
;---------------------------------------------------------------------------------------
; PV_FILE_NAME -> its lines in attic: nf of them. Carry set (said) if it can't be.
load_file:
        lda #<s_sr
        ldx #>s_sr
        jsr open_as
        bcc lf_open
        cmp #64                         ; a type mismatch: maybe a PRG
        bne lf_bad
        lda #<s_pr
        ldx #>s_pr
        jsr open_as
        bcs lf_bad
lf_open:
        lda #0
        sta nf
        sta nf+1
        sta tpos
        sta tpos+1
        sta tfull
        sta llen
        sta lastcr
lf_loop:
        lda first_ok                    ; (open_as read the first byte)
        beq +
        lda #0
        sta first_ok
        lda first_b
        bra ++
+       jsr API_GETC
        bcs lf_eof
+
        ldx ispet
        bne lf_pet
        cmp #10
        bne lf_notlf
        ldx lastcr
        beq lf_eol                      ; (an LF on its own)
        lda #0                          ; (the LF of a CR+LF)
        sta lastcr
        bra lf_loop
lf_notlf:
        ldx #0
        stx lastcr
        cmp #13
        bne +
        inc lastcr
        bra lf_eol
+       cmp #9
        bne lf_char
        ; a tab: spaces to the next stop of 8
-       lda llen
        cmp #255
        beq +
        lda #' '
        jsr lf_put
        lda llen
        and #7
        bne -
+       jmp lf_loop
lf_pet:
        cmp #13
        beq lf_eol
lf_char:
        jsr lf_put
        bra lf_loop
lf_eol:
        jsr commit
        bcc lf_loop
        jsr API_CLOSE
        bra lf_big
lf_eof:
        jsr commit                      ; (the last line, which has no line end)
        php
        jsr API_CLOSE
        plp
        bcs lf_big
        clc
        rts
lf_big:
        lda #<msg_file_big
        ldx #>msg_file_big
        jsr say
        sec
        rts
lf_bad:
        lda #<msg_noread
        ldx #>msg_noread
        jsr say
        sec
        rts
; A -> the line being read (up to 255)
lf_put:
        ldx llen
        cpx #255
        beq +
        sta lbuf,x
        inc llen
+       rts

; A/X = ",S,R" or ",P,R": PV_FILE_NAME opened. Carry set and A = the DOS's error if not.
open_as:
        sta wp
        stx wp+1
        lda wp
        pha
        lda wp+1
        pha
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        lda wq
        ldx wq+1
        ldy #0
        jsr API_NAME
        pla
        tax
        pla
        jsr API_NAME_RAW
        tya
        pha
        lda #2
        ldy #PV_KST_SA - API_VARS
        jsr setpv
        pla
        jsr API_OPEN
        bcs oa_err
        jsr API_REWIND
        ; the first byte: if there's none, and an error, ask the drive why (after closing:
        ; as the editor does, since the status channel closes the drive's files)
        lda #0
        sta first_ok
        jsr API_GETC
        bcs +
        sta first_b
        inc first_ok
        clc
        rts
+       ldy #PV_KST_ST - API_VARS
        jsr getpv
        and #$BF
        bne oa_err
        clc                             ; (an empty file)
        rts
oa_err: jsr API_CLOSE
        jsr API_DOS_STATUS
        sec
        rts

; the line in lbuf -> the file's text, its offset and hash. Carry set if there's no room.
commit:
        lda tfull
        bne cm_full
        lda nf+1
        cmp #>MAXL
        bcs cm_full
        ; room for it: tpos + 1 + llen <= $10000
        sec
        lda tpos
        adc llen
        sta t0
        lda tpos+1
        adc #0
        bcc +
        ora t0
        bne cm_full
+
        ; its offset
        lda nf
        ldx nf+1
        ldy #P_OFFS
        jsr word_at
        lda tpos
        sta [ap],z
        inz
        lda tpos+1
        sta [ap],z
        ; its hash
        jsr hash_lbuf
        lda nf
        ldx nf+1
        ldy #P_FHASH
        jsr word_at
        lda h
        sta [ap],z
        inz
        lda h+1
        sta [ap],z
        ; the text: its length, then it
        lda tpos
        sta ap
        lda tpos+1
        sta ap+1
        lda #A_TEXT
        sta ap+2
        ldz #0
        lda llen
        sta [ap],z
        ldx #0
-       cpx llen
        beq +
        inz
        lda lbuf,x
        sta [ap],z
        inx
        bra -
+       ldz #0
        sec
        lda tpos
        adc llen                        ; (+ 1)
        sta tpos
        bcc +
        inc tpos+1
        bne +
        inc tfull                       ; (exactly full: no more lines)
+       inc nf
        bne +
        inc nf+1
+       lda #0
        sta llen
        clc
        rts
cm_full:
        sec
        rts

;---------------------------------------------------------------------------------------
; the document
;---------------------------------------------------------------------------------------
hash_doc:
        lda #0
        sta li
        sta li+1
-       lda li
        cmp nd
        bne +
        lda li+1
        cmp nd+1
        beq ++
+       lda li
        ldx li+1
        jsr doc_line
        jsr hash_lbuf
        lda li
        ldx li+1
        ldy #P_DHASH
        jsr word_at
        lda h
        sta [ap],z
        inz
        lda h+1
        sta [ap],z
        ldz #0
        inc li
        bne -
        inc li+1
        bra -
+       rts

; document line A/X -> lbuf, llen
doc_line:
        jsr API_READ_LINE
        ldy #PV_BUF - API_VARS
        jsr pv
        ldy #0
        lda (wq),y
        sta llen
-       cpy llen
        beq +
        iny
        lda (wq),y
        sta lbuf-1,y
        bra -
+       rts

; lbuf -> h
hash_lbuf:
        lda llen
        sta h
        lda #$5A
        sta h+1
        ldx #0
-       cpx llen
        beq +
        ; h = h rotated left 3, xor the byte
        ldy #3
hl_rot: asl h
        rol h+1
        lda h
        adc #0
        sta h
        dey
        bne hl_rot
        lda h
        eor lbuf,x
        sta h
        inx
        bra -
+       rts

;---------------------------------------------------------------------------------------
; the differences
;---------------------------------------------------------------------------------------
; i through the document, j through the file
diff:
        lda #0
        sta i
        sta i+1
        sta j
        sta j+1
        sta ndiff
        sta ndiff+1
        sta dmore
df_loop:
        ; both at the end?
        jsr i_end
        bcc df_on
        jsr j_end
        bcc df_on
        rts
df_on:
        lda i
        sta p
        lda i+1
        sta p+1
        lda j
        sta q
        lda j+1
        sta q+1
        jsr same
        bcs df_differ
        jsr inc_i
        jsr inc_j
        bra df_loop
df_differ:
        ; the nearest p, q (i + di, j + dj, di + dj = d) where they agree again
        lda #1
        sta d
        lda #0
        sta d+1
rs_d:
        lda #0
        sta di
        sta di+1
rs_di:
        ; dj = d - di
        sec
        lda d
        sbc di
        sta dj
        lda d+1
        sbc di+1
        sta dj+1
        ; within RESYNC of each, and not past the ends
        lda di+1
        bne rs_next
        lda di
        cmp #RESYNC + 1
        bcs rs_next
        lda dj+1
        bne rs_next
        lda dj
        cmp #RESYNC + 1
        bcs rs_next
        clc
        lda i
        adc di
        sta p
        lda i+1
        adc di+1
        sta p+1
        clc
        lda j
        adc dj
        sta q
        lda j+1
        adc dj+1
        sta q+1
        jsr past_ends
        bcs rs_next
        jsr agree
        bcc rs_found
rs_next:
        ; di + 1, up to d
        lda di
        cmp d
        bne +
        lda di+1
        cmp d+1
        beq rs_nextd
+       inc di
        bne rs_di
        inc di+1
        bra rs_di
rs_nextd:
        inc d
        bne +
        inc d+1
+       lda d+1
        bne rs_none
        lda d
        cmp #RESYNC * 2 + 1
        bcc rs_d
rs_none:
        ; nowhere near: one line of each
        lda #1
        sta di
        sta dj
        lda #0
        sta di+1
        sta dj+1
        jsr past_di
rs_found:
        ; the file's lines j to q, then the document's i to p
        lda i
        sta gl
        lda i+1
        sta gl+1
-       lda j
        cmp q
        bne +
        lda j+1
        cmp q+1
        beq ++
+       lda #'-'
        jsr add_diff
        jsr inc_j
        bra -
+
-       lda i
        cmp p
        bne +
        lda i+1
        cmp p+1
        beq ++
+       lda i
        sta gl
        lda i+1
        sta gl+1
        lda #'+'
        jsr add_diff
        jsr inc_i
        bra -
+       jmp df_loop

; (rs_none) p, q = i + 1, j + 1, but not past the ends
past_di:
        lda i
        sta p
        lda i+1
        sta p+1
        lda j
        sta q
        lda j+1
        sta q+1
        jsr i_end
        bcs +
        inc p
        bne +
        inc p+1
+       jsr j_end
        bcs +
        inc q
        bne +
        inc q+1
+       rts

; carry set if p is past the document's end or q past the file's
past_ends:
        lda nd+1
        cmp p+1
        bne +
        lda nd
        cmp p
+       bcc pe_yes
        lda nf+1
        cmp q+1
        bne +
        lda nf
        cmp q
+       bcc pe_yes
        clc
        rts
pe_yes: sec
        rts

; carry clear if they agree again at p, q: both at their ends, or two lines the same
; (or one, and then an end)
agree:
        jsr same
        bcs ag_r
        ; the next ones too, if there are next ones
        jsr pq_inc
        jsr p_end
        bcs ag_yes
        jsr q_end
        bcs ag_yes
        jsr same
        php
        jsr pq_dec
        plp
        rts
ag_yes: jsr pq_dec
        clc
ag_r:   rts
pq_inc:
        inc p
        bne +
        inc p+1
+       inc q
        bne +
        inc q+1
+       rts
pq_dec:
        lda p
        bne +
        dec p+1
+       dec p
        lda q
        bne +
        dec q+1
+       dec q
        rts

; carry clear if document line p and file line q are the same. Both at their ends counts.
same:
        jsr p_end
        bcc sm_p
        jsr q_end
        bcs sm_yes                      ; (both ended)
        bra sm_no
sm_p:   jsr q_end
        bcs sm_no
        ; the hashes
        lda p
        ldx p+1
        ldy #P_DHASH
        jsr word_at
        lda [ap],z
        sta h
        inz
        lda [ap],z
        sta h+1
        lda q
        ldx q+1
        ldy #P_FHASH
        jsr word_at
        lda [ap],z
        cmp h
        bne sm_no0
        inz
        lda [ap],z
        cmp h+1
        bne sm_no0
        ldz #0
        ; the same hash: the text, to be sure
        lda p
        ldx p+1
        jsr doc_line
        jsr file_line
        lda [ap],z
        cmp llen
        bne sm_no0
        ldx #0
-       cpx llen
        beq sm_yes0
        inz
        lda [ap],z
        cmp lbuf,x
        bne sm_no0
        inx
        bra -
sm_yes0:
        ldz #0
sm_yes: clc
        rts
sm_no0: ldz #0
sm_no:  sec
        rts

; ap = file line q's text (its length first)
file_line:
        lda q
        ldx q+1
file_line_ax:
        ldy #P_OFFS
        jsr word_at
        lda [ap],z
        pha
        inz
        lda [ap],z
        sta ap+1
        pla
        sta ap
        lda #A_TEXT
        sta ap+2
        ldz #0
        rts

; carry set at or past the ends
i_end:
        lda i+1
        cmp nd+1
        bne +
        lda i
        cmp nd
+       rts
j_end:
        lda j+1
        cmp nf+1
        bne +
        lda j
        cmp nf
+       rts
p_end:
        lda p+1
        cmp nd+1
        bne +
        lda p
        cmp nd
+       rts
q_end:
        lda q+1
        cmp nf+1
        bne +
        lda q
        cmp nf
+       rts
inc_i:
        inc i
        bne +
        inc i+1
+       rts
inc_j:
        inc j
        bne +
        inc j+1
+       rts

; A = '-' (file line j) or '+' (document line i): a difference, at document line gl
add_diff:
        pha
        lda ndiff+1
        cmp #>MAXD
        bne +
        lda ndiff
        cmp #<MAXD
+       bcc +
        pla
        lda #1
        sta dmore
        rts
+       lda ndiff
        ldx ndiff+1
        jsr diff_at
        pla
        sta [ap],z
        inz
        lda gl
        sta [ap],z
        inz
        lda gl+1
        sta [ap],z
        inz
        lda j
        sta [ap],z
        inz
        lda j+1
        sta [ap],z
        ldz #0
        inc ndiff
        bne +
        inc ndiff+1
+       rts

; ap = difference A/X
diff_at:
        sta ap
        stx ap+1
        ; * 5
        lda ap
        sta t0
        lda ap+1
        sta t1
        asl ap
        rol ap+1
        asl ap
        rol ap+1
        clc
        lda ap
        adc t0
        sta ap
        lda ap+1
        adc t1
        clc
        adc #P_DIFF
        sta ap+1
        lda #A_MORE
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        ldz #0
        rts

; ap = word A/X of the table at page Y (in A_MORE)
word_at:
        sty t0
        sta ap
        txa
        asl ap
        rol
        clc
        adc t0
        sta ap+1
        lda #A_MORE
        sta ap+2
        lda #>(PLUGIN_ATTIC >> 16)
        sta ap+3
        ldz #0
        rts

;---------------------------------------------------------------------------------------
; the list
;---------------------------------------------------------------------------------------
; "12 lines differ.  - only in NAME,  + only here"
make_summary:
        lda #0
        sta spos
        lda ndiff
        sta num
        lda ndiff+1
        sta num+1
        jsr sm_num
        lda ndiff+1
        bne +
        lda ndiff
        cmp #1
        bne +
        lda #<s_differ1
        ldx #>s_differ1
        bra ++
+       lda #<s_differ
        ldx #>s_differ
+       jsr sm_str
        ldy #PV_FILE_NAME - API_VARS
        jsr pv
        lda wq
        ldx wq+1
        jsr sm_str
        lda #<s_plus
        ldx #>s_plus
        jsr sm_str
        lda dmore
        beq +
        lda #<s_more
        ldx #>s_more
        jsr sm_str
+       rts
sm_str:
        sta wp
        stx wp+1
        ldy #0
-       lda (wp),y
        beq +
        jsr sm_put
        iny
        bne -
+       rts
sm_put:
        ldx spos
        cpx #72
        bcs +
        sta summary,x
        lda #0
        sta summary+1,x
        inc spos
+       rts
sm_num:
        jsr dec5
        ldx #0
-       lda nbuf,x
        cmp #' '
        beq +
        phx
        jsr sm_put
        plx
+       inx
        cpx #5
        bne -
        rts

; num (16-bit) -> nbuf: 5 characters, right-aligned
dec5:
        ldx #0
dc_digit:
        lda #'0'
        sta digit
dc_sub:
        sec
        lda num
        sbc pow_lo,x
        tay
        lda num+1
        sbc pow_hi,x
        bcc +
        sta num+1
        sty num
        inc digit
        bra dc_sub
+       lda digit
        sta nbuf,x
        inx
        cpx #5
        bne dc_digit
        ; leading zeros -> spaces
        ldx #0
-       lda nbuf,x
        cmp #'0'
        bne +
        lda #' '
        sta nbuf,x
        inx
        cpx #4
        bne -
+       rts
pow_lo: .byte <10000, <1000, <100, <10, <1
pow_hi: .byte >10000, >1000, >100, >10, >1

; the list's item A/X -> A/X = its text: "- 12345  the line"
; (The dialog is drawing: everything it keeps on the base page is put back after.)
item:
        sta it_n
        stx it_n+1
        ldx #ZP_LO_LEN - 1
-       lda $02,x
        sta zsave,x
        dex
        bpl -
        ldx #ZP_HI_LEN - 1
-       lda LIB_ZP_END,x
        sta zsave + ZP_LO_LEN,x
        dex
        bpl -
        lda it_n
        ldx it_n+1
        jsr diff_at
        lda [ap],z
        sta ibuf
        lda #' '
        sta ibuf+1
        ; the line number (from 1) and the text
        lda ibuf
        cmp #'-'
        beq it_file
        ldz #1
        lda [ap],z
        sta num
        inz
        lda [ap],z
        sta num+1
        ldz #0
        lda num
        ldx num+1
        jsr doc_line
        jsr it_number
        ldx #0
-       cpx llen
        beq it_end
        lda lbuf,x
        jsr it_put
        bcs it_end
        inx
        bra -
it_file:
        ldz #3
        lda [ap],z
        sta num
        inz
        lda [ap],z
        sta num+1
        ldz #0
        jsr it_number
        lda num
        ldx num+1
        jsr file_line_ax
        ; (into lbuf first: the editor's calls change ap)
        lda [ap],z
        sta llen
        ldx #0
-       cpx llen
        beq +
        inz
        lda [ap],z
        sta lbuf,x
        inx
        bra -
+       ldz #0
        ldx #0
-       cpx llen
        beq it_end
        lda lbuf,x
        jsr it_put
        bcs it_end
        inx
        bra -
it_end:
        ldz #0
        ldx #ZP_LO_LEN - 1
-       lda zsave,x
        sta $02,x
        dex
        bpl -
        ldx #ZP_HI_LEN - 1
-       lda zsave + ZP_LO_LEN,x
        sta LIB_ZP_END,x
        dex
        bpl -
        lda #<ibuf
        ldx #>ibuf
        rts
; num (the line, from 0) + 1, right-aligned in 5, then two spaces: ibuf from 2
it_number:
        lda num
        pha
        lda num+1
        pha
        inc num
        bne +
        inc num+1
+       jsr dec5
        ldx #0
-       lda nbuf,x
        sta ibuf+2,x
        inx
        cpx #5
        bne -
        lda #' '
        sta ibuf+7
        sta ibuf+8
        lda #0
        sta ibuf+9
        lda #9
        sta ipos
        pla
        sta num+1
        pla
        sta num
        rts
; a character of the line (in the document's format) -> ibuf. Carry set when it's full.
; Keeps X.
it_put:
        phx
        jsr API_FROM_DOC
        cmp #0
        bne +
        lda #'.'
+       ldx ipos
        cpx #71
        bcs +
        sta ibuf,x
        lda #0
        sta ibuf+1,x
        inc ipos
        plx
        clc
        rts
+       plx
        sec
        rts
ZP_LO_LEN = txt_ptr + 2 - $02           ; the library's pointers and scratch
ZP_HI_LEN = $90 - LIB_ZP_END            ; and the editor's own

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
getword:
        jsr pv
        ldy #1
        lda (wq),y
        tax
        dey
        lda (wq),y
        rts
say:
        ldy #0
        jmp API_MSGBOX

        .cerror * > PLUGIN_END + 1, "the plugin is too big"

        .virtual *
lstate:         .fill 6                 ; the list: count, top, selected
summary:        .fill 76
ibuf:           .fill 76
lbuf:           .fill 256
nbuf:           .fill 5
zsave:          .fill ZP_LO_LEN + ZP_HI_LEN
ispet:          .byte ?
nd:             .word ?
nf:             .word ?
tpos:           .word ?
tfull:          .byte ?
llen:           .byte ?
lastcr:         .byte ?
t0:             .byte ?
t1:             .byte ?
h:              .word ?
li:             .word ?
i:              .word ?
j:              .word ?
p:              .word ?
q:              .word ?
d:              .word ?
di:             .word ?
dj:             .word ?
gl:             .word ?
ndiff:          .word ?
dmore:          .byte ?
spos:           .byte ?
num:            .word ?
digit:          .byte ?
it_n:           .word ?
ipos:           .byte ?
first_ok:       .byte ?
first_b:        .byte ?
        .cerror * > PLUGIN_END + 1, "the plugin's buffers don't fit"
        .endv
