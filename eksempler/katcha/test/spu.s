# SPU-test: upload to ADPCM-blokke (firkantbølge), spil dem på stemme 0 og
# vent på ENDX. r4 = ENDX, r5 = kurven bagefter (0 = stemmen er færdig),
# r6 = højeste kurve set undervejs. Med LOOP=1 gentages lyden for evigt.
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x1f80
	li    $2, 0xc000
	sh    $2, 0x1daa($1)      # SPUCNT: tændt, ikke mute
	li    $2, 0x3fff
	sh    $2, 0x1d80($1)      # hovedvolumen
	sh    $2, 0x1d82($1)
	li    $2, 0x200
	sh    $2, 0x1da6($1)      # overførsel til 0x1000
	la    $8, data
	li    $9, 16              # 32 bytes = 16 halvord
1:	lhu   $2, 0($8)
	addiu $8, $8, 2
	sh    $2, 0x1da8($1)
	addiu $9, $9, -1
	bne   $9, $0, 1b
	nop
	li    $2, 0x3fff
	sh    $2, 0x1c00($1)      # stemme 0: volumen
	sh    $2, 0x1c02($1)
	li    $2, 0x1000
	sh    $2, 0x1c04($1)      # tonehøjde 44100 Hz
	li    $2, 0x200
	sh    $2, 0x1c06($1)      # start 0x1000
	li    $2, 0x000f
	sh    $2, 0x1c08($1)      # ADSR: hurtigt attack, sustain-niveau max
	sh    $0, 0x1c0a($1)
	li    $2, 1
	sh    $2, 0x1d88($1)      # key on
	li    $6, 0
2:	lhu   $5, 0x1c0c($1)
	nop
	sltu  $7, $6, $5
	beq   $7, $0, 3f
	nop
	move  $6, $5
3:	lhu   $4, 0x1d9c($1)
	nop
	andi  $4, $4, 1
	beq   $4, $0, 2b
	nop
	lhu   $5, 0x1c0c($1)
	nop
	break
	nop
	.align 4
data:
	.byte 0x04, 0x00          # skift 4, filter 0, ingen flag
	.byte 0x77,0x77,0x77,0x77,0x77,0x77,0x77,0x99,0x99,0x99,0x99,0x99,0x99,0x99
	.byte 0x04
.ifdef LOOP
	.byte 0x03                # slut + gentag
.else
	.byte 0x01                # slut
.endif
	.byte 0x77,0x77,0x77,0x77,0x77,0x77,0x77,0x99,0x99,0x99,0x99,0x99,0x99,0x99
