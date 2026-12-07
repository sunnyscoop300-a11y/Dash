# CD-lyd-test: Setmode 06 (report + autopause), Play spor 2, vent på INT1-rapporten.
# r4 = rapportens 3 første bytes (stat, spor, index), r6 = GetTN-svarets sidste spor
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
	cmd   0x13                # GetTN
	waitint 3
	sb    $0, 0x1800($1)
	lbu   $5, 0x1801($1)      # stat
	lbu   $5, 0x1801($1)      # første spor
	lbu   $6, 0x1801($1)      # sidste spor
	li    $2, 1
	sb    $2, 0x1800($1)
	ack
	sb    $0, 0x1800($1)
	li    $2, 0x06
	sb    $2, 0x1802($1)
	cmd   0x0e                # Setmode
	waitint 3
	ack
	sb    $0, 0x1800($1)
	li    $2, 0x02
	sb    $2, 0x1802($1)
	cmd   0x03                # Play spor 2
	waitint 3
	ack
	waitint 1                 # rapport
	sb    $0, 0x1800($1)
	lbu   $7, 0x1801($1)      # stat
	lbu   $8, 0x1801($1)      # spor
	lbu   $9, 0x1801($1)      # index
	sll   $8, $8, 8
	sll   $9, $9, 16
	or    $4, $7, $8
	or    $4, $4, $9
	break
	nop
