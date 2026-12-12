.setcpu "6502"
; Build with -D RELAXED_G0_BG=0 for strict latent background handling.
.ifndef RELAXED_G0_BG
RELAXED_G0_BG = 1
.endif
CHROUT=$ffd2
GETIN=$ffe4
RDTIM=$ffde
ACIA=$de00
.segment "ZEROPAGE"
p: .res 2
q: .res 2
.segment "LOADADDR"
.word $0801
.segment "CODE"
.word basic_end
.word 10
.byte $9e,"2061",0
basic_end: .word 0
start:
    lda #0
    sta head
    sta tail
    sta overflow
    sta online
    sta carrier_lost
    sta fin_pending
    sta carrier_clock
    sta carrier_status
    sta seconds
    lda #$20
    sta carrier_mask
    lda $0318
    sta oldnmi
    lda $0319
    sta oldnmi+1
    lda #0
    sta ACIA+1
    lda #$1e ; internal clock, 9600, 8N1
    sta ACIA+3
    lda #<nmi
    sta $0318
    lda #>nmi
    sta $0319
    lda #$09 ; DTR, RX IRQ, RTS asserted, TX IRQ disabled
    sta ACIA+2
menu:
    jsr textmode
    lda #<menu_text
    ldx #>menu_text
    jsr print
choose:
    jsr GETIN
    cmp #'Q'
    bne long_skip_001
    jmp quit
long_skip_001:
    cmp #'1'
    bcs long_skip_002
    jmp choose
long_skip_002:
    cmp #'5'
    bne long_skip_003
    jmp custom
long_skip_003:
    bcc long_skip_004
    jmp choose
long_skip_004:
    sec
    sbc #'1'
    tax
    lda hostslo,x
    sta host
    lda hostshi,x
    sta host+1
dial_selected:
    jsr connect
    bcs long_skip_005
    jmp menu
long_skip_005:
    lda #0
    sta carrier_lost
    sta fin_pending
    sta carrier_match
    jsr hires
    ; Notify every service of modem connection (SEP $53).
    ; RX remains buffered by NMI during initialization.
    lda #$13
    jsr tx
    lda #$53
    jsr tx
    lda #1
    sta online
    lda #0
    sta session_secs
    sta session_secs+1
    sta session_ticks
    jsr RDTIM
    sta session_clock
session:
    jsr rx
    bcs long_skip_006
    jmp keyboard
long_skip_006:
    jsr session_byte
keyboard:
    jsr session_time
    jsr flash_service
    jsr GETIN
    cmp #3
    bne :+
    jmp disconnect
:
    cmp #$12
    bne :+
    jsr toggle_reveal
    jmp carrier
:
    cmp #$8c
    bne :+
    jsr help_screen
    jmp carrier
:
    cmp #$88
    bne :+
    lda #1
    sta fin_pending
    lda #$88
:
    jsr key_translate
    bcc carrier
    jsr tx
    lda key_suffix
    beq carrier
    jsr tx
    jmp carrier

; A = PETSCII from GETIN. Carry set if a byte should be sent.
; key_suffix holds the second byte of a SEP sequence, or zero.
key_translate:
    ldx #0
    stx key_suffix
    ldx #0
key_lookup:
    cmp key_codes,x
    beq key_special
    inx
    cpx #(key_values-key_codes)
    bcc key_lookup
    ; F8 is handled locally by the session loop.
    cmp #$8c
    beq key_ignore
    ; PETSCII unshifted letters are $41-$5A; shifted $C1-$DA.
    ; Send lowercase for unshifted, uppercase for shifted.
    cmp #$c1
    bcc key_plain
    cmp #$db
    bcs key_ignore
    and #$7f
    sec
    rts
key_plain:
    cmp #$10        ; CTRL+P: raw DLE (all services)
    beq key_accept
    cmp #$20
    bcc key_ignore
    cmp #$60
    bcs key_ignore
    cmp #$41
    bcc key_accept
    cmp #$5b
    bcs key_accept
    ora #$20
key_accept:
    sec
    rts
key_special:
    lda key_values,x
    sta key_suffix
    lda #$13
    sec
    rts
key_ignore:
    clc
    rts
carrier:
    lda overflow
    beq :+
    lda #$20
    sta $4027
:
    jsr carrier_sample
    and carrier_mask
    ora carrier_lost
    bne long_skip_010
    jmp session
long_skip_010:
    lda head
    cmp tail
    beq long_skip_011
    jmp session
long_skip_011:
    lda #0
    sta online
    lda #$c0
    sta $4027
    jmp waitstop
; Avoid clearing the ACIA interrupt latch on every received byte.
carrier_sample:
    lda head
    cmp tail
    bne carrier_cached
    jsr RDTIM
    cmp carrier_clock
    beq carrier_cached
    sta carrier_clock
    lda ACIA+1
    sta carrier_status
carrier_cached:
    lda carrier_status
    rts

; F7 fallback for modem transports that do not propagate DCD.
; Match the complete verbose modem result, including CR/LF framing.
; Preserve normal parser input until the result is confirmed.
session_byte:
    pha
    lda fin_pending
    beq session_byte_parse
    pla
    pha
    ldx carrier_match
    cmp carrier_line,x
    bne carrier_mismatch
    inx
    stx carrier_match
    cpx #14
    bne session_byte_parse
    lda #1
    sta carrier_lost
    lda #0
    sta fin_pending
    sta carrier_match
    pla
    rts
carrier_mismatch:
    ldx #0
    cmp #13
    bne :+
    inx
:
    stx carrier_match
session_byte_parse:
    pla
    jmp parse
carrier_line:
    .byte 13,10,"NO CARRIER",13,10

waitstop:
    jsr flash_service
    jsr GETIN
    cmp #$12
    bne :+
    jsr toggle_reveal
    jmp waitstop
:
    cmp #$8c
    bne :+
    jsr help_screen
    jmp waitstop
:
    cmp #3
    beq long_skip_012
    jmp waitstop
long_skip_012:
    jmp menu
custom:
    lda #<prompt
    ldx #>prompt
    jsr print
    lda #0
    sta custom_len
    sta custom_host
custom_loop:
    jsr GETIN
    beq custom_loop
    cmp #3
    bne :+
    jmp menu
:
    cmp #13
    beq custom_done
    cmp #20
    beq custom_delete
    ; Convert PETSCII letters to ASCII, retaining the original key for echo.
    sta custom_key
    cmp #$c1
    bcc custom_plain
    cmp #$db
    bcs custom_loop
    and #$7f
    jmp custom_store
custom_plain:
    cmp #$21
    bcc custom_loop
    cmp #$5b
    bcs custom_loop
    cmp #$41
    bcc custom_store
    ora #$20
custom_store:
    ldx custom_len
    cpx #63
    bcs custom_loop
    sta custom_host,x
    inx
    stx custom_len
    lda #0
    sta custom_host,x
    lda custom_key
    jsr CHROUT
    jmp custom_loop
custom_delete:
    ldx custom_len
    beq custom_loop
    dex
    stx custom_len
    lda #0
    sta custom_host,x
    lda #20
    jsr CHROUT
    jmp custom_loop
custom_done:
    ldx custom_len
    beq custom_loop
    lda #0
    sta custom_host,x
    lda #<custom_host
    sta host
    lda #>custom_host
    sta host+1
    jmp dial_selected

disconnect:
    lda #0
    sta ACIA+2 ; drop DTR
    jsr delay
    lda #9
    sta ACIA+2
    jmp menu
quit:
    lda #0
    sta ACIA+2
    lda oldnmi
    sta $0318
    lda oldnmi+1
    sta $0319
    rts
nmi:
    pha
    txa
    pha
    lda ACIA+1
    sta carrier_status
    and #8
    bne long_skip_021
    lda carrier_status
    bmi done
    jmp chain
