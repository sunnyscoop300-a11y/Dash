	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x8000
	lui   $2, 0x0010          # 1M runder × 5 instruktioner
1:	lw    $3, 0($1)
	addiu $3, $3, 1
	sw    $3, 0($1)
	addiu $2, $2, -1
	bne   $2, $0, 1b
	nop
	break
	nop
