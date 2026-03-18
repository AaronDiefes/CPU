# Processor Changes Log

## Fix #1: Memory stage checked wrong latch for `sw`/`lw` detection
- **File:** `processor.v` lines 175-176
- **What:** Changed `mem_is_sw` and `mem_is_lw` from checking `fd_Out[31:27]` (Fetch/Decode latch) to `xm_ins[31:27]` (XM latch — the instruction actually in the Memory stage)
- **Why:** The Memory stage needs to know if *its own* instruction is `sw`/`lw`, not whatever unrelated instruction happens to be in Fetch/Decode at that moment
- **Example:** At Cycle 4, `sw` is in the Memory stage but `fd_Out` holds the instruction at PC=4 (e.g. `add`). Checking `fd_Out` yields opcode `00000` (not `sw`), so `mem_is_sw = 0` and the store never happens. Checking `xm_ins` correctly sees the `sw` opcode `00111`.

## Fix #2: DMEM interface was never connected
- **File:** `processor.v`, Memory stage
- **What:** Added three `assign` statements:
  - `address_dmem = xm_o` (ALU result = computed memory address)
  - `data = xm_b` (register value to store for `sw`)
  - `wren = mem_is_sw` (write enable only for `sw`)
- **Why:** These output signals were declared but never assigned, so `sw` couldn't write to memory and `lw` couldn't read from the correct address
- **Example:** For `sw $8, 0($9)` where `$8=5`, `$9=100` — when `sw` reaches Memory, `xm_o=100` (address), `xm_b=5` (data). Without the assigns, `address_dmem=z`, `data=z`, `wren=z` — the store is lost. With the fix: `address_dmem=100`, `data=5`, `wren=1`.

## Fix #3: Register read logic only worked for R-type and `addi`
- **File:** `processor.v`, Decode stage
- **What:**
  - Added decode wires: `decode_is_sw`, `decode_is_lw`, `decode_is_bne`, `decode_is_blt`, `decode_is_jr`
  - Added behavioral grouping wires: `decode_readA_rd`, `decode_readB_rd`
  - `ctrl_readRegA`: now reads `rd` [26:22] for `bne`/`blt`/`jr`, reads `rs` [21:17] for everything else
  - `ctrl_readRegB`: now reads `rd` [26:22] for `sw`/`bne`/`blt`, reads `rt` [16:12] for R-type, else `$0`
- **Why:** Previously only R-type and `addi` read registers. All other instructions defaulted to reading `$0`, so `sw`, `lw`, branches, and `jr` couldn't access their operands
- **Example:** For `sw $8, 0($9)` (opcode `00111`, not R-type or addi), the old code set `ctrl_readRegA = 5'b0` (reads `$0=0`) and `ctrl_readRegB = 5'b0` (reads `$0=0`). The ALU computed `0 + 0 = 0` as the address, and the store value was 0. The store wrote 0 to address 0 instead of writing 5 to address 100.

## Fix #3.5: `lw` opcode was wrong throughout the codebase
- **File:** `processor.v`, two locations
- **What:** Changed `lw` opcode from `5'b10000` (16 decimal) to `5'b01000` (8 decimal) in both `decode_is_lw` and `mem_is_lw`
- **Why:** The ISA specifies `lw` opcode as `01000`. The reversed bits meant `lw` was never detected
- **Example:** Any `lw` instruction (opcode `01000` = 8) was checked against `5'b10000` (16). Since 8 ≠ 16, `is_lw` was always 0, and loads were never recognized.

## Fix #4: Execute stage ALU only handled `addi`, not `sw`/`lw`
- **File:** `processor.v`, Execute stage
- **What:**
  - Added `execute_is_sw` and `execute_is_lw` decode wires
  - Created `execute_is_i_type = execute_is_addi | execute_is_sw | execute_is_lw`
  - Changed all three mux selects (`operand_B_select`, `operation_select`, `shift_amount_select`) from `execute_is_addi` to `execute_is_i_type`