long_skip_021:
    lda ACIA
    ldx head
    inx
    cpx tail
    bne long_skip_022
    jmp full
long_skip_022:
    dex
    sta ring,x
    inx
    stx head
    txa
    sec
    sbc tail
    cmp #224
    bcs long_skip_023
    jmp done
long_skip_023:
    lda #1
    sta ACIA+2 ; RTS deasserted
    jmp done
full:
    lda #1
    sta overflow
done:
    pla
    tax
    pla
    rti
chain:
    pla
    tax
    pla
    jmp (oldnmi)
rx:
    ldx tail
    cpx head
    bne long_skip_024
    jmp empty
long_skip_024:
    lda ring,x
    inc tail
    pha
    lda head
    sec
    sbc tail
    cmp #128
    bcs :+
    lda #9
    sta ACIA+2
:
    pla
    sec
    rts
empty:
    clc
    rts
tx:
    pha
    ldx #0
    ldy #0
:
    lda ACIA+1
    sta carrier_status
    and #$10
    beq long_skip_025
    jmp send
long_skip_025:
    iny
    bne :-
    dex
    bne :-
    pla
    rts
send:
    pla
    sta ACIA
    rts
print:
    sta p
    stx p+1
    ldy #0
:
    lda (p),y
    beq :+
    jsr CHROUT
    iny
    bne :-
:
    rts
sendstr:
    sta p
    stx p+1
    ldy #0
nextsend:
    lda (p),y
    bne long_skip_026
    jmp endsend
long_skip_026:
    sty saved_y
    jsr tx
    ldy saved_y
    iny
    beq long_skip_027
    jmp nextsend
long_skip_027:
endsend:
    rts
connect:
    lda #<connecting
    ldx #>connecting
    jsr print
    lda head
    sta tail
    lda #0
    sta overflow
    ldx #0
initloop:
    stx cmdidx
    txa
    tay
    lda cmdlo,y
    ldx cmdhi,y
    jsr sendstr
    jsr response
    cmp #1
    beq long_skip_028
    jmp failed
long_skip_028:
    ldx cmdidx
    inx
    cpx #6
    beq long_skip_029
    jmp initloop
long_skip_029:
    ; Sample idle modem after initialization, before ATDT.
    lda ACIA+1
    sta carrier_status
    sta carrier_idle
    lda #<dial
    ldx #>dial
    jsr sendstr
    lda host
    ldx host+1
    jsr sendstr
    lda #13
    jsr tx
    jsr response
    cmp #2
    beq long_skip_030
    jmp failed
long_skip_030:
    ; CONNECT received: choose an active-low signal that changed.
    lda ACIA+1
    sta carrier_status
    eor #$ff
    and carrier_idle
    and #$60
    and #$20
    bne carrier_select
    lda carrier_status
    eor #$ff
    and carrier_idle
    and #$40
    bne carrier_select
    lda #$20 ; standard fallback
carrier_select:
    sta carrier_mask
    sec
    rts
failed:
    lda #<failure
    ldx #>failure
    jsr print
    jsr delay
    clc
    rts
; Collect CR/LF terminated modem lines. Ignore echo and blank lines.
response:
    lda #0
    sta seconds
    jsr RDTIM
    sta tick
    lda #0
    sta elapsed
    sta linelen
poll:
    jsr GETIN
    cmp #3
    bne long_skip_031
    jmp timeout
long_skip_031:
    jsr rx
    bcs long_skip_032
    jmp checktime
long_skip_032:
    cmp #13
    bne long_skip_033
    jmp poll
long_skip_033:
    cmp #10
    bne long_skip_034
    jmp lineend
long_skip_034:
    ldx linelen
    cpx #63
    bcc long_skip_035
    jmp poll
long_skip_035:
    sta line,x
    inc linelen
    jmp poll
lineend:
    lda linelen
    bne long_skip_036
    jmp poll
long_skip_036:
    lda #0
    sta linelen
    lda line
    cmp #'O'
    bne :+
    lda line+1
    cmp #'K'
    beq long_skip_037
    jmp poll
long_skip_037:
    lda #1
    rts
:
    cmp #'C'
    bne :+
    lda line+1
    cmp #'O'
    beq long_skip_038
    jmp poll
long_skip_038:
    lda #2
    rts
:
    cmp #'E'
    bne long_skip_039
    jmp timeout
long_skip_039:
    cmp #'N'
    bne long_skip_040
    jmp timeout
long_skip_040:
    cmp #'B'
    bne long_skip_041
    jmp timeout
long_skip_041:
checktime:
    jsr RDTIM
    cmp tick
    bne long_skip_042
    jmp poll
long_skip_042:
    sta tick
    inc elapsed
    beq long_skip_043
    jmp poll
long_skip_043:
    inc seconds
    lda seconds
    cmp #7
    bcs long_skip_044
    jmp poll
long_skip_044:
timeout:
    lda #0
    sta seconds
    rts
delay:
    ldx #0
    ldy #0
:
    dey
    bne :-
    dex
    bne :-
    rts
textmode:
    lda #0
    sta $d020
    sta $d021
    lda #1
    sta $0286
    lda $dd00
    ora #3
    sta $dd00
    lda #$14
    sta $d018
    lda #$1b
    sta $d011
    lda #$08
    sta $d016
    lda #4
    sta $0288
    lda #147
    jsr CHROUT
    rts
hires:
    jsr drcs_reset
    lda #0
    sta scroll_mode
    sta cancel_active
    sta reveal
    jsr hires_resume
    jsr clear
    lda #$50
    sta $4027
    rts
hires_resume:
    lda $dd02
    ora #3
    sta $dd02
    lda $dd00
    and #$fc
    ora #2
    sta $dd00
    lda #8
    sta $d018
    sta $d016
    lda #$3b
    sta $d011
    lda #0
    sta $d020
    sta $d021
    rts
; F8: keep parsing into hidden bitmap while local text is visible.
help_screen:
    jsr textmode
    lda #$16
    sta $d018
    lda #$0e
    jsr CHROUT
    lda #<help_text
    ldx #>help_text
    jsr help_print
    ldx #12
    ldy #0
    clc
    jsr $fff0
    lda host
    ldx host+1
    jsr help_print
    ldx #15
    ldy #0
    clc
    jsr $fff0
    lda #<help_footer
    ldx #>help_footer
    jsr help_print
    jsr help_status
    jsr RDTIM
    sta help_refresh
help_loop:
    jsr rx
    bcc :+
    jsr session_byte
:
    jsr session_time
    jsr flash_service
    jsr carrier_sample
    and carrier_mask
    ora carrier_lost
    beq :+
    lda head
    cmp tail
    bne :+
    lda #0
    sta online
    lda #$c0
    sta $4027
:
    lda overflow
    beq :+
    lda #$20
    sta $4027
:
    jsr RDTIM
    sec
    sbc help_refresh
    cmp #15
    bcc help_key
    jsr RDTIM
    sta help_refresh
    jsr help_status
help_key:
    jsr GETIN
    beq help_loop
    ; Consume dismissal key locally, including STOP.
    jmp hires_resume

; Accumulate elapsed seconds from the KERNAL 60 Hz jiffy clock.
session_time:
    lda online
    beq time_done
    jsr RDTIM
    tax
    sec
    sbc session_clock
    stx session_clock
    clc
    adc session_ticks
    bcc time_reduce
    ; Carry is not expected with regular servicing.
    lda #59
time_reduce:
    cmp #60
    bcc time_store
    sbc #60
    inc session_secs
    bne time_reduce
    inc session_secs+1
    jmp time_reduce
time_store:
    sta session_ticks
time_done:
    rts

