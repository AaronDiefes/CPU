nop         # simple blt test case
nop
nop
nop
nop
addi    $r1, $r0, 4
addi    $r2, $r0, 5
sub     $r3, $r0, $r1
sub     $r4, $r0, $r2
nop
nop
nop
blt   $r1, $r2, b3
nop
nop
addi    $r20, $r20, 1
addi    $r20, $r20, 1
addi    $r20, $r20, 1
b3:
addi $r10, $r10, 1
blt   $r2, $r2, b4
nop
nop
nop
addi $r10, $r10, 1
b4:
nop
nop
blt $r4, $r1, b5
nop
nop
addi    $r20, $r20, 1
addi    $r20, $r20, 1
addi    $r20, $r20, 1
b5:
addi $r10, $r10, 1
blt   $r2, $r1, b6
nop
nop
nop
addi $r10, $r10, 1
b6:
nop
blt $r4, $r3, b7
nop
nop
addi    $r20, $r20, 1
addi    $r20, $r20, 1
addi    $r20, $r20, 1
b7:
addi $r10, $r10, 1
blt   $r3, $r4, b8
nop
nop
nop
addi $r10, $r10, 1
b8:
nop
nop
nop