- **Why:** `sw` and `lw` need the ALU to compute `base_register + offset` using the sign-extended immediate, just like `addi`. Without this, the ALU interpreted immediate bits as R-type function codes, producing wrong addresses
- **Example:** For `lw $4, 260($5)` where `$5=100`, the immediate is 260. The old code treated this as R-type: `dx_ins[6:2] = 00001 = SUB`, so the ALU subtracted instead of adding. Result: `100 - regB` instead of `100 + 260 = 360`. With the fix, the mux selects the immediate and ADD opcode, correctly computing address 360.

## Fix #5: `sw` store value was corrupted after Fix #4
- **File:** `processor.v`, Execute stage
- **What:** Changed `b_out = data_operandB` to `b_out = dx_Out[63:32]`
- **Why:** After Fix #4, `data_operandB` became the sign-extended immediate for `sw` (correct for ALU input). But `b_out` needs the raw register value (the data to store), which lives in `dx_Out[63:32]` before the mux
- **Example:** For `sw $8, 3($9)` where `$8=42`, `$9=100`. After Fix #4: `data_operandB = 3` (the immediate, correct for ALU). But `b_out = data_operandB = 3`, so `xm_b = 3`. In Memory: `data = 3` — stores 3 instead of 42. With the fix: `b_out = dx_Out[63:32] = 42` (the raw regB value), so the correct value is stored.

## Fix #6: `lw` writeback always wrote ALU result instead of loaded memory value
- **File:** `processor.v`, Memory stage (before MW latch)
- **What:** Added a mux before the MW latch: `mw_data_in = mem_is_lw ? q_dmem : xm_o`. Changed MW latch input from `{xm_o, xm_b, xm_ins}` to `{mw_data_in, xm_b, xm_ins}`
- **Why:** For `lw`, the value to write back to the register file is the data read from memory (`q_dmem`), not the ALU result (which is the memory address). By muxing before the latch, `mw_Out[95:64]` already contains the correct value for both arithmetic (ALU result) and `lw` (memory data), with no latch resizing needed
- **Example:** For `lw $4, 2($5)` where `$5=100` and `mem[102]=42`. The ALU computes `100 + 2 = 102` (the address). Without the fix: `data_writeReg = 102` (writes the address into `$4`). With the fix: `mw_data_in = q_dmem = 42`, so `data_writeReg = 42` (writes the loaded value into `$4`).

## Fix #7: `ctrl_writeEnable` was always 1 — non-writing instructions corrupted registers
- **File:** `processor.v`, Writeback stage
- **What:** Replaced `arithmetic_rd_write = 1'b1` with decode logic that disables writes for `sw`, `bne`, `blt`, `j`, `jr`, and `bex`. All other instructions (R-type, addi, lw, jal, setx) still write.
- **Why:** Instructions like `sw` and branches don't produce a register result, but with write always enabled, they wrote garbage (e.g. a computed address) into whatever register `mw_ins[26:22]` pointed to, silently corrupting register state
- **Example:** For `sw $8, 0($9)` — encoding has `rd` field = `$8`. In Writeback: `ctrl_writeReg = $8`, `data_writeReg = 100` (the computed address). With write always enabled, this overwrites `$8` with 100, destroying the value that was just stored. With the fix, `writeback_is_sw = 1` so `ctrl_writeEnable = 0` and `$8` is preserved.