help_status:
    ; Fixed rows, KERNAL PLOT: X=row, Y=column, carry clear.
    ldx #21
    ldy #0
    clc
    jsr $fff0
    lda #<status_online
    ldx #>status_online
    ldy online
    bne :+
    lda #<status_offline
    ldx #>status_offline
:
    jsr help_print
    jsr carrier_sample
    sta help_signals
    and #$20
    jsr help_signal
    lda #<status_dsr
    ldx #>status_dsr
    jsr help_print
    lda help_signals
    and #$40
    jsr help_signal
    lda #<status_source
    ldx #>status_source
    jsr help_print
    lda carrier_mask
    cmp #$40
    beq :+
    lda #<source_dcd
    ldx #>source_dcd
    jmp help_source_print
:
    lda #<source_dsr
    ldx #>source_dsr
help_source_print:
    jsr help_print
    lda #<status_time
    ldx #>status_time
    jsr help_print
    jsr help_elapsed
    lda #<status_rx
    ldx #>status_rx
    jsr help_print
    lda head
    sec
    sbc tail
    jsr hexbyte
    lda #<status_err
    ldx #>status_err
    jsr help_print
    lda overflow
    jsr hexbyte
    rts
help_signal:
    beq :+
    lda #'0'
    jmp CHROUT
:
    lda #'1'
    jmp CHROUT

; Format the 16-bit elapsed seconds as MM:SS (minutes expand past 99).
help_elapsed:
    lda session_secs
    sta elapsed_work
    lda session_secs+1
    sta elapsed_work+1
    lda #0
    sta elapsed_index
    sta elapsed_started
elapsed_next:
    ldx elapsed_index
    lda #0
    sta elapsed_digit
elapsed_subtract:
    lda elapsed_work
    sec
    sbc elapsed_div_lo,x
    tay
    lda elapsed_work+1
    sbc elapsed_div_hi,x
    bcc elapsed_emit
    sta elapsed_work+1
    sty elapsed_work
    inc elapsed_digit
    jmp elapsed_subtract
elapsed_emit:
    ; Suppress only the thousands and hundreds of minutes if zero.
    cpx #2
    bcs elapsed_print
    lda elapsed_digit
    ora elapsed_started
    beq elapsed_advance
elapsed_print:
    lda #1
    sta elapsed_started
    lda elapsed_digit
    clc
    adc #'0'
    jsr CHROUT
elapsed_advance:
    inc elapsed_index
    lda elapsed_index
    cmp #4
    bne :+
    lda #':'
    jsr CHROUT
:
    lda elapsed_index
    cmp #6
    bcc elapsed_next
    rts

hexbyte:
    pha
    lsr
    lsr
    lsr
    lsr
    jsr hex_digit
    pla
    and #15
hex_digit:
    tax
    lda hex_digits,x
    jmp help_char

; ASCII strings for the lowercase/uppercase KERNAL charset.
help_print:
    sta p
    stx p+1
    ldy #0
help_print_loop:
    lda (p),y
    beq help_print_done
    sty help_y
    jsr help_char
    ldy help_y
    iny
    bne help_print_loop
help_print_done:
    rts
help_char:
    cmp #$41
    bcc help_char_out
    cmp #$5b
    bcc help_upper
    cmp #$61
    bcc help_char_out
    cmp #$7b
    bcs help_char_out
    and #$df
    bne help_char_out
help_upper:
    ora #$80
help_char_out:
    jmp CHROUT

clear:
    lda $d011
    and #$7f
    pha
    and #$20
    beq clear_memory
    lda $d011
    and #$6f
    sta $d011
clear_memory:
    lda #0
    sta p
    lda #$60
    sta p+1
    ldy #0
    lda #0
:
    sta (p),y
    iny
    bne :-
    inc p+1
    ldx p+1
    cpx #$80
    bne :-
    lda #0
    ldx #0
:
    ; Erased cells are black G1 zone delimiters, not G0 text.
    lda #$80
    sta $4400,x
    sta $4500,x
    sta $4600,x
    sta $4700,x
    lda #0
    sta $4800,x
    sta $4900,x
    sta $4a00,x
    sta $4b00,x
    sta $4c00,x
    sta $4d00,x
    sta $4e00,x
    sta $4f00,x
    inx
    bne :-
    lda #$10
    ldx #0
:
    sta $4000,x
    sta $4100,x
    sta $4200,x
    sta $4300,x
    inx
    bne :-
    lda #$ff
    ldx #7
:
    sta $6138,x
    dex
    bpl :-
    jsr reset_attributes
    lda #0
    sta col
    sta state
    sta last
    sta flash_phase
    sta flash_ticks
    sta flash_pages
    sta row0_valid
    sta last_kind
    sta last_accent
    jsr RDTIM
    sta flash_clock
    lda #1
    sta row
    pla
    sta $d011
    rts

; Reset active drawing attributes, not the existing screen or session.
reset_attributes:
    lda #0
    sta mosaic
    sta bg
    sta nextbg
    sta sep
    sta inverse
    sta pending
    sta char_size
    sta flashing
    sta conceal
    sta conceal_pending
    sta next_conceal
    sta glyph_kind
    lda #$10
    sta fg
    rts

; G'1 DRCS subset: observed STUM2 CI header, 14 six-bit groups.
; State 14/15 designation, 16 US #, 17 header, 18 separator,
; 19 bitmap data. A non-data control terminates a download and is replayed.
drcs_dispatch:
    cpx #14
    bne :+
    lda byteval
    cmp #$20
    beq drcs_branch_1
    jmp drcs_standard
drcs_branch_1:
    lda #15
    sta state
    rts
drcs_standard:
    cmp #$63
    beq drcs_branch_2
    jmp drcs_return
drcs_branch_2:
    lda drcs_designator
    cmp #$29
    beq drcs_branch_3
    jmp drcs_return
drcs_branch_3:
    lda #0
    sta drcs_selected
drcs_return:
    rts
:
    cpx #15
    bne :+
    lda drcs_designator
    cmp #$29
    beq drcs_branch_4
    jmp drcs_return
drcs_branch_4:
    lda byteval
    cmp #$43
    beq drcs_branch_5
    jmp drcs_return
drcs_branch_5:
    lda #1
    sta drcs_selected
    rts
:
    cpx #16
    bne :+
    lda byteval
    cmp #$20
    beq drcs_branch_6
    jmp drcs_start_code
drcs_branch_6:
    lda #4
    sta drcs_header_left
    lda #17
    sta state
    rts
drcs_start_code:
    cmp #$21
    bcs drcs_branch_7
    jmp drcs_return
drcs_branch_7:
    cmp #$7f
    bcc drcs_branch_8
    jmp drcs_return
drcs_branch_8:
    sta drcs_code
    lda #18
    sta state
    rts
:
    cpx #17
    bne :+
    dec drcs_header_left
    bne drcs_branch_9
    jmp drcs_return
drcs_branch_9:
    lda #17
    sta state
    rts
:
    cpx #18
    beq drcs_branch_10
    jmp drcs_data
drcs_branch_10:
    lda byteval
    cmp #$30
    beq drcs_branch_11
    jmp drcs_replay
drcs_branch_11:
    jsr drcs_begin
    rts
drcs_data:
    lda byteval
    cmp #$30
    bne drcs_not_separator
    lda drcs_code
    cmp #$80
    bcs :+
    inc drcs_code
:
    jsr drcs_begin
    rts
drcs_not_separator:
    cmp #$40
    bcs drcs_branch_12
    jmp drcs_replay
drcs_branch_12:
    lda #19
    sta state
    lda drcs_groups
    cmp #14
    bcc drcs_branch_13
    jmp drcs_return
drcs_branch_13:
    inc drcs_groups
    lda byteval
    asl
    asl
    sta drcs_bits
    ldx #6
