# GTE-test: identitets-rotation, TRZ=1000, H=200, centrum (160,120).
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $2, 0x4000
	mtc0  $2, $12             # COP2 til
	li    $2, 0x1000
	ctc2  $2, $0              # RT11=1, RT12=0
	ctc2  $0, $1
	ctc2  $2, $2              # RT22=1, RT23=0
	ctc2  $0, $3
	ctc2  $2, $4              # RT33=1
	ctc2  $0, $5
	ctc2  $0, $6
	li    $2, 1000
	ctc2  $2, $7              # TRZ
	lui   $2, 160
	ctc2  $2, $24             # OFX = 160.0
	lui   $2, 120
	ctc2  $2, $25             # OFY = 120.0
	li    $2, 200
	ctc2  $2, $26             # H
	li    $2, 0x555
	ctc2  $2, $29             # ZSF3 ≈ 1/3
	li    $2, (50 << 16) | 100
	mtc2  $2, $0              # V0 = (100, 50, 0)
	mtc2  $0, $1
	li    $2, (50 << 16) | 0xff9c
	mtc2  $2, $2              # V1 = (-100, 50, 0)
	mtc2  $0, $3
	li    $2, (0xffce << 16)
	mtc2  $2, $4              # V2 = (0, -50, 0)
	mtc2  $0, $5
	nop
	.word 0x4a280030          # RTPT (sf=1)
	nop
	mfc2  $4, $12             # SXY0
	mfc2  $5, $13             # SXY1
	mfc2  $6, $14             # SXY2
	mfc2  $7, $19             # SZ3
	nop
	.word 0x4b400006          # NCLIP
	nop
	mfc2  $8, $24             # MAC0
	.word 0x4b68002d          # AVSZ3
	nop
	mfc2  $9, $7              # OTZ
	cfc2  $10, $31            # FLAG
	mfc2  $11, $9             # IR1 (fra sidste RTP: V2.x = 0)
	li    $2, 0x7fff
	mtc2  $2, $9
	li    $2, 0x4000
	mtc2  $2, $10
	li    $2, 0x0080
	mtc2  $2, $11
	nop
	mfc2  $12, $29            # ORGB (IR/0x80, mættet til 31)
	nop
	break
	nop
