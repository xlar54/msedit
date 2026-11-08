;=======================================================================================
; plugins/datetime.asm - an example plugin: types the date and time at the cursor,
; "2026-11-07 14:05", from the real-time clock.
;=======================================================================================
        .cpu "45gs02"
        .include "plugin/msedit_api.inc"
        .include "platform.asm"
        .include "lib/zp.asm"

        * = PLUGIN_BASE
        #PLUGIN_BEGIN 1
        #PLUGIN_COMMAND start
        #PLUGIN_TEXT "Insert &Date and Time", "Types the date and time at the cursor"

l_noclock:      .null "The real-time clock isn't giving the time"

start:
        jsr rtc_read
        bcc +
        lda #<l_noclock
        ldx #>l_noclock
        ldy #0
        jmp API_MSGBOX
+       ; 20yy: the century, then the year
        lda #20
        jsr two
        lda rtc_year
        jsr two
        lda #'-'
        jsr API_TYPE
        lda rtc_month
        jsr two
        lda #'-'
        jsr API_TYPE
        lda rtc_day
        jsr two
        lda #' '
        jsr API_TYPE
        lda rtc_hour
        jsr two
        lda #':'
        jsr API_TYPE
        lda rtc_min
        ; (falls into two)

; A = 0-99: two digits
two:
        ldx #'0'
-       cmp #10
        bcc +
        sbc #10
        inx
        bra -
+       pha
        txa
        jsr API_TYPE
        pla
        clc
        adc #'0'
        jmp API_TYPE

        .include "lib/rtc.asm"

        .cerror * > PLUGIN_END + 1, "the plugin is too big"