drcs_bit_loop:
    lda drcs_row
    cmp #10
    bcc drcs_branch_14
    jmp drcs_bit_done
drcs_branch_14:
    tay
    asl drcs_bits
    lda drcs_temp,y
    rol
    sta drcs_temp,y
    inc drcs_bitcount
    lda drcs_bitcount
    cmp #8
    bne :+
    lda #0
    sta drcs_bitcount
    inc drcs_row
:
    dex
    beq drcs_branch_15
    jmp drcs_bit_loop
drcs_branch_15:
drcs_bit_done:
    lda drcs_groups
    cmp #14
    beq drcs_branch_16
    jmp drcs_return2
drcs_branch_16:
    lda drcs_code
    cmp #$20
    bcs drcs_branch_17
    jmp drcs_return2
drcs_branch_17:
    cmp #$80
    bcc drcs_branch_18
    jmp drcs_return2
drcs_branch_18:
    sec
    sbc #$20
    sta drcs_index
    lsr
    lsr
    lsr
    lsr
    lsr
    clc
    adc #>drcs_font
    sta q+1
    lda drcs_index
    asl
    asl
    asl
    clc
    adc #<drcs_font
    sta q
    bcc :+
    inc q+1
:
    ldy #0
drcs_copy:
    ldx drcs_rows,y
    lda drcs_temp,x
    sta (q),y
    iny
    cpy #8
    beq drcs_branch_19
    jmp drcs_copy
drcs_branch_19:
drcs_return2:
    rts
drcs_replay:
    lda byteval
    jmp base
drcs_begin:
    lda #0
    sta drcs_groups
    sta drcs_row
    sta drcs_bitcount
    ldx #9
:
    sta drcs_temp,x
    dex
    bpl :-
    lda #19
    sta state
    rts
drcs_reset:
    lda #0
    sta drcs_selected
    ldx #0
:
    sta drcs_font,x
    sta drcs_font+$100,x
    sta drcs_font+$200,x
    inx
    bne :-
    rts
drcs_rows: .byte 0,1,3,4,5,6,8,9

parse:
    and #$7f
    bne :+
    rts
:
    sta byteval
    ldx state
    bne long_skip_045
    jmp base
long_skip_045:
    lda #0
    sta state
    cpx #14
    bcc :+
    jmp drcs_dispatch
:
    cpx #1
    bne long_skip_046
    jmp escape
long_skip_046:
    cpx #2
    bne long_skip_047
    jmp posrow
long_skip_047:
    cpx #3
    bne long_skip_048
    jmp poscol
long_skip_048:
    cpx #4
    bne long_skip_049
    jmp repeat
long_skip_049:
    cpx #6
    bne :+
    jmp g2_select
:
    cpx #7
    bne :+
    jmp g2_accent
:
    cpx #8
    bne :+
    lda byteval
    sta pro2_command
    lda #9
    sta state
    rts
:
    cpx #9
    bne :+
    jmp pro2_execute
:
    cpx #13
    bne :+
    lda byteval
    cmp #$72
    bne :+
    jmp pro_status
:
    cpx #10
    bne :+
    jmp csi_parse
:
    cpx #11
    bne :+
    lda byteval
    cmp #$20
    bne parse_done
    lda #12
    sta state
    rts
:
    cpx #12
    bne :+
    lda byteval
    cmp #$58
    bne mask_off
    lda #0
    beq mask_store
mask_off:
    cmp #$5f
    bne parse_done
    lda #1
mask_store:
    sta reveal
    lda #4
    sta flash_pages
    rts
:
    cpx #5
    bne parse_done
    dec skipbytes
    beq parse_done
    lda #5
    sta state
parse_done:
    rts

csi_parse:
    lda byteval
    cmp #$40
    bcs csi_final
    cmp #$30
    bcc csi_bad
    cmp #$3a
    bcs csi_bad
    and #15
    sta csi_digit
    lda csi_n
    cmp #25
    bcs csi_bad
    asl
    sta csi_tmp
    asl
    asl
    clc
    adc csi_tmp
    adc csi_digit
    sta csi_n
    jmp csi_more
csi_bad:
    lda #1
    sta csi_invalid
csi_more:
    lda #10
    sta state
    rts
csi_final:
    lda row
    bne :+
    rts
:
    lda csi_invalid
    bne csi_done
    lda byteval
    cmp #$4a
    bne :+
    lda csi_n
    cmp #2
    bne csi_done
    jmp clear_page
:
    lda csi_n
    bne :+
    inc csi_n
:
    lda byteval
    cmp #$41
    bne csi_b
    lda row
    cmp #2
    bcc csi_done
    dec row
    jmp csi_step
csi_b:
    cmp #$42
    bne csi_c
    lda row
    cmp #24
    bcs csi_done
    inc row
    jmp csi_step
csi_c:
    cmp #$43
    bne csi_d
    lda col
    cmp #39
    bcs csi_done
    inc col
    jmp csi_step
csi_d:
    cmp #$44
    bne csi_done
    lda col
    beq csi_done
    dec col
csi_step:
    dec csi_n
    bne :+
    rts
:
    jmp csi_final
csi_done:
    rts

posrow:
    lda byteval
    cmp #$23
    bne :+
    lda #16
    sta state
    rts
:
    lda row
    beq row0_saved
    lda byteval
    cmp #$40
    bne row0_saved
    lda row
    sta row0_context+0
    lda col
    sta row0_context+1
    lda mosaic
    sta row0_context+2
    lda sep
    sta row0_context+3
    lda fg
    sta row0_context+4
    lda bg
    sta row0_context+5
    lda inverse
    sta row0_context+6
    lda pending
    sta row0_context+7
    lda nextbg
    sta row0_context+8
    lda char_size
    sta row0_context+9
    lda flashing
    sta row0_context+10
    lda conceal
    sta row0_context+11
    lda conceal_pending
    sta row0_context+12
    lda next_conceal
    sta row0_context+13
    lda #1
    sta row0_valid
row0_saved:
    ; US starts a fresh attribute context, including G0.
    jsr reset_attributes
    lda byteval
    and #$3f
    cmp #25
    bcs :+
    sta row
    ; Explicit US to a page row abandons the saved status context.
    beq :+
    lda #0
    sta row0_valid
:
    lda #3
    sta state
    rts
poscol:
    lda byteval
    and #$3f
    cmp #41
    bcs :+
    cmp #0
    beq poscol_store
    sec
    sbc #1
poscol_store:
    sta col
    ; Recover the zone background from the destination cell.
    ldx row
    lda colorlo,x
    sta p
    lda colorhi,x
    sta p+1
    ldy col
    lda p+1
    clc
    adc #$04
    sta p+1
    lda (p),y
    and #$0f
    sta bg
:
    rts
repeat:
    lda byteval
    and #$3f
    sta count
:
    lda count
    beq :+
    lda last_kind
    sta glyph_kind
    lda last_accent
    sta accent_index
    lda last
    jsr draw
    dec count
    jmp :-
:
    rts
pro2_execute:
    lda byteval
    cmp #$43
    bne pro2_done
    lda pro2_command
    cmp #$69
    bne pro2_stop
    lda #1
    sta scroll_mode
    jmp pro_status
pro2_stop:
    cmp #$6a
    bne pro2_done
    lda #0
    sta scroll_mode
    jmp pro_status
pro2_done:
    rts
pro_status:
    lda #$1b
    jsr tx
    lda #$3a
    jsr tx
    lda #$73
    jsr tx
    lda scroll_mode
    asl
    ora #$40
    jmp tx
escape:
    lda byteval
    ; ESC $61: report US, row ($40+row), column ($41+col).
    ; tx clobbers X/Y; coordinates are loaded from memory after each call.
    cmp #$61
    bne :+
    lda #$1f
    jsr tx
    lda row
    ora #$40
    jsr tx
    lda col
    clc
    adc #$41
    jmp tx
