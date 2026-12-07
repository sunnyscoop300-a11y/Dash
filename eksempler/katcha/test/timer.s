# Timer-test: timer 2 med afbrydelse ved mål 1000 UDEN nulstilling ved målet
# (mode 0x10 + gentag 0x40). Tæller afbrydelser i r3 og stopper ved 3.
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x1f80
	li    $2, 0x40
	sw    $2, 0x1074($1)      # I_MASK: timer 2
	li    $2, 1000
	sw    $2, 0x1128($1)      # mål
	li    $2, 0x50
	sw    $2, 0x1124($1)      # mode: afbrydelse ved mål, gentag
	li    $3, 0
	lui   $2, 0x0040
	ori   $2, $2, 0x0401
	mtc0  $2, $12
	li    $5, 3
1:	bne   $3, $5, 1b
	nop
	break
	nop

	.org 0x180
handler:
	mfc0  $26, $14
	sw    $0, 0x1070($1)
	addiu $3, $3, 1
	jr    $26
	rfe
