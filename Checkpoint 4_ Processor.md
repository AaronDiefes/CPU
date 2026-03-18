# Project Checkpoint 4

## Processor

### **Logistics**

This is the fourth Project Checkpoint for our processor. Like CP3, it will be due in three phases:

* CP4 milestone 1: “Baby CPU”  
  * Just needs to support basic ALU instructions, no control flow or memory.  
  * **Worth 10% of the final CP4 submission grade.**  
* CP4 milestone 2: “Hazardous CPU”  
  * Needs to support the full ISA, but tests will not have any data hazards, so pipeline stalling and bypassing are not needed.  
  * **Worth 10% of the final CP4 submission grade.**  
* CP4: “Complete CPU”  
  * Full pipelined CPU with proper bypassing and stalling.  
  * **Ultimate deadline for the main gradescope assignment “CP4 final: CPU”.**  
  * **Worth 70% of the final CP4 submission grade.**  
* Processor Defense   
  * Explain how your processor works and answer some questions. 

Additionally:

* All deadlines for the above are on the course site, see the “Grading” section for details.   
* Late Penalty: no submissions accepted without an official extension granted by the Professor  
* It is recommended to test your design on Vivado to make sure that your design meets the timing requirements (25 MHz).   
* Part of your grade includes a defense presentation for your CPU.  
* Provided files:  
  * **Fork the Processor Toolchain repository from the [Course GitLab](https://gitlab.oit.duke.edu/dashboard/groups).** Expand the *Kits* Group to find the ECE 350 group. If you need help forking, check out the [Git Setup Document](https://docs.google.com/document/d/1yTgAMt511NsHbNm4u5v4_3lDaHDfIzQTBqMd2rstJxM/edit?tab=t.0#heading=h.krj7x2tq9xbq). You may also want to add your ALU, regfile, and multdiv forks as [submodules](https://docs.google.com/document/d/1yTgAMt511NsHbNm4u5v4_3lDaHDfIzQTBqMd2rstJxM/edit?tab=t.0#heading=h.nfbzr8rn9jnm).   
  * [**Assembler**](https://drive.google.com/file/d/1sn_atw-brc2qosqzlecR2_rdHy3az4eE/view?usp=sharing): Python assembler to assemble .s files into .mem files. This is also bundled with the toolchain.  
  * [**Banned Verilog Checker**](https://drive.google.com/file/d/1lRFS4hbPQv0UwX6QR5BV6Bn2tKzbce0o/view?usp=drive_link): the toolchain is bundled with a banned Verilog checker so you can make sure your code follows the rules outlined [here](#permitted-and-banned-verilog). Please note that the provided checker may contain false positives and false negatives. Your final Gradescope submission will be checked manually for banned Verilog constructs. You can run it manually with the following command:

    python run.py \-d \<PATH\_TO\_PROC\_FOLDER\> \-l 4  

    

    The command below runs the banned Verilog checker and also displays all genvars present in your code with the \-g genvar flag set to t for true, and you should manually check that none of your genvars contain any of the banned verilog:


  python run.py \-d \<PATH\_TO\_PROC\_FOLDER\> \-l 4 \-g t

    

  * [**Provided components**](https://drive.google.com/file/d/1rc3-0uNmZEioLbseKUUGm2Z7DKFDT0Dg/view?usp=sharing): If a prior checkpoint gave you major trouble, you can use one of these provided behavioral components, but at a potential penalty. 

### **Introduction**

Design and simulate a **five-stage** single-issue **32-bit processor**, as described in class, using Verilog. Please make sure that your design:

* Integrates your register file, ALU, and multdiv units  
  * You *may* use the provided behavioral components instead of your own units; they are linked above.   
  * **NOTE**: using your own components is graded more generously in the processor defense \- we urge you to use your own modules unless your components are truly dysfunctional, since the processor tests are less strenuous on regfile and multdiv in particular.  
* Uses pipeline "latches" as described in class (and review from ECE/CS 250\)  
* Implements bypassing to maximize efficiency (i.e. avoid stalls)  
* Handles hazards

We will post clarifications, updates, etc. on Ed so please monitor the threads there.

### **Module Interface**

###### *Designs that do not adhere to the following specification will incur significant penalties.*

Please follow the base code **and read through it**. The kit includes two wrapper files that allow for integrating all of your required components together for testing and programming the FPGA.

### **Permitted and Banned Verilog** {#permitted-and-banned-verilog}

###### *Designs that do not adhere to the following specifications will incur significant penalties.* 

No "megafunctions" or built-in modules.

Use **only** structural Verilog like:

* ##### and and\_gate(output\_1, input\_1, input\_2 ... );

**Do not use** behavioral Verilog like:

* if (some\_condition)  
* Switch  
* For  
* Always  
* initial  
* Addition/subtraction/multiplication/division operands (+, \-, \*, /)  
* Comparators not explicitly allowed below such as \<, \>, etc. 

Behavioral Verilog is fine in provided modules (e.g., *dffe\_ref*, *RAM*, etc.)

However, feel free to use the following syntactic sugar and primitives:

* ##### primitive gates (e.g. and, or, xnor, etc)

* ##### assign ternary\_output \= condition ? if\_true : if\_false;

* parameters  
* genvars  
* assign statements that simply assign one wire to another  
  * assign x \= y;  
  * assign x\[15:14\] \= y\[9:8\];  
* &, &&, |, ||, \<\<, \<\<\<, \>\>, \>\>\>, \~, \!  
* \== and \!= comparators

Finally, you are **not permitted to use any machine-generated Verilog** *except* for things you make yourself (e.g. a Python script you write to emit Verilog). This includes avoiding any LLM-based systems (ChatGPT, Copilot, Gemini, Claude, etc.), as well as the Verilog generator in Logisim. 

### 

### **Other Specifications**

###### *Designs that do not adhere to the following specifications will incur significant penalties.*

Your design must operate correctly with a 25 MHz clock. Also, please remember that we are ultimately deploying these modules on our FPGAs. Therefore, when setting up your project in Vivado, be sure to pick the correct device (check the “Hardware Design Setup” found under Resources \> Setup Guides on the course website). Other requirements include:

1. Instructions that change control flow (bne, blt, j, jal, jr) do not have a delay slot  
   (i.e., the instruction after a taken branch doesn’t happen, which is the natural situation)  
2. Memory rules:  
   1. Memory is word-addressed (32-bits per read/write)  
   2. Instruction and data memory are separate  
3. After a reset, all register values should be 0 and program execution begins from instruction memory address 0\. Instruction and data memory is not reset. 

#### **Stalls, Hazards, Bypasses, Oh My\!**

In descending order of priority, we care about:

1. **Correctness**: you must detect and avoid hazards  
2. **Efficiency**: use bypass logic to make your processor as efficient as possible

#### **Register Naming**

We use two conventions for naming registers:

* $*i* or $r*i*, e.g. $r23 or $23; this refers to the same register, i.e. register 23

#### **Special Registers**

* $r0 should always be zero  
  * Pro-tip: make sure your bypass logic handles this  
* $r30 is the status register, also called $rstatus  
  * It may be set and overwritten like a normal register; however, as indicated in the ISA, it can also be set when certain exceptions occur  
  * **Exceptions take precedent** when writing to $r30  
* $r31 or $ra; is the return address register, used during a jal instruction  
  * It may also be set and overwritten like normal register

### **Submission Instructions**

###### *Submissions which do not adhere to the following specifications will incur significant penalties.*

#### **Writing Code**

* We recommend you use a private GitLab repo to manage your codebase, and to branch off of master to implement your projects and merge changes back into master when you’ve completed a feature or you want to test  
* You are allowed (and encouraged) to use subfolders to better manage your files.  
* Your wires should follow clear naming standards. For example, if a wire comes from the DX latch, it should be prefixed with dx (e.g., dx\_insn\_out)

### **Grading**

#### **Preliminary Milestone 1: “Baby CPU”**

You must submit a version of your processor that passes the **basic arithmetic** tests (tests 1.1 and 1.2) on Gradescope by the deadline listed on the course site. These tests will test your processor for correctness and efficiency. The contents of your regfile will be extracted to check your process for correctness. The cycle at which your regfile is checked will be used to test the efficiency of your processor. These tests will not have data hazards, so bypassing/stalls are not needed at this point.

We recommend you start with a pipelined CPU from the beginning, as we’ve found this is easier than trying to “retrofit” a CPU with pipelining later. 

Your grade on this milestone will be 10% of your overall CP4 grade. 

#### **Preliminary Milestone 2: “Hazardous CPU”**

You must submit a version of your processor that passes all provided milestone 2 tests on Gradescope by the deadline listed on the course site. These tests will test your processor for correctness and efficiency, but are structured so there are no data hazards (data dependencies within 2 cycles are either not present, or prevented by inserted nops). As a result, implementations without proper stall/bypass logic should still work. As before, the contents of your regfile will be extracted to check your process for correctness, and the cycle at which your regfile is checked will be used to test the efficiency of your processor. 

Your grade on this milestone will be 10% of your overall CP4 grade. 

#### **Overall Grading: “Complete CPU”**

The final Gradescope will test your CPU in its final form, complete with bypassing and stalls.

Further, beyond Gradescope, Grading will be different from what it has been for the other project checkpoints. Your grade will consist of:

* \[80%\] The **correctness** of your processor per GradeScope  
* \[10%\] Results of **milestone 1**  
* \[10%\] Results of **milestone 2**  
* A **presentation** defending your processor design. If you are significantly unable to explain and defend your processor, a penalty may be assessed.  
* A **technical report** (*optional extra credit* for design if you score poorly)

As the deadlines approach, emails will be sent about scheduling.

#### 

#### **Presentation**

* After the submission deadline, you will meet with TA’s to defend your processor design and accuracy  
* Prepare a presentation (not necessarily a powerpoint, but there should be a visual element) to explain the function of your processor to the TAs  
* You should use this opportunity especially to talk about parts of your processor design that gave you difficulty, and what your approaches were in solving or attempting to solve them  
* Focus on your processor design and you should be able to justify your design choices  
* Your presentation should be 5–10 minutes (**hard max** at 10 minutes) and with 10 minutes for questions  
* Grading: If you are significantly unable to explain and defend your processor, a penalty may be assessed.

#### **Technical Report**

* This report is **optional, but must be submitted to Gradescope by the deadline listed on the course site**. If your processor scores poorly, this report will be considered to improve your design score.  
* Your report should cover the details of your processor design, including regfile, ALU, and multdiv  
* Your report must be **no longer than 4 pages.**  
* You should include:  
  * A brief overview on your processor design  
  * Anything unique to your design  
    * Why did you make this/these choices?  
  * Anything broken in your processor  
    * How do you know it is broken? How did you perform testing?  
    * How did you try to fix it?  
    * How can these issues be fixed?

#### **Correctness**

* We will use an autograder similar to other checkpoints to verify basic functionality of your processor  
* We will use your highest scoring submission **before the deadline** on gradescope for you


### 

### **ISA**

| Instruction | Opcode (ALU op) | Type | Operation |
| :---- | :---- | :---- | :---- |
| add $rd, $rs, $rt | 00000 (00000) | R | $rd \= $rs \+ $rt $rstatus \= 1 if signed overflow |
| addi $rd, $rs, N | 00101 | I | $rd \= $rs \+ N $rstatus \= 2 if signed overflow |
| sub $rd, $rs, $rt | 00000 (00001) | R | $rd \= $rs \- $rt $rstatus \= 3 if signed overflow |
| and $rd, $rs, $rt | 00000 (00010) | R | $rd \= $rs & $rt |
| or $rd, $rs, $rt | 00000 (00011) | R | $rd \= $rs | $rt |
| sll $rd, $rs, shamt | 00000 (00100) | R | $rd \= $rs \<\< shamt |
| sra $rd, $rs, shamt | 00000 (00101) | R | $rd \= $rs \>\>\> shamt |
| mul $rd, $rs, $rt | 00000 (00110) | R | $rd \= $rs \* $rt $rstatus \= 4 if signed overflow |
| div $rd, $rs, $rt | 00000 (00111) | R | $rd \= $rs / $rt $rstatus \= 5 if exception |
| sw $rd, N($rs) | 00111 | I | MEM\[$rs \+ N\] \= $rd |
| lw $rd, N($rs) | 01000 | I | $rd \= MEM\[$rs \+ N\] |
| j T | 00001 | JI | PC \= T |
| bne $rd, $rs, N | 00010 | I | if ($rd \!= $rs) PC \= PC \+ 1 \+ N |
| jal T | 00011 | JI | $r31 \= PC \+ 1, PC \= T |
| jr $rd | 00100 | JII | PC \= $rd |
| blt $rd, $rs, N | 00110 | I | if ($rd \< $rs) PC \= PC \+ 1 \+ N |
| bex T | 10110 | JI | IF ($rstatus \!= 0\) PC \= T |
| setx T | 10101 | JI | $rstatus \= T |
| custom\_r $rd, $rs, $rt | 00000  (01000 \- 11111\) | R | $rd \= custom\_r($rs, $rt) *(For use on Final Project)* |
| custom ... | xxxxx+ | X | *(For use on Final Project)* |

### **Instruction Machine Code Format**

| Instruction Type | Instruction Format |
| :---- | :---- |
| R |  Opcode \[31:27\] $rd \[26:22\] $rs \[21:17\] $rt \[16:12\] shamt \[11:7\] ALU op \[6:2\] Zeroes \[1:0\]  |
| I |  Opcode \[31:27\] $rd \[26:22\] $rs \[21:17\] Immediate (N) \[16:0\]  |
| JI |  Opcode \[31:27\] Target (T) \[26:0\]  |
| JII |  Opcode \[31:27\] $rd \[26:22\] Zeroes \[21:0\]  |

**ISA Clarifications**

1. I-type immediate field \[16:0\] (N) is signed and is sign-extended to a signed 32-bit integer  
2. JII-type target field \[26:0\] (T) is unsigned. PC and STATUS registers’ upper bits \[31:27\] are guaranteed to never be used

### **Timing**

For this checkpoint, you will have to use both the rising and falling edges of the clock to fully utilize your pipeline. In the wrapper file, we have set your regfile, RAM, and ROM to use the rising edge of the clock. This means that the results of your operations may not be correct until the rising edge after its inputs have been provided. This means that your pipeline latches must be updated on the falling edge of the clock. This ensures that your inputs are stable by the next rising edge and your results are stable on the next rising edge of the clock. The following figure shows two separate examples of how the regfile and the RAM interact with the pipeline latches. In the example, the regfile’s ctrl\_readRegA and B ports are the same as the ctrl\_writeReg (so that the output port reflects any changes in the regfile). 

### **Testing**

#### **File Structure**

We will initially complete this design using Icarus Verilog, though you will eventually run this design on your FPGA as a part of your final project. This testbench loads a memory file into your instruction memory and creates an “\_actual.txt” file containing every cycle where a register is written to (ignores register zero). If available, an “\_exp.txt” file will tell the testbench to run for a specified number of cycles. The  “\_exp.txt” file will also be used to verify the contents of your regfile. If you are using the processor testing toolchain, any differences will be displayed on the generated webpage. These differences are printed to the terminal if you are not. 

To pass this checkpoint, you may need to create your own assembly files to test your processor’s functionality. If you are using the toolchain, refer to the “Adding New Tests” section of the README.md to add new tests. You can also assemble your files using the provided assembler (linked at the top of this document). 

We have created a file structure to help you better organize the files used in this checkpoint. Inside of the “test\_files” folder, there are four folders: “assembly\_files”, “memory\_files”, “output\_files”, and “verification\_files”. The processor testing toolchain will automatically populate the “memory\_files” folder with .mem files. If you are compiling manually, you must add any memory file you plan on using to the “memory\_files” folder. The GTKWave output file from running a test will be written to the “output\_files” folder. 

If you wish to use verification files to test your design, they must be located in the “verification\_files” folder. The name of the file must be the name of the corresponding memory file followed by “\_exp.txt”. For example, the corresponding verification file of nop.mem is nop\_exp.txt. The first line of the file must specify the number of cycles before going into verification mode. For example, the included nop.mem file runs for N cycles, so the first line of the nop\_exp.txt would be: 

  	num cycles:N  

The following lines must specify the value for any register in the regfile (0-31). You can omit registers that you do not want to check and they can be written in any order. For example, the following lines of nop\_exp.txt would be as follows

  	r0=0  
  	r1=0  
...  
r31=0  

For more examples of these files, refer to the provided files in the “verification\_files” folder. This file is not required to test your processor. If a memory file does not have a corresponding verification file, then the testbench defaults to running for 100 cycles and will still create an output GTKWave file.

We also encourage you to write a testbench for each module you make so it is easier to test and debug as you complete smaller portions of the project.  

#### **Processor Toolchain** 

For this checkpoint, you are provided with a toolchain that will automatically compile and test your processor. Fork the proc-toolchain repository from the [Course GitLab](https://gitlab.oit.duke.edu/dashboard/groups)**.** Expand the *Kits* Group to find the ECE 350 group. If you need help forking, check out the [Git Setup Document](https://docs.google.com/document/d/1yTgAMt511NsHbNm4u5v4_3lDaHDfIzQTBqMd2rstJxM/edit?tab=t.0#heading=h.krj7x2tq9xbq). If the toolchain doesn’t work for any reason, you can follow the section below to manually compile and run your processor using Icarus Verilog. 

**Note**: You are welcome to modify the Python source code if you have ideas for features or if you notice a bug. However, you should not change any of the following provided Verilog files: Wrapper.v, RAM.v, ROM.v, and dffe\_ref.v. 

First, add your ALU, regfile, and multdiv module as [submodules](https://docs.google.com/document/d/1yTgAMt511NsHbNm4u5v4_3lDaHDfIzQTBqMd2rstJxM/edit?tab=t.0#heading=h.nfbzr8rn9jnm) in the main/proc folder. Then, you can run the toolchain with the following command:

python autotester.py

##### Results

When the command finishes running, you should see an HTML page pop up with your test results. Each test result will be color-coded as follows:

* Green: all registers match expected output  
* Orange: test passed but iverilog warnings were present  
* Red: one or more registers do not match expected output  
* Gray: test failed to run

Each test block will also contain the following information in this order:

1. Assembly file contents  
2. Number of cycles  
3. Icarus Verilog warnings or errors (if applicable)  
4. Expected output vs. actual output

![][image1]  
Example test results block   
You will also see a “Banned Verilog Check” block at the top of the results page. However, please note that this banned Verilog checker may produce false positives and false negatives. Your final Gradescope submission will be **manually** checked for banned Verilog constructs. Please refer to the “Permitted and Banned Verilog” section of this document for the full list of banned constructs. 

If the code hangs when running the tests, this is likely because you have a combinatorial loop in your code that needs to be removed. For example:

assign a \= b ? c : d; // a relies on b  
assign b \= a ? a : c; // but b also relies on a

##### Adding New Tests

You may want to add your own assembly files to test against. To do this, follow these steps:

1. Place the assembly files to test in the test\_files/assembly\_files directory   
2. Place the corresponding expected files in the test\_files/verification\_files directory. Refer to the "File Structure" section above for instructions on formatting the expected output files, or you can use any of the provided expected files as a reference.  
3. Update your active file to include the name of the new test. This can be found in test\_files/assembly\_files and has the format active\_{name}.txt. The name parameter  is configured by the ACTIVE\_FILE parameter in your config.ini (see below). 

##### Configuration

The toolchain can be configured via the config.ini configuration file. You can refer to the README.md file in the toolchain directory for details, but some of the main points are outlined below. 

* All your Verilog source files must go in the main/proc folder. We have already provided starter files for you in this folder. This source folder can be changed by modifying the PROCS parameter.   
* Each checkpoint (baby, hazardous, and final) has its own corresponding assembly files. You can change the ACTIVE\_FILE parameter to change between these checkpoints. If you want to make your own checkpoints, you can create your own active file in the test\_files/assembly\_files directory. It must have the format active\_{name}.txt.   
* The EN\_MT parameter speeds up Verilog compilation by enabling multithreading. If you are running into compilation issues, set this field to FALSE.  
* The ASM\_COMP parameter can speed up runtime by only recompiling .s files when needed. If the assembler is not running when expected, you can change this field from AUTO to ALWAYS.   
* All other parameters will likely remain unchanged, but you are welcome to play around with them. Explanations for them are available in the README.md file. 

#### **Manual Compilation**

For this checkpoint, you will be creating a large number of Verilog files. Luckily, Icarus allows us to use files containing the names of all of our module files called command files. To quickly create this file, open a terminal (or command prompt) window in the directory containing your files, and use one of the following commands. **Be sure** to copy test\_files/Wrapper\_tb.v to the main/proc directory if you are compiling manually. 

Mac/Linux, if you want a list of all .v files in the current directory:  
	ls \*.v | sort \-f \> FileList.txt

Mac/Linux, if you want a list of all .v files here or in a subdirectory:  
	find . \-name "\*.v" | sort \-f \> FileList.txt

Windows classic “cmd” prompt, if you want a list of all .v files in the current directory:  
	dir /b \*.v | sort \> FileList.txt

Windows classic “cmd” prompt, if you want a list of all .v files here or in a subdirectory:  
dir /s /b \*.v | sort \> FileList.txt

Windows PowerShell, if you want a list of all .v files in the current directory:  
	Get-ChildItem \-Name \-Filter \*.v | Sort-Object | Out-File \-FilePath FileList.txt \-Encoding Ascii

Windows PowerShell, if you want a list of all .v files here or in a subdirectory:  
	Get-ChildItem \-Recurse \-Name \-Filter \*.v | Sort-Object |  Out-File \-FilePath FileList.txt \-Encoding Ascii

Once you have your file list, to incorporate your file list, use the “-c” flag to specify your command file. An example its usage is shown below:

iverilog \-o proc \-c FileList.txt

For this checkpoint, we are providing you with two top level modules: “Wrapper.v” and “Wrapper\_tb.v”. “Wrapper.v” will be used to upload your design to an FPGA and “Wrapper\_tb.v” will be used for testing your design’s correctness and efficiency. To test your design, or any part of it, specify the desired testbench by using the “-s” flag. An example of its usage is shown below.

iverilog \-o proc \-c FileList.txt \-s Wrapper\_tb 

Most students find that adding the “-Wimplicit” flag helps them catch errors (usually spelling errors). The command is thus:

iverilog \-o proc \-c FileList.txt \-s Wrapper\_tb \-Wimplicit

This checkpoint is different as we will be specifying the memory file at compilation, rather than at runtime. We will do this using the “-P” flag to specify the desired memory file. The “-P” flag must be followed by the name of the parameter in the design. An example of its usage to load the “sample.mem” file is shown below:

iverilog \-o proc \-c FileList.txt \-s Wrapper\_tb \-P Wrapper\_tb.FILE=\\"sample\\"

Notice the backslashes (\\) preceding the quotes surrounding the name of the memory file. **These are required.**

Finally, run the output file using vvp. There is no need to specify a test as that was done at compilation.

vvp proc

or

./proc

For more information on Icarus flags and Verilog syntax, see the “Testing Verilog Modules” document.

#### **Timing**

Up until now, we have been testing your designs without factoring in gate delays. Icarus Verilog cannot simulate your circuit as it would be implemented on an FPGA. The steps to conduct a timing simulation are in [this document](https://docs.google.com/document/d/1UQcm4GEbemytIxBOrh1yyzpd7fxuql4MAGph3uSeWn0/).

[image1]: <data:image/png;base64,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>