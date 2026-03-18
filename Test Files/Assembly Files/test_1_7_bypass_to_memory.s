nop             # Values initialized using addi (positive only)
nop             # Author: Oliver Rodas
nop
nop             # Bypassing from lw to sw (M->X)
addi $r1, $r0, 830      # r1 = 830
nop             # Avoid RAW hazard to test only lw/sw
nop             # Avoid RAW hazard to test only lw/sw
sw $r1, 2($r0)          # mem[2] = r1 = 830
nop             # Avoid RAW hazard to test only lw/sw
nop             # Avoid RAW hazard to test only lw/sw
lw $r2, 2($r0)          # r2 = mem[2] = 830
sw $r2, 3($r0)          # mem[3] = r2 = 830       (M->X)
lw $r3, 3($r0)          # r3 = mem[3] = 830
