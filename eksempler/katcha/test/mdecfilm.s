# MDEC-film-test: IDCT-tabel, kvantisering og én makroblok (15-bit).
# Y = 40, Cr = 40, Cb = 0 → hver pixel 0x563c. r4 = første ord, r5 = sidste ord,
# r6 = status bagefter (tom ud-fifo).
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x1f80
	lui   $2, 0x8000
	sw    $2, 0x1824($1)
	lui   $2, 0x6000
	sw    $2, 0x1820($1)       # kommando 3: IDCT-tabel
	la    $8, skala
	li    $9, 32
1:	lw    $2, 0($8)
	addiu $8, $8, 4
	sw    $2, 0x1820($1)
	addiu $9, $9, -1
	bne   $9, $0, 1b
	nop
	lui   $2, 0x4000
	ori   $2, $2, 1
	sw    $2, 0x1820($1)       # kommando 2: kvantisering (Y + farve)
	la    $8, kvant
	li    $9, 32
2:	lw    $2, 0($8)
	addiu $8, $8, 4
	sw    $2, 0x1820($1)
	addiu $9, $9, -1
	bne   $9, $0, 2b
	nop
	lui   $2, 0x3800
	ori   $2, $2, 6
	sw    $2, 0x1820($1)       # kommando 1: afkod, 15-bit, uden fortegn
	la    $8, film
	li    $9, 6
3:	lw    $2, 0($8)
	addiu $8, $8, 4
	sw    $2, 0x1820($1)
	addiu $9, $9, -1
	bne   $9, $0, 3b
	nop
	lw    $4, 0x1820($1)       # første to pixels
	li    $9, 126
4:	lw    $2, 0x1820($1)
	addiu $9, $9, -1
	bne   $9, $0, 4b
	nop
	lw    $5, 0x1820($1)       # sidste to pixels
	lw    $6, 0x1824($1)
	nop
	break
	nop
	.align 4
skala:
	.word 0x5a825a82
	.word 0x5a825a82
	.word 0x5a825a82
	.word 0x5a825a82
	.word 0x6a6e7d8a
	.word 0x18f9471d
	.word 0xb8e3e707
	.word 0x82769592
	.word 0x30fc7642
	.word 0x89becf04
	.word 0xcf0489be
	.word 0x764230fc
	.word 0xe7076a6e
	.word 0xb8e38276
	.word 0x7d8a471d
	.word 0x959218f9
	.word 0xa57e5a82
	.word 0x5a82a57e
	.word 0xa57e5a82
	.word 0x5a82a57e
	.word 0x8276471d
	.word 0x6a6e18f9
	.word 0xe7079592
	.word 0xb8e37d8a
	.word 0x89be30fc
	.word 0xcf047642
	.word 0x7642cf04
	.word 0x30fc89be
	.word 0xb8e318f9
	.word 0x82766a6e
	.word 0x95927d8a
	.word 0xe707471d
kvant:
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
	.word 0x02020202
film:
	.word 0xfe0004a0
	.word 0xfe000400
	.word 0xfe0004a0
	.word 0xfe0004a0
	.word 0xfe0004a0
	.word 0xfe0004a0
