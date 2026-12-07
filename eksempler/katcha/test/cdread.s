# CD-test: Setloc 00:02:16 (sektor 16), ReadN, vent på INT1, læs sektoren
# med DMA3 til RAM 0x80001000 og stop. r4 = "CD001"-bytes 1-4.
	.set noreorder
	.set noat
	.text
	.globl _start
	.macro cdcmd c
	li    $2, \c
	sb    $2, 0x1801($1)
	.endm
	.macro waitint want
1:	lbu   $2, 0x1803($1)
	nop                       # load delay
	andi  $2, $2, 7
	li    $3, \want
	bne   $2, $3, 1b
	nop
	.endm
	.macro ack
	li    $2, 0x1f
	sb    $2, 0x1803($1)
	.endm
_start:
	lui   $1, 0x1f80
	sb    $0, 0x1800($1)      # index 0
	sb    $0, 0x1802($1)      # Setloc 00 02 16 (BCD)
	li    $2, 0x02
	sb    $2, 0x1802($1)
	li    $2, 0x16
	sb    $2, 0x1802($1)
	li    $2, 1
	sb    $2, 0x1800($1)      # index 1
	sb    $0, 0x1800($1)
	cdcmd 0x02
	li    $2, 1
	sb    $2, 0x1800($1)
	waitint 3
	ack
	sb    $0, 0x1800($1)
	cdcmd 0x06                # ReadN
	li    $2, 1
	sb    $2, 0x1800($1)
	waitint 3
	ack
	waitint 1                 # sektoren er klar
	ack
	sb    $0, 0x1800($1)
	li    $2, 0x80
	sb    $2, 0x1803($1)      # Request: data i fifoen
	li    $2, 0x1000          # DMA3 → RAM 0x1000, 512 ord
	sw    $2, 0x10b0($1)
	li    $2, 0x0200
	sw    $2, 0x10b4($1)
	lui   $2, 0x1100
	sw    $2, 0x10b8($1)      # start, til RAM, manuel
	lui   $5, 0x8000
	lwr   $4, 0x1001($5)      # ulineært: bytes 1-4 = "CD00"
	lwl   $4, 0x1004($5)
	lbu   $6, 0x1000($5)      # r6 = 1 (PVD-type)
	cdcmd 0x09                # Pause
	break
	nop