:
    cmp #$5b
    bne :+
    lda #0
    sta csi_n
    sta csi_invalid
    lda #10
    sta state
    rts
:
    cmp #$23
    bne :+
    lda #11
    sta state
    rts
:
    lda byteval
    cmp #$39
    bne :+
    lda #13
    sta state
    rts
:
    cmp #$3a
    bne :+
    lda #8
    sta state
    rts
:
    lda byteval
    cmp #$39
    bcc :+
    cmp #$3c
    bcs :+
    sec
    sbc #$38
    sta skipbytes
    lda #5
    sta state
    rts
:
    cmp #$28
    beq designation
    cmp #$29
    bne :+
designation:
    sta drcs_designator
    lda #14
    sta state
    rts
:
    lda byteval
    cmp #$40
    bcc :+
    cmp #$48
    bcs :+
    and #7
    tax
    lda colors,x
    asl
    asl
    asl
    asl
    sta fg
    rts
:
    cmp #$48
    bne :+
    lda #1
    sta flashing
    rts
:
    cmp #$49
    bne :+
    lda #0
    sta flashing
    rts
:
    cmp #$4c
    bcc :+
    cmp #$50
    bcs :+
    and #3
    ; STUM 1B: ignore height-bearing size commands on rows 0 and 1.
    tax
    and #1
    beq @accept_size
    lda row
    cmp #2
    bcc @ignore_size
@accept_size:
    stx char_size
@ignore_size:
    rts
:
    cmp #$50
    bcc esc_other
    cmp #$58
    bcs esc_other
    and #7
    tax
    lda colors,x
    sta nextbg
    lda mosaic
    beq :+
    lda nextbg
    sta bg
    lda #0
    sta pending
    rts
:
    lda #1
    sta pending
    rts
esc_other:
    cmp #$58
    bne :+
    lda #1
    bne set_conceal
:
    cmp #$5f
    bne :+
    lda #0
set_conceal:
    sta next_conceal
    lda #1
    sta conceal_pending
    rts
:
    cmp #$5c
    bne :+
    lda #0
    sta inverse
    rts
:
    cmp #$5d
    bne :+
    lda #1
    sta inverse
    rts
:
    cmp #$5a
    bne :+
    lda #1
    sta sep
    rts
:
    cmp #$59
    bne :+
    lda #0
    sta sep
:
    rts
base:
    lda byteval
    cmp #$20
    bcs long_skip_050
    jmp control
long_skip_050:
base_printable:
    lda #0
    sta glyph_kind
    sta last_kind
    lda byteval
    sta last
    jmp draw
control:
    lda byteval
    cmp #$09
    bne ctl_next_0
    jmp advance
ctl_next_0:
    cmp #$08
    bne ctl_next_1
    jmp ctl_bs
ctl_next_1:
    cmp #$0b
    bne ctl_next_2
    jmp ctl_vt
ctl_next_2:
    cmp #$18
    bne ctl_next_3
    jmp cancel_line
ctl_next_3:
    ; Accept standard SS2 and alternate selector used by legacy services.
    cmp #$16
    beq @ss2
    cmp #$19
    bne ctl_next_4
@ss2:
    jmp ctl_g2
ctl_next_4:
    cmp #$1b
    bne ctl_next_5
    jmp ctl_esc
ctl_next_5:
    cmp #$1f
    bne ctl_next_6
    jmp ctl_us
ctl_next_6:
    cmp #$12
    bne ctl_next_7
    jmp ctl_rep
ctl_next_7:
    cmp #$0c
    bne ctl_next_8
    jmp ctl_clear
ctl_next_8:
    cmp #$0e
    bne ctl_next_9
    jmp ctl_so
ctl_next_9:
    cmp #$0f
    bne ctl_next_10
    jmp ctl_si
ctl_next_10:
    cmp #$0d
    bne ctl_next_11
    jmp ctl_cr
ctl_next_11:
    cmp #$0a
    bne ctl_next_12
    jmp down
ctl_next_12:
    cmp #$1e
    bne ctl_next_13
    jmp ctl_home
ctl_next_13:
    rts
ctl_bs:
    lda col
    bne bs_left
    lda #39
    sta col
    jmp ctl_vt
bs_left:
    dec col
    rts
ctl_vt:
    lda row
    beq vt_done
    cmp #1
    beq vt_edge
    dec row
vt_done:
    rts
vt_edge:
    lda scroll_mode
    beq vt_wrap
    jmp scroll_down
vt_wrap:
    lda #24
    sta row
    rts
ctl_g2:
    lda mosaic
    beq :+
    rts
:
    lda #6
    bne ctl_state

g2_select:
    lda byteval
    ldx #4
g2_find:
    cmp accent_codes,x
    beq g2_prefix
    dex
    bpl g2_find
    cmp #$20
    bcc g2_control
    lda #1
    bne g2_emit
g2_prefix:
    stx accent_index
    lda #7
    sta state
    rts
g2_accent:
    lda byteval
    cmp #$20
    bcc g2_control
    cmp #$7f
    bcs g2_fallback
    lda #2
    bne g2_emit
g2_fallback:
    lda #0
g2_emit:
    sta glyph_kind
    sta last_kind
    lda accent_index
    sta last_accent
    lda byteval
    sta last
    jmp draw
g2_control:
    jmp control
ctl_esc:
    lda #1
    bne ctl_state
ctl_us:
    lda #2
    bne ctl_state
ctl_rep:
    lda #4
ctl_state:
    sta state
    rts
ctl_clear:
    jsr clear_page
    jsr reset_attributes
    lda #0
    sta col
    sta state
    sta last
    sta last_kind
    sta last_accent
    sta row0_valid
    lda #1
    sta row
    rts

; Videotex page erase: preserve row 0, cursor and active attributes.
; Bitmap rows 1-24: $6140-$7f3f. Cell buffers: offsets 40-999.
clear_page:
    lda $d011
    and #$7f
    pha
    and #$6f
    sta $d011
    lda #0
    sta p
    lda #$61
    sta p+1
    ldy #$40
    lda #0
@bitmap:
    sta (p),y
    iny
    bne @bitmap
    inc p+1
    ldx p+1
    cpx #$7f
    bne @bitmap
@bitmap_tail:
    sta (p),y
    iny
    cpy #$40
    bne @bitmap_tail
    ldx #40
@cells_first:
    jsr clear_cell_first
    inx
    bne @cells_first
    ldx #0
@cells_middle:
    lda #$80
    sta $4500,x
    sta $4600,x
    lda #0
    sta $4900,x
    sta $4a00,x
    sta $4d00,x
    sta $4e00,x
    lda #$10
    sta $4100,x
    sta $4200,x
    inx
    bne @cells_middle
@cells_tail:
    lda #$80
    sta $4700,x
    lda #0
    sta $4b00,x
    sta $4f00,x
    lda #$10
    sta $4300,x
    inx
    cpx #232
    bne @cells_tail
    pla
    sta $d011
    rts

clear_cell_first:
    lda #$80
    sta $4400,x
    lda #0
    sta $4800,x
    sta $4c00,x
    lda #$10
    sta $4000,x
    rts
ctl_so:
    lda #1
    sta mosaic
    lda #0
    sta char_size
    sta inverse
    sta sep
    rts
ctl_si:
    lda #0
    sta sep
    sta mosaic
    rts
ctl_cr:
    lda #0
    sta col
    rts
ctl_home:
    jsr reset_attributes
    lda #1
    sta row
    lda #0
    sta row0_valid ; RS leaves row 0 without restoring its saved context.
    sta col
    rts

