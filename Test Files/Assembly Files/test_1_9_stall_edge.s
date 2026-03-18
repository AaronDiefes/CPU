nop             # Values initialized using addi (positive only)
nop             # Author: Oliver Rodas
nop
nop             # EDGE CASE: Stalling 1 cycle for lw to ALUop
addi $r1, $r0, 830      # r1 = 830
nop             # Avoid RAW hazard to test only lw/sw
nop             # Avoid RAW hazard to test only lw/sw
sw $r1, 2($r0)          # mem[2] = r1 = 830
lw $r4, 2($r0)          # r4 = mem[2] = 830
addi $r5, $r4, 12       # r5 = r4 + 12 = 842   (M->D) 1 cycle stall required
