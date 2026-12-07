# XA-test: Setmode 0xC0 (XA + dobbelt fart), Setloc 00:02:20, ReadS.
# Lydsektor 20 skal gå til lydchippen; første INT1 er datasektor 21.
# r4 = de første 4 data-bytes ("KATC")
	.set noreorder
	.set noat
	.text
	.globl _start
	.macro waitint want
1:	lbu   $2, 0x1803($1)
	nop
	andi  $2, $2, 7
	li    $3, \want
	bne   $2, $3, 1b
	nop
	.endm
	.macro ack
	li    $2, 0x1f
	sb    $2, 0x1803($1)
	.endm
	.macro cmd c
	sb    $0, 0x1800($1)
	li    $2, \c
	sb    $2, 0x1801($1)
	li    $2, 1
	sb    $2, 0x1800($1)
	.endm
_start:
	lui   $1, 0x1f80
	sb    $0, 0x1800($1)
	li    $2, 0xc0
	sb    $2, 0x1802($1)
	cmd   0x0e                # Setmode
	waitint 3
	ack
	sb    $0, 0x1800($1)
	sb    $0, 0x1802($1)
	li    $2, 0x02
	sb    $2, 0x1802($1)
	li    $2, 0x20
	sb    $2, 0x1802($1)
	cmd   0x02                # Setloc 00:02:20
	waitint 3
	ack
	cmd   0x1b                # ReadS
	waitint 3
	ack
	waitint 1                 # første datasektor
	ack
	sb    $0, 0x1800($1)
	li    $2, 0x80
	sb    $2, 0x1803($1)      # Request
	lbu   $4, 0x1802($1)
	lbu   $5, 0x1802($1)
	lbu   $6, 0x1802($1)
	lbu   $7, 0x1802($1)
	sll   $5, $5, 8
	sll   $6, $6, 16
	sll   $7, $7, 24
	or    $4, $4, $5
	or    $4, $4, $6
	or    $4, $4, $7
	cmd   0x09                # Pause
	break
	nop
