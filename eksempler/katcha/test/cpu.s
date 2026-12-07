# CPU-test til Katcha: kører som "BIOS" fra 0xbfc00000 og slutter med break.
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x1234          # r1 = 0x12345678
	ori   $1, $1, 0x5678
	addiu $2, $0, -1          # r2 = 0xffffffff
	addu  $3, $1, $2          # r3 = 0x12345677
	subu  $4, $0, $1          # r4 = 0xedcba988
	sra   $5, $4, 4           # r5 = 0xfedcba98
	srl   $6, $4, 28          # r6 = 0xe
	sll   $7, $1, 4           # r7 = 0x23456780
	slt   $8, $4, $1          # r8 = 1 (negativ < positiv)
	sltu  $9, $4, $1          # r9 = 0
	# load delay: r10 ser den gamle værdi i delay slottet
	lui   $11, 0x8000         # r11 = RAM (KSEG0)
	sw    $1, 0($11)
	addiu $10, $0, 7
	lw    $10, 0($11)
	addu  $12, $10, $0        # r12 = 7 (gammel værdi)
	addu  $13, $10, $0        # r13 = 0x12345678
	# branch delay: delay slottet kører altid
	addiu $14, $0, 0
	beq   $0, $0, 1f
	addiu $14, $14, 1         # delay slot
	addiu $14, $14, 100       # springes over
1:	addiu $14, $14, 2         # r14 = 3
	# jal/jr
	jal   sub1
	addiu $15, $0, 5          # delay slot
	addiu $15, $15, 1         # r15 = 5*2 + 1 = 11
	# mult/div
	addiu $16, $0, -3
	addiu $17, $0, 7
	mult  $16, $17
	mflo  $18                 # r18 = -21 = 0xffffffeb
	mfhi  $19                 # r19 = 0xffffffff
	multu $2, $2              # 0xffffffff² = 0xfffffffe_00000001
	mfhi  $20                 # r20 = 0xfffffffe
	mflo  $21                 # r21 = 1
	div   $0, $16, $17           # -3 / 7 = 0 rest -3
	mflo  $22                 # r22 = 0
	mfhi  $23                 # r23 = 0xfffffffd
	addiu $24, $0, 100
	divu  $0, $24, $17           # 100 / 7 = 14 rest 2
	mflo  $24                 # r24 = 14
	mfhi  $25                 # r25 = 2
	# bytes og halvord
	addiu $26, $0, 0x80
	sb    $26, 4($11)
	lb    $26, 4($11)
	nop
	lbu   $27, 4($11)         # r27 = 0x80
	sh    $2, 8($11)
	lh    $28, 8($11)         # r28 = 0xffffffff
	lhu   $29, 8($11)         # r29 = 0x0000ffff
	# lwl/lwr: ulineært ord fra 0x80000001
	lui   $30, 0x4433
	ori   $30, $30, 0x2211
	sw    $30, 16($11)        # bytes 11 22 33 44
	lui   $30, 0x8877
	ori   $30, $30, 0x6655
	sw    $30, 20($11)        # bytes 55 66 77 88
	lwr   $31, 17($11)
	lwl   $31, 20($11)        # r31 = 0x55443322
	nop
	# r26 = lb sign-extended 0x80 → 0xffffff80; syscall-test
	lui   $1, 0x0040
	mtc0  $1, $12             # BEV: undtagelser går til 0xbfc00180
	nop
	syscall
	nop
	addiu $3, $0, 0x55        # efter syscall: r3 = 0x55
	break
	nop

sub1:
	jr    $31
	sll   $15, $15, 1         # delay slot: r15 = 10

	.org 0x180
handler:
	mfc0  $4, $13             # cause
	mfc0  $5, $14             # epc
	nop
	addiu $5, $5, 4
	jr    $5
	rfe
