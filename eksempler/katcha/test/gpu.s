# GPU-test: tegner Katcha-farver via GP0/GP1 og slutter med break.
	.set noreorder
	.set noat
	.text
	.globl _start
	.macro gp0 v
	li    $2, \v
	sw    $2, 0x1810($1)
	.endm
	.macro gp1 v
	li    $2, \v
	sw    $2, 0x1814($1)
	.endm
_start:
	lui   $1, 0x1f80
	gp1   0x00000000          # reset
	gp1   0x08000001          # 320x240, 15 bit
	gp1   0x05000000          # display fra (0,0)
	gp1   0x03000000          # display til
	gp0   0xe3000000          # tegneområde 0,0 …
	gp0   0xe403bd3f          # … 319,239
	gp0   0xe5000000          # offset 0
	gp0   0x02100a0b          # fill: mørk lilla baggrund
	gp0   0x00000000
	gp0   0x00f00140
	gp0   0x38e04fa2          # gouraud firkant (lilla → sort)
	gp0   0x00100010
	gp0   0x00120a10
	gp0   0x00100130
	gp0   0x00e04fa2
	gp0   0x00400010
	gp0   0x00120a10
	gp0   0x00400130
	gp0   0x30ff7dc7          # gouraud trekant: neon, sølv, lilla
	gp0   0x00e00030
	gp0   0x00d6c9c9
	gp0   0x00e00110
	gp0   0x00e04fa2
	gp0   0x005000a0
	gp0   0x60ffffff          # hvid rektangel med variabel størrelse
	gp0   0x00500100
	gp0   0x00200020
	gp0   0x6200ff00          # gennemsigtigt grønt rektangel (semi 0)
	gp0   0x00600110
	gp0   0x00200020
	# en 8x8 textur (15 bit) til (512,0) og et textureret rektangel
	gp0   0xa0000000
	gp0   0x00000200
	gp0   0x00080008
	li    $3, 32              # 64 pixels = 32 ord
	li    $4, 0x7c1f7c1f      # magenta
	li    $5, 0x03e003e0      # grøn
1:	andi  $6, $3, 4
	beq   $6, $0, 2f
	nop
	sw    $4, 0x1810($1)
	b     3f
	nop
2:	sw    $5, 0x1810($1)
3:	addiu $3, $3, -1
	bne   $3, $0, 1b
	nop
	gp0   0xe1000108          # texpage x=8 (512), 15 bit
	gp0   0x7d808080          # 16x16 textureret rektangel, rå textur
	gp0   0x00a00020
	gp0   0x00000000
	gp0   0x40ffff00          # en gul linje
	gp0   0x00e80010
	gp0   0x00200130
	break
	nop
