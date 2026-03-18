nop             # Specifically tests add into lw
nop             # Author: Philip Xue
nop
nop             # EDGE CASE: bypassing ALU result to address calculation for lw
nop
addi $r1, $r0, 830
nop
nop
sw $r1, 4($r0)
addi $r5, $r0, 2
lw $r4, 2($r5)
