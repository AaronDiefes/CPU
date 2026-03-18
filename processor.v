/**
 * READ THIS DESCRIPTION!
 *
 * This is your processor module that will contain the bulk of your code submission. You are to implement
 * a 5-stage pipelined processor in this module, accounting for hazards and implementing bypasses as
 * necessary.
 *
 * Ultimately, your processor will be tested by a master skeleton, so the
 * testbench can see which controls signal you active when. Therefore, there needs to be a way to
 * "inject" imem, dmem, and regfile interfaces from some external controller module. The skeleton
 * file, Wrapper.v, acts as a small wrapper around your processor for this purpose. Refer to Wrapper.v
 * for more details.
 *
 * As a result, this module will NOT contain the RegFile nor the memory modules. Study the inputs 
 * very carefully - the RegFile-related I/Os are merely signals to be sent to the RegFile instantiated
 * in your Wrapper module. This is the same for your memory elements. 
 *
 *
 */
module processor(
    // Control signals
    clock,                          // I: The master clock
    reset,                          // I: A reset signal

    // Imem
    address_imem,                   // O: The address of the data to get from imem
    q_imem,                         // I: The data from imem

    // Dmem
    address_dmem,                   // O: The address of the data to get or put from/to dmem
    data,                           // O: The data to write to dmem
    wren,                           // O: Write enable for dmem
    q_dmem,                         // I: The data from dmem

    // Regfile
    ctrl_writeEnable,               // O: Write enable for RegFile
    ctrl_writeReg,                  // O: Register to write to in RegFile
    ctrl_readRegA,                  // O: Register to read from port A of RegFile
    ctrl_readRegB,                  // O: Register to read from port B of RegFile
    data_writeReg,                  // O: Data to write to for RegFile
    data_readRegA,                  // I: Data from port A of RegFile
    data_readRegB                   // I: Data from port B of RegFile
	 
	);

	// Control signals
	input clock, reset;
	
	// Imem
    output [31:0] address_imem;
	input [31:0] q_imem;

	// Dmem
	output [31:0] address_dmem, data;
	output wren;
	input [31:0] q_dmem;

	// Regfile
	output ctrl_writeEnable;
	output [4:0] ctrl_writeReg, ctrl_readRegA, ctrl_readRegB;
	output [31:0] data_writeReg;
	input [31:0] data_readRegA, data_readRegB;

	/* YOUR CODE STARTS HERE */

    //Fetch stage
    wire [63:0] fd_Out;

    //Decode stage
    wire [127:0] dx_Out;

    //Execute stage
    wire [95:0] xm_Out;

    //Memory stage
    wire [95:0] mw_Out;

    // Forward declarations — wires assigned in later stages but referenced earlier
    wire [31:0] xm_o, xm_b, xm_ins;
    wire mem_is_sw, mem_is_lw;
    wire is_bne, is_blt;

    //latches need to be on falling edges
    
    //FETCH STAGE
    wire [31:0] PC_In, PC_Out, PC_plus_one;
    wire take_branch;  // declared here, driven in Execute stage

    //need to update on falling edge
    // stall_hazard and stall_multdiv are driven in Execute stage — freeze PC when detected
    wire stall_hazard, stall_multdiv;
    wire any_stall = stall_hazard | stall_multdiv;
    reg_32bit PC(.readOut(PC_Out), .writeIn(PC_In), .clock(~clock), .resetn(reset), .writeEnable(~any_stall));

    // PC + 1 (default next PC)
    alu PC_increment(.data_operandA(PC_Out), .data_operandB(32'b1), .ctrl_ALUopcode(5'b0), .ctrl_shiftamt(5'b0), .data_result(PC_plus_one), .isNotEqual(), .isLessThan(), .overflow());

    // PC_In is muxed: branch/jump target or PC+1 (branch_jump_target driven in Execute)
    wire [31:0] branch_jump_target;
    assign PC_In = take_branch ? branch_jump_target : PC_plus_one;

    assign address_imem = PC_Out;

    // Flush FD latch to NOP when branch/jump taken
    wire [63:0] fd_latch_in;
    assign fd_latch_in = take_branch ? 64'b0 : {address_imem, q_imem};
    reg_64bit fd_latch(.readOut(fd_Out), .writeIn(fd_latch_in), .clock(~clock), .resetn(reset), .writeEnable(~any_stall));

    //DECODE STAGE

    wire [31:0] fd_ins;

    assign fd_ins = fd_Out[31:0];
    //should these be outputs to use in order to be able to use these in my execute stage?
    wire is_R_type;
    wire is_addi;
    // is_I_type, is_J_type;
    // wire is_sw, is_lw, is_j, is_bne, is_jal, is_jr, is_blt, is_bex, is_setx;
    // wire [4:0] rs, rt;

    //USE WHATEVER IS NEEDED IN EACH STAGE IN PIPELINE
    assign is_R_type = fd_ins[31:27] == 5'b0;

    assign is_addi = fd_ins[31:27] == 5'b00101;

    wire decode_is_sw, decode_is_lw, decode_is_bne, decode_is_blt, decode_is_jr, decode_is_bex;
    assign decode_is_sw  = fd_ins[31:27] == 5'b00111;
    assign decode_is_lw  = fd_ins[31:27] == 5'b01000;
    assign decode_is_bne = fd_ins[31:27] == 5'b00010;
    assign decode_is_blt = fd_ins[31:27] == 5'b00110;
    assign decode_is_jr  = fd_ins[31:27] == 5'b00100;
    assign decode_is_bex = fd_ins[31:27] == 5'b10110;

    // Group by register read behavior
    wire decode_readA_rd = decode_is_bne | decode_is_blt | decode_is_jr;
    wire decode_readB_rd = decode_is_sw;            // sw reads rd [26:22] as store value
    wire decode_readB_rs = decode_is_bne | decode_is_blt;  // branches read rs [21:17] to compare

    // bex reads $r30 (rstatus) to check if nonzero
    assign ctrl_readRegA = decode_is_bex ? 5'd30 :
                           decode_readA_rd ? fd_ins[26:22] : fd_ins[21:17];
    assign ctrl_readRegB = decode_readB_rd ? fd_ins[26:22] :
                           decode_readB_rs ? fd_ins[21:17] :
                           is_R_type       ? fd_ins[16:12] : 5'b0;

    // Flush DX latch to NOP when branch/jump taken
    wire [127:0] dx_latch_in;
    // Insert NOP bubble on branch flush OR load-use stall
    assign dx_latch_in = (take_branch | stall_hazard) ? 128'b0 : {fd_Out[63:32], data_readRegA, data_readRegB, fd_ins};
    // During multdiv stall, freeze DX (keep mul/div instruction); otherwise allow updates
    reg_Nbit #(.WIDTH(128)) dx_latch(.readOut(dx_Out), .writeIn(dx_latch_in), .clock(~clock), .resetn(reset), .writeEnable(~stall_multdiv));

    //EXECUTE STAGE

    wire [31:0] dx_ins;
    wire [31:0] sign_extended_immediate, data_operandA, data_operandB;
    wire [4:0] alu_op, ctrl_shiftamt;
    wire [16:0] i_type_immediate;

    wire execute_is_addi, execute_is_sw, execute_is_lw;
    wire execute_is_i_type;

    wire [31:0] alu_out;
    wire [31:0] b_out;
    wire less_than, not_equal, overflow;

    assign dx_ins = dx_Out[31:0];

    assign i_type_immediate = dx_ins[16:0];

    assign sign_extended_immediate[31:17] = {15{i_type_immediate[16]}};
    assign sign_extended_immediate[16:0] = i_type_immediate;

    assign execute_is_addi = dx_ins[31:27] == 5'b00101;
    assign execute_is_sw = dx_ins[31:27] == 5'b00111;
    assign execute_is_lw = dx_ins[31:27] == 5'b01000;
    assign is_bne = dx_ins[31:27] == 5'b00010;
    assign is_blt = dx_ins[31:27] == 5'b00110;

    wire execute_is_j, execute_is_jal, execute_is_jr, execute_is_bex, execute_is_setx;
    assign execute_is_j    = dx_ins[31:27] == 5'b00001;
    assign execute_is_jal  = dx_ins[31:27] == 5'b00011;
    assign execute_is_jr   = dx_ins[31:27] == 5'b00100;
    assign execute_is_bex  = dx_ins[31:27] == 5'b10110;
    assign execute_is_setx = dx_ins[31:27] == 5'b10101;

    // All I-type instructions that use ALU as: regA + sign_extended_immediate
    assign execute_is_i_type = execute_is_addi | execute_is_sw | execute_is_lw;

    // --- Load-use stall detection ---
    // If Execute has lw and Decode reads the loaded register, stall for one cycle
    // Exclude j/jal/setx from stall check — their bit fields [21:17] are part of the target,
    // not actual register references, and could false-match
    wire decode_no_stall = (fd_ins[31:27] == 5'b00001) |   // j
                           (fd_ins[31:27] == 5'b00011) |   // jal
                           (fd_ins[31:27] == 5'b10101);    // setx
    assign stall_hazard = execute_is_lw & (dx_ins[26:22] != 5'b0) & ~decode_no_stall &
                          ((dx_ins[26:22] == ctrl_readRegA) | (dx_ins[26:22] == ctrl_readRegB));

    // --- Data forwarding (bypassing) ---
    // References wires from Memory/Writeback stages (assigned later in file, resolved concurrently)

    // Which registers does the Execute instruction read?
    wire [4:0] execute_srcA, execute_srcB;
    wire execute_is_r_type;
    assign execute_is_r_type = dx_ins[31:27] == 5'b00000;

    assign execute_srcA = execute_is_bex ? 5'd30 :
                          (is_bne | is_blt | execute_is_jr) ? dx_ins[26:22] :
                          dx_ins[21:17];

    assign execute_srcB = execute_is_sw ? dx_ins[26:22] :
                          (is_bne | is_blt) ? dx_ins[21:17] :
                          execute_is_r_type ? dx_ins[16:12] :
                          5'b0;

    // Memory stage (XM) destination register and write enable
    wire [4:0] xm_dest;
    wire xm_writes;
    wire xm_is_jal_m  = xm_ins[31:27] == 5'b00011;
    wire xm_is_setx_m = xm_ins[31:27] == 5'b10101;
    assign xm_dest = xm_is_jal_m ? 5'd31 : xm_is_setx_m ? 5'd30 : xm_ins[26:22];
    assign xm_writes = ~((xm_ins[31:27] == 5'b00111) |   // sw
                         (xm_ins[31:27] == 5'b00010) |   // bne
                         (xm_ins[31:27] == 5'b00110) |   // blt
                         (xm_ins[31:27] == 5'b00001) |   // j
                         (xm_ins[31:27] == 5'b00100) |   // jr
                         (xm_ins[31:27] == 5'b10110));   // bex

    // Writeback stage (MW) destination and write enable — reuse existing outputs
    // ctrl_writeReg already muxed for jal→$r31, setx→$r30
    // ctrl_writeEnable already gated for non-writing instructions

    // MX bypass: forward from Memory stage (skip for lw — data not ready yet)
    wire mx_forward_A, mx_forward_B;
    assign mx_forward_A = (xm_dest != 5'b0) & xm_writes & (xm_dest == execute_srcA) & ~mem_is_lw;
    assign mx_forward_B = (xm_dest != 5'b0) & xm_writes & (xm_dest == execute_srcB) & ~mem_is_lw;

    // WX bypass: forward from Writeback stage (MX has priority if both match)
    wire wx_forward_A, wx_forward_B;
    assign wx_forward_A = (ctrl_writeReg != 5'b0) & ctrl_writeEnable & (ctrl_writeReg == execute_srcA) & ~mx_forward_A;
    assign wx_forward_B = (ctrl_writeReg != 5'b0) & ctrl_writeEnable & (ctrl_writeReg == execute_srcB) & ~mx_forward_B;

    // Select forwarded or original register values
    wire [31:0] forwarded_A, forwarded_B;
    assign forwarded_A = mx_forward_A ? xm_o :
                         wx_forward_A ? mw_Out[95:64] :
                         dx_Out[95:64];

    assign forwarded_B = mx_forward_B ? xm_o :
                         wx_forward_B ? mw_Out[95:64] :
                         dx_Out[63:32];

    assign data_operandA = forwarded_A;
    assign b_out = forwarded_B;

    // Operand B: immediate for I-type, forwarded register value for R-type and branches
    mux_2 #(.WIDTH(32)) operand_B_select(.select(execute_is_i_type), .in0(forwarded_B), .in1(sign_extended_immediate), .out(data_operandB));

    // ALU op: ADD for I-type, SUB for branches (needed for isLessThan), R-type function code otherwise
    assign alu_op = execute_is_i_type ? 5'b00000 :
                    (is_bne | is_blt) ? 5'b00001 :
                    dx_ins[6:2];

    // Shift amount: 0 for I-type and branches, R-type shamt otherwise
    assign ctrl_shiftamt = (execute_is_i_type | is_bne | is_blt) ? 5'b0 : dx_ins[11:7];

    alu execute_alu(.data_operandA(data_operandA), .data_operandB(data_operandB), .ctrl_ALUopcode(alu_op), .ctrl_shiftamt(ctrl_shiftamt), .data_result(alu_out), .isNotEqual(not_equal), .isLessThan(less_than), .overflow(overflow));

    // --- ALU exception detection ---
    // On overflow, replace instruction with fake setx so existing $r30 write logic handles it
    wire is_add_op = execute_is_r_type & (dx_ins[6:2] == 5'b00000);
    wire is_sub_op = execute_is_r_type & (dx_ins[6:2] == 5'b00001);
    wire alu_exception = overflow & (is_add_op | execute_is_addi | is_sub_op);

    wire [31:0] alu_status;
    assign alu_status = (is_add_op & overflow)      ? 32'd1 :
                        (execute_is_addi & overflow) ? 32'd2 :
                        (is_sub_op & overflow)       ? 32'd3 :
                        32'd0;

    // Fake setx instruction: opcode 10101 + status value as target
    wire [31:0] exception_ins;
    assign exception_ins = {5'b10101, alu_status[26:0]};

    // --- Multiply/Divide ---
    wire execute_is_mult = execute_is_r_type & (dx_ins[6:2] == 5'b00110);
    wire execute_is_div  = execute_is_r_type & (dx_ins[6:2] == 5'b00111);
    wire execute_is_multdiv = execute_is_mult | execute_is_div;

    wire [31:0] multdiv_result;
    wire multdiv_exception, multdiv_resultRDY;
    wire md_in_progress;

    // Only pulse ctrl_MULT/ctrl_DIV on the first cycle (not during stall)
    wire ctrl_mult_pulse = execute_is_mult & ~md_in_progress;
    wire ctrl_div_pulse  = execute_is_div  & ~md_in_progress;

    multdiv md_unit(.data_operandA(data_operandA), .data_operandB(data_operandB),
        .ctrl_MULT(ctrl_mult_pulse), .ctrl_DIV(ctrl_div_pulse), .clock(clock),
        .data_result(multdiv_result), .data_exception(multdiv_exception),
        .data_resultRDY(multdiv_resultRDY));

    // md_in_progress tracking:
    // - Set to 1 on start cycle (ctrl pulse)
    // - Stays 1 while computing (resultRDY=0 after counter clears)
    // - Clears to 0 when resultRDY=1 (genuine completion)
    // - Stays 0 when idle
    // Uses d input to control: d = ctrl_pulse | (md_in_progress & ~resultRDY)
    // en=1 always, so it updates every rising edge. clr only on reset.
    wire md_progress_d = (ctrl_mult_pulse | ctrl_div_pulse) | (md_in_progress & ~multdiv_resultRDY);
    dffe_ref md_progress_reg(.q(md_in_progress), .d(md_progress_d), .clk(clock),
        .en(1'b1), .clr(reset));

    // Stall when:
    // 1. First cycle: ctrl pulse active (md_in_progress not yet set)
    // 2. Subsequent: md_in_progress=1 and resultRDY=0
    // Both covered by: execute_is_multdiv & (ctrl_pulse | (md_in_progress & ~resultRDY))
    assign stall_multdiv = execute_is_multdiv &
                           ((ctrl_mult_pulse | ctrl_div_pulse) | (md_in_progress & ~multdiv_resultRDY));

    // Multdiv exception: overflow (mul) or divide-by-zero (div)
    wire multdiv_has_exception = execute_is_multdiv & multdiv_exception & multdiv_resultRDY;
    wire [31:0] multdiv_status = execute_is_mult ? 32'd4 : 32'd5;
    wire [31:0] multdiv_exception_ins = {5'b10101, multdiv_status[26:0]};

    // --- Branch and jump logic ---

    // Branch condition evaluation
    wire do_bne, do_blt, do_bex, do_branch, do_jump;
    assign do_bne = is_bne & not_equal;
    assign do_blt = is_blt & less_than;
    assign do_bex = execute_is_bex & not_equal;  // bex: $r30 != $r0 (i.e. $rstatus != 0)
    assign do_branch = do_bne | do_blt;
    assign do_jump = execute_is_j | execute_is_jal | execute_is_jr;
    assign take_branch = do_branch | do_jump | do_bex;

    // Branch target: dx_PC + 1 + N (two ALU additions)
    wire [31:0] dx_PC;
    assign dx_PC = dx_Out[127:96];

    wire [31:0] dx_PC_plus_one;
    alu branch_pc_alu(.data_operandA(dx_PC), .data_operandB(32'b1),
        .ctrl_ALUopcode(5'b0), .ctrl_shiftamt(5'b0), .data_result(dx_PC_plus_one),
        .isNotEqual(), .isLessThan(), .overflow());

    wire [31:0] branch_target;
    alu branch_target_alu(.data_operandA(dx_PC_plus_one), .data_operandB(sign_extended_immediate),
        .ctrl_ALUopcode(5'b0), .ctrl_shiftamt(5'b0), .data_result(branch_target),
        .isNotEqual(), .isLessThan(), .overflow());

    // Jump target: bits [26:0] zero-extended for j/jal, register value for jr
    wire [31:0] jump_target;
    assign jump_target = {5'b0, dx_ins[26:0]};

    // Select final branch/jump target
    assign branch_jump_target = execute_is_jr ? data_operandA :
                                do_branch     ? branch_target :
                                jump_target;

    // For jal, pass PC+1; for setx, pass target; for exception, pass status value; for multdiv, pass result
    wire [31:0] xm_data_in;
    assign xm_data_in = execute_is_jal      ? dx_PC_plus_one :
                         execute_is_setx     ? {5'b0, dx_ins[26:0]} :
                         alu_exception       ? alu_status :
                         multdiv_has_exception ? multdiv_status :
                         execute_is_multdiv  ? multdiv_result :
                         alu_out;

    // On exception (ALU or multdiv), replace instruction with fake setx so Writeback writes to $r30
    wire [31:0] xm_ins_in;
    assign xm_ins_in = alu_exception       ? exception_ins :
                        multdiv_has_exception ? multdiv_exception_ins :
                        dx_Out[31:0];

    // During multdiv stall, insert NOP into XM latch; otherwise pass normal data
    wire [95:0] xm_latch_in;
    assign xm_latch_in = stall_multdiv ? 96'b0 : {xm_data_in, b_out, xm_ins_in};
    reg_Nbit #(.WIDTH(96)) xm_latch(.readOut(xm_Out), .writeIn(xm_latch_in), .clock(~clock), .resetn(reset), .writeEnable(1'b1));

    //MEMORY STAGE
    // xm_o, xm_b, xm_ins, mem_is_sw, mem_is_lw declared at top (forward declarations)

    assign mem_is_sw = xm_ins[31:27] == 5'b00111;
    assign mem_is_lw = xm_ins[31:27] == 5'b01000;

    assign xm_o = xm_Out[95:64];
    assign xm_b = xm_Out[63:32];
    assign xm_ins = xm_Out[31:0];

    // DMEM interface
    assign address_dmem = xm_o;       // ALU result = computed memory address
    assign wren = mem_is_sw;           // write enable only for sw

    // WM bypass: if Writeback is writing to the register that sw wants to store, forward that value
    wire wm_forward;
    assign wm_forward = mem_is_sw & ctrl_writeEnable & (ctrl_writeReg != 5'b0) & (ctrl_writeReg == xm_ins[26:22]);
    assign data = wm_forward ? mw_Out[95:64] : xm_b;

    // For lw, pass q_dmem into writeback instead of ALU result
    wire [31:0] mw_data_in;
    assign mw_data_in = mem_is_lw ? q_dmem : xm_o;

    reg_Nbit #(.WIDTH(96)) mw_latch(.readOut(mw_Out), .writeIn({mw_data_in, xm_b, xm_ins}), .clock(~clock), .resetn(reset), .writeEnable(1'b1));

    //WRITEBACK STAGE
    wire [31:0] mw_ins;

    assign mw_ins = mw_Out[31:0];

    assign data_writeReg = mw_Out[95:64];

    // Disable register writes for instructions that should not write back
    wire writeback_is_sw  = mw_ins[31:27] == 5'b00111;
    wire writeback_is_bne = mw_ins[31:27] == 5'b00010;
    wire writeback_is_blt = mw_ins[31:27] == 5'b00110;
    wire writeback_is_j   = mw_ins[31:27] == 5'b00001;
    wire writeback_is_jr  = mw_ins[31:27] == 5'b00100;
    wire writeback_is_bex = mw_ins[31:27] == 5'b10110;

    assign ctrl_writeEnable = ~writeback_is_sw & ~writeback_is_bne & ~writeback_is_blt
                            & ~writeback_is_j & ~writeback_is_jr & ~writeback_is_bex;

    // jal writes to $r31, setx writes to $r30, all others write to rd [26:22]
    wire writeback_is_jal  = mw_ins[31:27] == 5'b00011;
    wire writeback_is_setx = mw_ins[31:27] == 5'b10101;
    assign ctrl_writeReg = writeback_is_jal  ? 5'd31 :
                           writeback_is_setx ? 5'd30 :
                           mw_ins[26:22];
    
endmodule
