nop             # Specifically tests lw into add
nop             # Author: Philip Xue
nop
nop             # EDGE CASE: Stalling 1 cycle for lw to ALUop
nop             # checking for undefined behavior while stalling
addi $r1, $r0, 830
nop
nop
sw $r1, 2($r0)
lw $r4, 2($r0)
addi $r4, $r4, 12
nop
nop
nop
nop
nop
nop
