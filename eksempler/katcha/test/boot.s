# Rå "BIOS" til hurtig-boot-testen: hop til shell-adressen 0x80030000.
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $1, 0x8003
	jr    $1
	nop
