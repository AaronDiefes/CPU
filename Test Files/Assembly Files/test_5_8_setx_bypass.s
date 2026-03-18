nop             # setx bypassing test
nop             # tests incorrect and correct branching of bex if a setx happens right before
nop             # Author: Vincent Chen
nop
nop
setx 5
bex correct
incorrect:
nop
nop
nop
addi $r1, $r0, 10
nop
correct:
nop
nop
setx 10
setx 0
bex incorrecttwo
correct2:
nop
j next
nop
incorrecttwo:
addi $r1, $r1, 100
nop
nop
next:
setx 5
bex end
addi $r1, $r1, 1000
end:
nop
nop
nop