down:
    lda row
    bne down_normal
    lda row0_valid
    beq down_normal
    lda row0_context+0
    sta row
    lda row0_context+1
    sta col
    lda row0_context+2
    sta mosaic
    lda row0_context+3
    sta sep
    lda row0_context+4
    sta fg
    lda row0_context+5
    sta bg
    lda row0_context+6
    sta inverse
    lda row0_context+7
    sta pending
    lda row0_context+8
    sta nextbg
    lda row0_context+9
    sta char_size
    lda row0_context+10
    sta flashing
    lda row0_context+11
    sta conceal
    lda row0_context+12
    sta conceal_pending
    lda row0_context+13
    sta next_conceal
    lda #0
    sta row0_valid
    rts
down_normal:
    inc row
    lda row
    cmp #25
    bcc :+
    lda scroll_mode
    beq down_wrap
    lda #24
    sta row
    jmp scroll_up
down_wrap:
    lda #1
    sta row
:
    rts
; Scroll only rows 1..24. Row 0 and local indicator are preserved.
; Pause incoming traffic during the synchronous copy; NMI remains enabled.
scroll_up:
    lda #1
    sta scroll_dir
    lda #1
    sta scroll_dst
    lda #2
    sta scroll_src
    jmp scroll_begin
scroll_down:
    lda #0
    sta scroll_dir
    lda #24
    sta scroll_dst
    lda #23
    sta scroll_src
scroll_begin:
    lda #1
    sta ACIA+2
scroll_row:
    ldx scroll_src
    lda bitmaplo,x
    sta scroll_read+1
    sta scroll_read_tail+1
    lda bitmaphi,x
    sta scroll_read+2
    clc
    adc #1
    sta scroll_read_tail+2
    ldx scroll_dst
    lda bitmaplo,x
    sta scroll_write+1
    sta scroll_write_tail+1
    lda bitmaphi,x
    sta scroll_write+2
    clc
    adc #1
    sta scroll_write_tail+2
    ldy #0
scroll_bitmap:
scroll_read:
    lda $ffff,y
scroll_write:
    sta $ffff,y
    iny
    bne scroll_bitmap
    ldy #63
scroll_bitmap_tail:
scroll_read_tail:
    lda $ffff,y
scroll_write_tail:
    sta $ffff,y
    dey
    bpl scroll_bitmap_tail
    ldx scroll_src
    lda colorlo,x
    sta p
    lda colorhi,x
    sta p+1
    ldx scroll_dst
    lda colorlo,x
    sta q
    lda colorhi,x
    sta q+1
    ldx #4
scroll_plane:
    ldy #39
scroll_plane_byte:
    lda (p),y
    sta (q),y
    dey
    bpl scroll_plane_byte
    lda p+1
    clc
    adc #4
    sta p+1
    lda q+1
    clc
    adc #4
    sta q+1
    dex
    bne scroll_plane
    lda scroll_dir
    beq scroll_prev
    inc scroll_src
    inc scroll_dst
    lda scroll_dst
    cmp #24
    beq scroll_blank
    jmp scroll_row
scroll_prev:
    dec scroll_src
    dec scroll_dst
    lda scroll_dst
    cmp #1
    beq scroll_blank
    jmp scroll_row
scroll_blank:
    ldx scroll_dst
    lda bitmaplo,x
    sta p
    lda bitmaphi,x
    sta p+1
    ldy #0
    lda #0
scroll_blank_page:
    sta (p),y
    iny
    bne scroll_blank_page
    inc p+1
    ldy #63
scroll_blank_tail:
    sta (p),y
    dey
    bpl scroll_blank_tail
    ldx scroll_dst
    lda colorlo,x
    sta p
    lda colorhi,x
    sta p+1
    ldx #4
scroll_blank_plane:
    ldy #39
    lda #0
    ; Second plane holds zone metadata; blank cells delimit black.
    cpx #3
    bne :+
    lda #$80
:
scroll_blank_byte:
    sta (p),y
    dey
    bpl scroll_blank_byte
    lda p+1
    clc
    adc #4
    sta p+1
    dex
    bne scroll_blank_plane
    lda head
    sec
    sbc tail
    cmp #128
    bcs scroll_done
    lda #9
    sta ACIA+2
scroll_done:
    rts

cancel_line:
    ; Render spaces with the active character set and attributes.
    ; Keep pending zone state and prevent advance from wrapping rows.
    lda col
    sta saved_col
    lda row
    sta saved_row
    lda #1
    sta cancel_active
cancel_next:
    lda #0
    sta glyph_kind
    lda #$20
    jsr draw
    lda col
    bne cancel_next
    lda #0
    sta cancel_active
    lda saved_col
    sta col
    lda saved_row
    sta row
    rts

draw:
    sta glyph
    lda cancel_active
    beq :+
    jmp conceal_ready_cancel
:
    lda mosaic
    bne conceal_commit
    lda glyph_kind
    bne conceal_ready
    lda glyph
    cmp #$20
    bne conceal_ready
conceal_commit:
    lda conceal_pending
    beq conceal_ready
    lda next_conceal
    sta conceal
    lda #0
    sta conceal_pending
conceal_ready:
    lda pending
    beq :+
    lda mosaic
    bne commit_bg
    lda glyph_kind
    bne :+
    lda glyph
    cmp #$20
    bne :+
commit_bg:
    lda nextbg
    sta bg
    lda #0
    sta pending
:

conceal_ready_cancel:
    ; Ordinary G0 text does not establish a serial background zone.
    ; Resolve from the cell to its left when replacing a delimiter.
    ; Keep pending ESC background/concealment for the next delimiter.
    lda cancel_active
    ora mosaic
    bne @font_select
    lda glyph_kind
    bne @inherit
    lda glyph
    cmp #$20
    beq @font_select
@inherit:
    jsr inherit_zone
@font_select:
    lda glyph_kind
    beq :+
    jmp supplementary_glyph
:
    lda mosaic
    bne long_skip_054
    jmp textglyph
long_skip_054:
    lda drcs_selected
    beq standard_mosaic
    lda glyph
    sec
    sbc #$20
    sta glyphindex
    lda #<drcs_font
    sta q
    lda #>drcs_font
    sta q+1
    jmp offset
standard_mosaic:
    lda glyph
    and #$1f
    sta glyphindex
    lda glyph
    and #$40
    beq :+
    lda glyphindex
    ora #32
    sta glyphindex
:
    lda #<font
    sta q
    lda #>font
    ldx sep
    beq :+
    clc
    adc #2
:
    sta q+1
    jmp offset
textglyph:
    lda glyph
    sec
    sbc #$20
    sta glyphindex
    lda #<g0
    sta q
    lda #>g0
    sta q+1
    jmp offset
supplementary_glyph:
    lda glyph
    sec
    sbc #$20
    sta glyphindex
    lda glyph_kind
    cmp #2
    beq accent_font
    lda #<g2_font
    sta q
    lda #>g2_font
    sta q+1
    jmp offset
accent_font:
    ldx accent_index
    lda accent_lo,x
    sta q
    lda accent_hi,x
    sta q+1
offset:
    lda glyphindex
    lsr
    lsr
    lsr
    lsr
    lsr
    clc
    adc q+1
    sta q+1
    lda glyphindex
    asl
    asl
    asl
    clc
    adc q
    sta q
    bcc :+
    inc q+1
:
    ; Size bits: bit 0 height, bit 1 width. G1 is normal size.
    lda #0
    sta effective_size
    lda glyph_kind
    bne size_text
    lda mosaic
    bne size_ready
size_text:
    lda char_size
    ; Never render a lower half alone at the top of the page.
    ldx row
    cpx #2
    bcs :+
    and #1
    beq :+
    lda #0
    beq @store_size
:
    lda char_size
@store_size:
    sta effective_size