## Fix #8: Implement branch and jump PC logic (j, jal, jr, bne, blt)
- **File:** `processor.v`, Fetch/Decode/Execute stages
- **What (sub-fix 8a):** Fixed `ctrl_readRegB` for `bne`/`blt` — they now read `$rs` [21:17] instead of `$rd` [26:22]. Previously both regA and regB read `$rd`, so the ALU always compared a register with itself (always equal, never less than).
- **What (sub-fix 8b):** Replaced `mux_2` for ALU op and shift amount with `assign` ternaries. ALU op is now forced to SUB (00001) for `bne`/`blt` (needed for correct `isLessThan`), ADD for I-type, and R-type function code otherwise.
- **What (sub-fix 8c):** Added Execute stage detection for `j`, `jal`, `jr`. Added branch condition evaluation: `do_bne = is_bne & not_equal`, `do_blt = is_blt & less_than`.
- **What (sub-fix 8d):** Added branch target computation using two ALU instances: `dx_PC + 1` then `+ N`. Jump target is `dx_ins[26:0]` zero-extended, or `data_operandA` for `jr`.
- **What (sub-fix 8e):** Muxed `PC_In` between `branch_jump_target` and `PC_plus_one` based on `take_branch`.
- **What (sub-fix 8f):** Added flush logic — FD and DX latches write all zeros (NOP) when `take_branch` is asserted, preventing wrong-path instructions from executing.
- **Why:** The PC was hardwired to always increment by 1. All control flow instructions (branches, jumps) were completely ignored. Now the processor can change execution direction when branches are taken or jumps are executed, and the two incorrectly-fetched instructions behind them are flushed.
- **Example (jump):** Program has `j 6` at address 2. Without the fix, PC goes 0,1,2,3,4,5,6 — the jump is ignored. With the fix: when `j 6` reaches Execute at cycle 4, `take_branch=1`, `branch_jump_target=6`. PC jumps to 6, and the two instructions fetched behind the jump (at addresses 3 and 4) are flushed to NOPs.
- **Example (branch):** `bne $1, $2, 3` at address 10 where `$1=5`, `$2=3`. When it reaches Execute: ALU compares 5 vs 3, `isNotEqual=1`, so `do_bne=1`. Branch target = `10 + 1 + 3 = 14`. `PC_In = 14`, FD and DX flushed. If `$1 == $2`, `isNotEqual=0`, `do_bne=0`, no branch taken, PC continues normally.
- **Example (sub-fix 8a readRegB bug):** For `bne $1, $2, label` — before the fix, both `ctrl_readRegA` and `ctrl_readRegB` read `fd_ins[26:22]` = `$1`. The ALU compared `$1` with `$1` — always equal, so `bne` never branched. After the fix, `ctrl_readRegB` reads `fd_ins[21:17]` = `$2`, so the ALU correctly compares `$1` vs `$2`.

## Fix #9: `jal` needs to write PC+1 (return address) to `$r31`
- **File:** `processor.v`, Execute stage (XM latch input) and Writeback stage (ctrl_writeReg)
- **What:**
  - In Execute: mux XM latch data input — `execute_is_jal ? dx_PC_plus_one : alu_out`. For `jal`, the return address (PC+1) rides through the pipeline in the ALU result slot.
  - In Writeback: mux destination register — `writeback_is_jal ? 5'd31 : mw_ins[26:22]`. For `jal`, the destination is always `$r31` regardless of the instruction's bit fields.
