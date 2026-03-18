nop             # Exception testing
nop             # Author: Jack Proudfoot
nop
nop
nop
addi $r1, $r0, 1
sll $r2, $r1, 31
sub $r3, $r2, $r1
nop
nop
add $r20, $r20, $r30
nop
nop
addi $r3, $r0, 32767
sll $r3, $r3, 16
addi $r3, $r3, 65535
add $r4, $r3, $r1
nop
nop
sll $r20, $r20, 3
add $r20, $r20, $r30
nop
nop
addi $r4, $r3, 1
nop
nop
sll $r20, $r20, 3
add $r20, $r20, $r30
nop
nop
mul $r4, $r3, $r30
nop
add $r21, $r20, $r0
sll $r21, $r21, 3
add $r21, $r21, $r30
nop
nop
div $r4, $r3, $r0
nop
nop
sll $r21, $r21, 3
add $r21, $r21, $r30
nop
nop
nop
nop
