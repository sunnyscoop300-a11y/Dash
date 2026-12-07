# MDEC-test: status før, under og efter en kommando (skaleringstabel, 32 ord).
# r4 = status før, r5 = status midt i (optaget), r6 = status efter
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x1f80
	lui   $2, 0x8000
	sw    $2, 0x1824($1)      # nulstil
	lui   $2, 0x6000
	sw    $2, 0x1824($1)      # DMA ind og ud til
	lw    $4, 0x1824($1)
	lui   $2, 0x6000
	sw    $2, 0x1820($1)      # kommando 3: skaleringstabel
	li    $3, 16
1:	sw    $0, 0x1820($1)
	addiu $3, $3, -1
	bne   $3, $0, 1b
	nop
	lw    $5, 0x1824($1)
	li    $3, 16
2:	sw    $0, 0x1820($1)
	addiu $3, $3, -1
	bne   $3, $0, 2b
	nop
	lw    $6, 0x1824($1)
	nop
	break
	nop