size_ready:
    ; Keep bg as the logical inherited zone color.  The compatibility
    ; override affects only the rendered color (including scaled halves),
    ; not the delimiter metadata or the subsequent zone propagation.
.if RELAXED_G0_BG
    lda cancel_active
    ora mosaic
    bne @logical_bg
    lda pending
    beq @logical_bg
    ; A pending background on ordinary G0 text is a compatibility
    ; extension: do not consume it before the next valid delimiter.
    lda nextbg
    jmp @combine_fg
@logical_bg:
    lda bg
@combine_fg:
.else
    lda bg
.endif
    ora fg
    ldx inverse
    beq :+
    ldx glyph_kind
    bne reverse_text
    ldx mosaic
    bne :+
reverse_text:
    pha
    asl
    asl
    asl
    asl
    sta color_tmp
    pla
    lsr
    lsr
    lsr
    lsr
    ora color_tmp
:
    sta render_color
    lda row
    sta draw_row
    lda col
    sta draw_col
    lda #0
    sta half_x
    sta half_y
    lda effective_size
    and #1
    beq bottom_cells
    lda cancel_active
    bne bottom_cells ; CAN is confined to the addressed row
    lda row
    cmp #2
    bcc bottom_cells
    dec draw_row
    jsr render_pair
    inc draw_row
bottom_cells:
    lda effective_size
    and #1
    sta half_y
    jsr render_pair
    jsr zone_propagate
    lda effective_size
    and #2
    beq :+
    lda col
    cmp #39
    beq :+
    inc col
:
    jmp advance

; Resolve the zone immediately preceding the cursor, including concealment.
; At the left margin there is no preceding delimiter (default black).
inherit_zone:
    ldy col
    bne :+
    lda #0
    sta bg
    sta conceal
    rts
:
    dey
    ldx row
    lda colorlo,x
    sta p
    lda colorhi,x
    clc
    adc #4
    sta p+1
    lda (p),y
    and #$0f
    sta bg
    lda p+1
    clc
    adc #8
    sta p+1
    lda (p),y
    and #2
    sta conceal
    rts

; Recompute the suffix of a normal-size zone after a cell write.
; $4400 metadata: bit 7 G1 delimiter, bit 6 G0 space delimiter,
; bit 5 inverse, low nibble effective background. Stop at next delimiter.
; Also handle replacement of a delimiter by ordinary G0 text.
; CAN and scaled-cell ownership remain separate limitations.
zone_propagate:
    lda cancel_active
    ora effective_size
    beq :+
    rts
:
    ldx row
    lda colorlo,x
    sta p
    lda colorhi,x
    clc
    adc #4
    sta p+1
    ldy col
zone_next:
    iny
    cpy #40
    bcs zone_done
    lda row
    bne :+
    cpy #39
    beq zone_done
:
    lda (p),y
    and #$c0
    bne zone_done
    lda (p),y
    and #$f0
    ora bg
    sta (p),y
    and #$20
    sta zone_reverse
    lda p+1
    clc
    adc #4
    sta p+1
    lda zone_reverse
    bne zone_rev_color
    lda (p),y
    and #$f0
    ora bg
    jmp zone_color
zone_rev_color:
    lda bg
    asl
    asl
    asl
    asl
    sta zone_tmp
    lda (p),y
    and #$0f
    ora zone_tmp
zone_color:
    sta (p),y
    sta render_color
    lda p+1
    clc
    adc #4
    sta p+1
    lda (p),y
    and #$fd
    ldx conceal
    beq :+
    ora #2
:
    sta (p),y
    tax
    jsr visibility
    pha
    lda p+1
    sec
    sbc #12
    sta p+1
    pla
    sta (p),y
    lda p+1
    clc
    adc #4
    sta p+1
    jmp zone_next
zone_done:
    rts

render_pair:
    lda #0
    sta half_x
    jsr render_cell
    lda effective_size
    and #2
    beq pair_done
    lda draw_col
    cmp #39
    beq pair_done
    inc draw_col
    inc half_x
    jsr render_cell
    dec draw_col
pair_done:
    rts

render_cell:
    lda draw_row
    cmp #0
    bne :+
    lda draw_col
    cmp #39
    bne :+
    rts
:
    ldx draw_row
    lda bitmaplo,x
    sta p
    lda bitmaphi,x
    sta p+1
    lda draw_col
    lsr
    lsr
    lsr
    lsr
    lsr
    clc
    adc p+1
    sta p+1
    lda draw_col
    asl
    asl
    asl
    clc
    adc p
    sta p
    bcc :+
    inc p+1
:
    lda effective_size
    bne scaled_pixels
    ldy #7
:
    lda (q),y
    sta (p),y
    dey
    bpl :-
    jmp pixel_done
scaled_pixels:
    ldx #0
pixel_loop:
    txa
    ldy effective_size
    beq source_row
    pha
    tya
    and #1
    beq normal_height
    pla
    lsr
    ldy half_y
    beq source_row
    ora #4
    jmp source_row
normal_height:
    pla
source_row:
    tay
    lda (q),y
    sta pixel_byte
    lda effective_size
    and #2
    beq store_plain
    lda pixel_byte
    ldy half_x
    bne :+
    lsr
    lsr
    lsr
    lsr
:
    and #15
    tay
    lda expand_nibble,y
    jmp write_pixel
store_plain:
    lda pixel_byte
write_pixel:
    stx pixel_index
    ldy pixel_index
    sta (p),y
    inx
    cpx #8
    bne pixel_loop
pixel_done:
    ldx draw_row
    lda colorlo,x
    sta p
    lda colorhi,x
    sta p+1
    ldy draw_col
    lda render_color
    sta (p),y
    lda p+1
    clc
    adc #4
    sta p+1
    lda bg
    ldx mosaic
    beq zone_text
    ora #$80
    bne zone_write
zone_text:
    ldx glyph_kind
    bne zone_inverse
    ldx glyph
    cpx #$20
    bne zone_inverse
    ora #$40
zone_inverse:
    ldx inverse
    beq zone_write
    ora #$20
zone_write:
    sta (p),y
    lda p+1
    clc
    adc #4
    sta p+1
    ; Original color in $4800, flags in $4c00. Both survive hiding.
    lda render_color
    sta (p),y
    lda p+1
    clc
    adc #4
    sta p+1
    lda flashing
    and #1
    ldx conceal
    beq :+
    ora #2
:
    sta (p),y
    tax
    jsr visibility
    pha
    lda p+1
    sec
    sbc #12
    sta p+1
    pla
    sta (p),y
    rts

; X = flags, render_color = original. Preserve Y.
visibility:
    txa
    and #2
    beq visibility_flash
    lda reveal
    beq visibility_hide
visibility_flash:
    txa
    and #1
    beq visibility_show
    lda flash_phase
    beq visibility_show
visibility_hide:
    lda render_color
    and #15
    sta color_tmp
    asl
    asl
    asl
    asl
    ora color_tmp
    rts
visibility_show:
    lda render_color
    rts

; CTRL+R toggles local reveal, without sending a byte to the server.
toggle_reveal:
    lda reveal
    eor #1
    sta reveal
    lda #4
    sta flash_pages
    rts

; KERNAL jiffy clock, roughly half-second phases. Scan one page
; per service call, avoiding a long blocking full-screen redraw.
flash_service:
    jsr RDTIM
    cmp flash_clock
    beq flash_scan
    sec
    sbc flash_clock
    pha
    jsr RDTIM
    sta flash_clock
    pla
    clc
    adc flash_ticks
    cmp #60
    bcc flash_save
    lda flash_phase
    eor #1
    sta flash_phase
    lda #4
    sta flash_pages
    lda #0
flash_save:
    sta flash_ticks
