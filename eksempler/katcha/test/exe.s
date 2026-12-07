# Test-program på test-skiven: sættes i gang af hurtig boot, sætter r2 og stopper.
	.set noreorder
	.set noat
	.text
	.globl _start
_start:
	lui   $2, 0xca7c
	ori   $2, $2, 0x4a00      # r2 = 0xca7c4a00 ("KATCHA")
	addu  $3, $28, $0         # r3 = gp fra exe-hovedet
	break
	nop