- **Why:** `jal T` must do two things: jump to T (handled by Fix #8) and save the return address PC+1 into `$r31` (so `jr $r31` can return). Without this, function calls using `jal`/`jr` would jump to the function but never be able to return.
- **Example:** `jal 20` at address 5. When it reaches Execute: `dx_PC=5`, `dx_PC_plus_one=6`. The XM latch receives `6` instead of the ALU result. When it reaches Writeback: `data_writeReg=6`, `ctrl_writeReg=31`. Result: `$r31=6`. Later, `jr $31` reads `$r31=6` and jumps to address 6 — the instruction right after the original `jal`.

## Fix #10: Implement `bex` and `setx`
- **File:** `processor.v`, Decode/Execute/Writeback stages
- **What (setx):**
  - In Execute: mux `xm_data_in` — for `setx`, pass `{5'b0, dx_ins[26:0]}` (the target value T) through the ALU result slot.
  - In Writeback: mux `ctrl_writeReg` — for `setx`, destination is `$r30` (rstatus).
  - `setx` is not in the write-disable list, so it correctly writes.
- **What (bex):**
  - In Decode: added `decode_is_bex`. Forced `ctrl_readRegA = 5'd30` for `bex` so it reads `$rstatus`. `ctrl_readRegB` defaults to `$r0` (= 0).
  - In Execute: added `execute_is_bex`. Added `do_bex = execute_is_bex & not_equal` (ALU compares `$r30` vs `$r0`, so `not_equal` = `$rstatus != 0`). Added `do_bex` to `take_branch`.
  - `bex` uses `jump_target` (`{5'b0, dx_ins[26:0]}`) — same target path as `j`/`jal`.
  - `bex` is already in the write-disable list (Fix #7), so it doesn't corrupt registers.
- **Why:** `setx T` sets the exception status register `$r30 = T`. `bex T` conditionally jumps to T if `$rstatus != 0`. These are needed for ALU overflow/exception handling (e.g. add overflow sets `$rstatus = 1`, then `bex error_handler` jumps to the handler).
- **Example (setx):** `setx 3` — in Execute: `xm_data_in = {5'b0, 27'd3} = 32'd3`. In Writeback: `ctrl_writeReg = 5'd30`, `data_writeReg = 3`. Result: `$r30 = 3`.
- **Example (bex taken):** `bex 10` when `$r30 = 3`. In Decode: reads `$r30 = 3` into regA, `$r0 = 0` into regB. In Execute: ALU `isNotEqual = (3 != 0) = 1`, so `do_bex = 1`, `take_branch = 1`, target = 10. PC jumps to 10, pipeline flushed.
- **Example (bex not taken):** `bex 10` when `$r30 = 0`. In Execute: `isNotEqual = (0 != 0) = 0`, `do_bex = 0`. No branch taken, PC continues normally.

## Fix #11: Data forwarding (bypassing) — MX, WX, and WM paths
- **File:** `processor.v`, Execute stage and Memory stage
- **What:**
  - Computed Execute stage source registers (`execute_srcA`, `execute_srcB`) based on instruction type, mirroring the Decode stage read logic.
  - Computed Memory stage (XM) destination register (`xm_dest`) and write enable (`xm_writes`), accounting for `jal`→`$r31` and `setx`→`$r30`.
  - Reused Writeback stage `ctrl_writeReg` and `ctrl_writeEnable` for WX/WM forwarding info.
  - **MX bypass:** If the Memory stage instruction writes to a register that Execute reads, forward `xm_o` to Execute. Skipped for `lw` (data not ready yet — requires stall instead).
  - **WX bypass:** If the Writeback stage instruction writes to a register that Execute reads, and MX bypass isn't already handling it, forward `mw_Out[95:64]` to Execute. MX has priority over WX (more recent instruction wins).
  - **WM bypass:** If the Writeback stage instruction writes to the register that `sw` in Memory wants to store, forward `mw_Out[95:64]` to the DMEM data output.
  - Changed `data_operandA` to use `forwarded_A`, `operand_B_select` mux input and `b_out` to use `forwarded_B`.
- **Why:** Without forwarding, any instruction that reads a register written by one of the two preceding instructions gets a stale value from the register file. This causes most programs with back-to-back dependent instructions to produce wrong results. Forwarding captures the computed value from later pipeline stages and feeds it back to Execute before the ALU uses it.
- **Example (MX bypass):** `addi $1, $0, 5` then `add $2, $1, $1`. When `add` is in Execute, `addi` is in Memory with `xm_o = 5`. `xm_dest = $1` matches `execute_srcA = $1` and `execute_srcB = $1`. MX bypass forwards `5` to both operands. ALU computes `5 + 5 = 10` instead of stale `0 + 0 = 0`.
- **Example (WX bypass):** `addi $1, $0, 5`, `nop`, `add $2, $1, $1`. When `add` is in Execute, `addi` is in Writeback with `mw_Out[95:64] = 5`. `nop` is in Memory (no match). MX doesn't fire, WX fires. Forward `5` from Writeback.
- **Example (WM bypass):** `addi $1, $0, 42`, `nop`, `sw $1, 0($5)`. When `sw` is in Memory, `addi` is in Writeback with result `42`. `ctrl_writeReg = $1` matches `xm_ins[26:22] = $1` (sw's store register). WM forward: `data = 42` instead of stale value.
- **Example (MX skips lw):** `lw $1, 0($5)`, `add $2, $1, $0`. When `add` is in Execute, `lw` is in Memory. MX bypass is blocked (`mem_is_lw = 1`). This is a load-use hazard requiring a stall (Fix #12).

## Fix #12: Load-use stall for `lw` followed by dependent instruction
- **File:** `processor.v`, Fetch/Decode/Execute stages
- **What:**
  - Added `stall_hazard` wire in Execute stage: asserted when Execute has `lw`, lw dest ≠ `$0`, Decode instruction is not `j`/`jal`/`setx` (which don't actually read registers), and lw's destination matches either `ctrl_readRegA` or `ctrl_readRegB`.
  - PC `writeEnable` changed from `1'b1` to `~stall_hazard` — freezes PC during stall.
  - FD latch `writeEnable` changed from `1'b1` to `~stall_hazard` — keeps Decode instruction frozen.
  - DX latch `writeIn` now inserts NOP on `(take_branch | stall_hazard)` — replaces the stalled Execute instruction with a bubble.
- **Why:** When `lw` is immediately followed by an instruction that reads the loaded register, the data hasn't been loaded from memory yet. MX bypass is blocked for `lw` (Fix #11). Without a stall, the dependent instruction uses a stale value. The one-cycle stall gives `lw` time to reach Writeback, where WX bypass can forward the loaded value.
- **Example:** `lw $1, 0($5)` then `add $2, $1, $0`. Without stall: `add` reads stale `$1 = 0`, computes `0 + 0 = 0`. With stall: `add` is held in Decode for one cycle. A NOP bubble enters Execute. Next cycle, `add` enters Execute while `lw` is in Writeback. WX bypass forwards the loaded value, and `add` computes correctly.
- **Example (no false stall):** `lw $1, 0($5)` then `j 20`. The `j` instruction doesn't actually read registers — its bits [21:17] are part of the target address. `decode_no_stall` catches this, preventing an unnecessary stall cycle.

## Fix #13: ALU exception handling (add/addi/sub overflow → `$rstatus`)
- **File:** `processor.v`, Execute stage
- **What:**
  - Added detection for `add` (R-type, ALU op 00000), `sub` (R-type, ALU op 00001), and `addi` in Execute.
  - When the ALU's `overflow` output is asserted for these instructions: `alu_exception = 1`.
  - Computed `alu_status`: 1 for add, 2 for addi, 3 for sub.
  - On exception: replaced `xm_data_in` with the status value (instead of ALU result), and replaced the instruction entering the XM latch with a **fake `setx` instruction** containing the error code.
  - The existing `setx` handling in Memory (forwarding via `xm_dest = $r30`) and Writeback (`ctrl_writeReg = $r30`) automatically writes the status code to `$rstatus`. No latch widening needed.
- **Why:** The ISA requires that arithmetic overflow writes an error code to `$r30` instead of the (wrong) result to `$rd`. By converting the instruction to a fake `setx`, all existing pipeline logic (forwarding, writeback destination override) handles the exception correctly.
- **Example:** `add $5, $1, $2` where `$1 = 2147483647`, `$2 = 1` (overflow). In Execute: `overflow = 1`, `alu_exception = 1`, `alu_status = 1`. XM latch receives data = 1 and instruction = `setx 1`. In Writeback: `ctrl_writeReg = $r30`, `data_writeReg = 1`. Result: `$r30 = 1`, `$5` is unchanged (not written). If the next instruction reads `$r30`, MX/WX bypass correctly forwards 1.
- **Note:** `mul`/`div` exceptions (codes 4, 5) are now handled by Fix #14.

## Fix #14: Connect multdiv module for `mul` and `div` instructions
- **File:** `processor.v`, Execute stage (+ Fetch/Decode stall updates)
- **What:**
  - Detected `mul` (R-type, ALU op 00110) and `div` (R-type, ALU op 00111) in Execute stage.
  - Instantiated `multdiv` module with `data_operandA`/`data_operandB` from forwarded values.
  - Added `md_in_progress` register (`dffe_ref`) to ensure `ctrl_MULT`/`ctrl_DIV` only pulse once on the first cycle. Cleared when `data_resultRDY` goes high.
  - Added `stall_multdiv`: asserted when Execute has mul/div and result isn't ready. Combined with `stall_hazard` into `any_stall` for PC and FD freeze.
  - DX latch `writeEnable` set to `~stall_multdiv` — freezes the mul/div instruction in Execute during computation. (Different from load-use stall which inserts NOP into DX.)
  - XM latch input muxed to NOP (96'b0) during multdiv stall — prevents garbage from entering Memory.
  - When result ready: `multdiv_result` flows into `xm_data_in`. If `multdiv_exception`: fake `setx` with status 4 (mul overflow) or 5 (div-by-zero), same trick as Fix #13.
- **Why:** `mul` and `div` are multi-cycle operations (16 and 32 cycles respectively). Without the multdiv module, these instructions went through the regular ALU which can't multiply or divide, producing garbage. The pipeline must stall while the operation completes.
- **Example:** `mul $3, $1, $2` where `$1=6`, `$2=7`. First cycle: `ctrl_mult_pulse = 1`, multiply starts, `stall_multdiv = 1`. Pipeline freezes for 16 cycles. When `data_resultRDY = 1`: `multdiv_result = 42`, `stall_multdiv = 0`, pipeline resumes with result flowing to Memory stage.
- **Example (div exception):** `div $4, $3, $0` (divide by zero). After 32 cycles (or immediately via exception): `multdiv_exception = 1`. Fake `setx 5` replaces instruction. `$r30 = 5`, `$4` not written.
- **CAUTION:** This change may need to be reverted if test cases don't expect multdiv in processor.v or if the multdiv module has compatibility issues with the test harness. The multdiv module (`MultDiv/multdiv.v`) and its sub-modules must be included in the FileList.txt for compilation.

## Fix #15: Multdiv stall timing — free-running counter made `resultRDY` unreliable
- **File:** `processor.v`, Execute stage (multdiv section)
- **What:**
  - Replaced the original `md_in_progress` register (which used async `clr` on `resultRDY`) with a `dffe_ref` that computes its next state via the `d` input: `md_progress_d = (ctrl_mult_pulse | ctrl_div_pulse) | (md_in_progress & ~multdiv_resultRDY)`.
  - This sets `md_in_progress=1` on start, keeps it 1 while `resultRDY=0`, and auto-clears to 0 when `resultRDY=1` (genuine completion). No async clear fighting.
  - Stall condition: `execute_is_multdiv & (ctrl_pulse | (md_in_progress & ~resultRDY))`. The ctrl_pulse term covers the first cycle before `md_in_progress` is set.
- **Why:** The multdiv module's internal counter free-runs (`en=1'b1`), so `data_resultRDY` can be stale (0 or 1) when a mul/div instruction first enters Execute. The original approach used `clr(resultRDY)` on `md_in_progress`, which caused the register to fight itself: the async clear fired on stale resultRDY immediately after the register was set, preventing `md_in_progress` from staying high. This caused either infinite stalls or no stall at all. The new approach avoids async clear entirely (only `reset` clears it), using the `d` input to track state cleanly.
- **Example:** Two consecutive mul/div operations. After the first mul completes (`resultRDY=1`), `md_in_progress` clears to 0 on the next rising edge. When the second div enters Execute, `md_in_progress=0`, so `ctrl_div_pulse=1` (start fires), and the stall engages correctly for the new operation.