flash_scan:
    lda flash_pages
    beq flash_done
    sec
    sbc #1
    sta flash_pages
    clc
    adc #$48
    sta flash_read+2
    clc
    adc #4
    sta flag_read+2
    sec
    sbc #12
    sta flash_write+2
    ldy #0
flash_loop:
flag_read:
    lda $4c00,y
    beq flash_next
    tax
flash_read:
    lda $4800,y
    sta render_color
    jsr visibility
flash_write:
    sta $4000,y
flash_next:
    iny
    bne flash_loop
flash_done:
    rts

advance:
    inc col
    lda col
    cmp #40
    bcc :+
    lda #0
    sta col
    lda cancel_active
    bne :+
    jsr down
:
    rts
.segment "RODATA"
key_codes: .byte $0d,$85,$89,$86,$8a,$87,$8b,$88,$14,$91,$11
key_values: .byte $41,$46,$42,$44,$48,$43,$45,$49,$47,$42,$48
elapsed_div_lo: .byte <60000,<6000,<600,<60,<10,<1
elapsed_div_hi: .byte >60000,>6000,>600,>60,>10,>1
hex_digits: .byte "0123456789ABCDEF"
help_text: .byte "MinitelC64 - Key help",13,13
    .byte "RETURN  ENVOI       F1 SOMMAIRE",13
    .byte "F2 RETOUR           F3 GUIDE",13
    .byte "F4 SUITE            F5 REPETITION",13
    .byte "F6 ANNULATION       F7 CONNEXION/FIN",13
    .byte "DEL CORRECTION      F8 LOCAL HELP",13
    .byte "UP RETOUR / DOWN SUITE",13
    .byte "CTRL+R REVEAL / HIDE",13
    .byte "STOP: DISCONNECT",13
    .byte 0
help_footer: .byte "ACIA $DE00 / 9600 BPS / 8N1",13
    .byte "RTS/CTS - NMI RX - HIRES",13,13
    .byte "Press any key to return",0
status_online: .byte "CONNECTED     DCD: ",0
status_offline: .byte "DISCONNECTED  DCD: ",0
status_dsr: .byte " DSR: ",0
status_source: .byte " SRC: ",0
source_dcd: .byte "DCD",0
source_dsr: .byte "DSR",0
status_time: .byte 13,"Session time: ",0
status_rx: .byte 13,"RX queued (hex): ",0
status_err: .byte 13,"RX overflow: ",0
menu_text: .byte 147,"MINITELC64 V0.2.5",13,13,"1 MINIPAVI",13,"2 PAVI 3617",13,"3 RETROCAMPUS",13,"4 GLASSTTY",13,"5 CUSTOM ADDRESS",13,13,"Q QUIT",13,13,"F1 MENU  F2 BACK  F3 GUIDE",13,"F4 NEXT  F5 REPEAT  F6 CANCEL",13,"F7 CNX/FIN  DEL CORRECTION",13,"RETURN SEND  STOP DISCONNECT",13,"F8 HELP / CONNECTION STATUS",13,0
prompt: .byte 13,"HOST:PORT? ",0
connecting: .byte 13,"CONNECTING...",13,0
failure: .byte 13,"CONNECTION FAILED",13,0
h1: .byte "go.minipavi.fr:516",0
h2: .byte "pavi.3617.fr:3617",0
h3: .byte "bbs.retrocampus.com:1651",0
h4: .byte "glasstty.com:6502",0
hostslo: .byte <h1,<h2,<h3,<h4
hostshi: .byte >h1,>h2,>h3,>h4
c0: .byte "AT",13,0
c1: .byte "ATZ",13,0
c2: .byte "ATE0",13,0
c3: .byte "ATV1",13,0
c4: .byte "ATQ0",13,0
c5: .byte "AT&C1",13,0
cmdlo: .byte <c0,<c1,<c2,<c3,<c4,<c5
cmdhi: .byte >c0,>c1,>c2,>c3,>c4,>c5
dial: .byte "ATDT",0
expand_nibble: .byte $00,$03,$0c,$0f,$30,$33,$3c,$3f,$c0,$c3,$cc,$cf,$f0,$f3,$fc,$ff
colors: .byte 0,2,5,7,6,4,3,1
bitmaplo: .repeat 25,I
.byte <($6000+I*320)
.endrepeat
bitmaphi: .repeat 25,I
.byte >($6000+I*320)
.endrepeat
colorlo: .repeat 25,I
.byte <($4000+I*40)
.endrepeat
colorhi: .repeat 25,I
.byte >($4000+I*40)
.endrepeat
font: .incbin "build/font.bin"
g0: .incbin "g0.bin"
accent_codes: .byte $41,$42,$43,$48,$4b
accent_lo: .byte <accent0,<accent1,<accent2,<accent3,<accent4
accent_hi: .byte >accent0,>accent1,>accent2,>accent3,>accent4
g2_font: .incbin "build/g2.bin",0,768
accent0: .incbin "build/g2.bin",768,768
accent1: .incbin "build/g2.bin",1536,768
accent2: .incbin "build/g2.bin",2304,768
accent3: .incbin "build/g2.bin",3072,768
accent4: .incbin "build/g2.bin",3840,768
.segment "BSS"
oldnmi: .res 2
head: .res 1
tail: .res 1
ring: .res 256
overflow: .res 1
online: .res 1
host: .res 2
saved_y: .res 1
cmdidx: .res 1
tick: .res 1
elapsed: .res 1
seconds: .res 1
linelen: .res 1
line: .res 64
row: .res 1
col: .res 1
state: .res 1
mosaic: .res 1
sep: .res 1
fg: .res 1
bg: .res 1
byteval: .res 1
last: .res 1
count: .res 1
glyph: .res 1
glyphindex: .res 1

key_suffix: .res 1
skipbytes: .res 1
custom_host: .res 64
custom_len: .res 1
custom_key: .res 1

inverse: .res 1
pending: .res 1
nextbg: .res 1
color_tmp: .res 1
saved_col: .res 1
saved_row: .res 1

char_size: .res 1
flashing: .res 1
flash_phase: .res 1
flash_ticks: .res 1
flash_clock: .res 1
flash_pages: .res 1
effective_size: .res 1
render_color: .res 1
draw_row: .res 1
draw_col: .res 1
half_x: .res 1
half_y: .res 1
pixel_byte: .res 1
pixel_index: .res 1

session_secs: .res 2
session_ticks: .res 1
session_clock: .res 1
elapsed_work: .res 2
elapsed_index: .res 1
elapsed_digit: .res 1
elapsed_started: .res 1
help_refresh: .res 1
help_y: .res 1
carrier_clock: .res 1
carrier_status: .res 1
carrier_idle: .res 1
carrier_mask: .res 1
help_signals: .res 1
carrier_lost: .res 1
fin_pending: .res 1
carrier_match: .res 1

conceal: .res 1
conceal_pending: .res 1
next_conceal: .res 1
reveal: .res 1
glyph_kind: .res 1
last_kind: .res 1
accent_index: .res 1
last_accent: .res 1

scroll_mode: .res 1
pro2_command: .res 1
scroll_dir: .res 1
scroll_src: .res 1
scroll_dst: .res 1
cancel_active: .res 1

csi_n: .res 1
csi_invalid: .res 1
csi_digit: .res 1
csi_tmp: .res 1

zone_reverse: .res 1
zone_tmp: .res 1

row0_context: .res 14
row0_valid: .res 1

; Downloadable G1 glyph cache
drcs_selected: .res 1
drcs_designator: .res 1
drcs_header_left: .res 1
drcs_code: .res 1
drcs_groups: .res 1
drcs_row: .res 1
drcs_bitcount: .res 1
drcs_bits: .res 1
drcs_index: .res 1
drcs_temp: .res 10
drcs_font: .res 768
