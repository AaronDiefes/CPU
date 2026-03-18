nop             # Values initialized using addi (positive only)
nop             # Author: Oliver Rodas
nop
nop             # Basic Bypassing to Memory
addi $r1, $r0, 12       # r1 = 12
sw $r1, 1($r0)          # mem[1] = r1 = 12        (X->D)
addi $r2, $r0, 14       # r2 = 14
addi $r3, $r0, 51       # r3 = 51
sw $r3, 0($r2)          # mem[r2] = r3 = 51       (X->D and M->D)
lw $r4, 1($r0)          # r4 = mem[1] = 12
lw $r5, 0($r2)          # r5 = mem[r2] = 51
