# IRQ-test: tæller VBlank-afbrydelser i r3 og stopper ved 5.
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x1f80
	li    $2, 1
	sw    $2, 0x1074($1)      # I_MASK: VBlank
	li    $3, 0
	lui   $2, 0x0040
	ori   $2, $2, 0x0401      # BEV, IM2, IEc
	mtc0  $2, $12
	li    $5, 5
1:	bne   $3, $5, 1b
	addiu $4, $4, 1           # delay slot: travl løkke
	break
	nop

	.org 0x180
handler:
	mfc0  $26, $14            # EPC
	sw    $0, 0x1070($1)      # kvittér I_STAT
	addiu $3, $3, 1
	jr    $26
	rfe
