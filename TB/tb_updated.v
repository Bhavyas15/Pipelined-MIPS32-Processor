`timescale 1ns / 1ps

module tb_updated;
    reg clk1, clk2;
    integer k;
    MIPS32_pipelined_forwarding_jump mips(
        .clk1(clk1),
        .clk2(clk2)
    );
    initial begin
        clk1=0;
        clk2=0;
        repeat(70) begin// generating 2 phased clock
            #5 clk1=~clk1;
            #5 clk2=~clk2;
        end    
    end
    
    initial begin
    
    mips.PC = 0;
    mips.HALTED = 0;
    mips.TAKEN_BRANCH = 0;
    
    mips.IF_ID_IR = 0;
    mips.IF_ID_NPC = 0;
    mips.ID_EX_IR = 0;
    mips.ID_EX_NPC = 0;
    mips.EX_MEM_IR = 0;
    mips.EX_MEM_ALUOUT = 0;
    mips.MEM_WB_IR = 0;
    mips.MEM_WB_ALUOUT = 0;
    
    mips.ID_EX_TYPE = 0;
    mips.EX_MEM_TYPE = 0;
    mips.MEM_WB_TYPE = 0;
    
    mips.ID_EX_LINK_REG = 0;
    mips.EX_MEM_LINK_REG = 0;
    mips.MEM_WB_LINK_REG = 0;
    mips.MEM_WB_LINK_REG = 0;
    
//        Example 1 - EX->EX Forwarding
//        for (k=0;k<31;k=k+1) begin
//            mips.REGBANK[k]=k;
//        end
//        mips.MEM[0] = 32'h2801000a;   // ADDI R1,R0,10
//        mips.MEM[1] = 32'h28220005;   // ADDI R2,R1,5
//        mips.MEM[2] = 32'h28430002;   // ADDI R3,R2,2
//        mips.MEM[3] = 32'hfc000000;   // HALT
//        mips.HALTED=0;
//        mips.PC=0;
//        mips.TAKEN_BRANCH=0;
//        #200;
//        $display("Example 1 \nR1=%d \nR2=%d \nR3=%d \n\n",
//                  mips.REGBANK[1],      // R1 = 10
//                  mips.REGBANK[2],      // R2 = R1 + 5 = 15
//                  mips.REGBANK[3]);     // R3 = R2 + 2 = 17
        
//        Example 2 - Fxd B 
//        for (k=0;k<31;k=k+1)
//              mips.REGBANK[k]=k;
//          mips.MEM[0] = 32'h2801000a;   // ADDI R1,R0,10
//          mips.MEM[1] = 32'h00211000;   // ADD R2,R1,R1
//          mips.MEM[2] = 32'hfc000000;
//          mips.HALTED=0;
//          mips.PC=0;
//          mips.TAKEN_BRANCH=0;
//          #200;
//          $display("Example 2 \nR1=%d \nR2=%d" \n\,
//                    mips.REGBANK[1],
//                    mips.REGBANK[2]);
      
//        EXAMPLE 3 - Load-use forwarding
//        for (k=0;k<31;k=k+1)
//            mips.REGBANK[k]=k;
//        mips.MEM[100] = 50;
//        mips.MEM[0] = 32'h280a0064;   // ADDI R10,R0,100
//        mips.MEM[1] = 32'h21410000;   // LW R1,0(R10)
//        The two-phase pipeline makes the load data available in the MEM stage (clk2) before the dependent instruction reaches the EX stage (clk1), allowing MEM_WB_LMD to be forwarded in time without needing a NOP.
//        mips.MEM[2] = 32'h28220005;   // ADDI R2,R1,5
//        mips.MEM[3] = 32'hfc000000;
//        mips.HALTED=0;
//        mips.PC=0;
//        mips.TAKEN_BRANCH=0;
//        #300;
//        $display("Example 3 \nR1=%d \nR2=%d \n\n",
//                mips.REGBANK[1],
//                mips.REGBANK[2]);
        
//        Example 4 - J instruction
//        for (k=0; k<1024; k=k+1)
//            mips.MEM[k] = 32'h00000000;
//        for (k=0;k<31;k=k+1)
//            mips.REGBANK[k]=0;  
//        // R1 = 10
//        mips.MEM[0] = 32'h2801000a;
//        // J +2
//        mips.MEM[1] = {6'b010000,26'd2};
//        // should be skipped
//        mips.MEM[2] = 32'h28010063;
//        // target
//        mips.MEM[4] = 32'h28020014;
//        mips.MEM[5] = 32'hfc000000;
//        #300;
//        $display("Example 4 \nR1=%d \nR2=%d \n\n",
//                  mips.REGBANK[1],
//                  mips.REGBANK[2]);
        
//        Example 5 - JAL/JR
        for (k=0;k<31;k=k+1)
            mips.REGBANK[k]=0;
        // JAL to function
        mips.MEM[0] = {6'b010001,26'd2};
        // should execute after return
        mips.MEM[1] = 32'h2801000a;
        // HALT
        mips.MEM[2] = 32'hfc000000;
        // FUNCTION:
        mips.MEM[3] = 32'h28020014;
        // JR R31
        mips.MEM[4] = {6'b010010,5'd31,21'd0};
        #500;
        $display("Example 5 \nR1=%d \nR2=%d \nR31=%d \n\n",
                  mips.REGBANK[1],
                  mips.REGBANK[2],
                  mips.REGBANK[31]);  
        $finish;
        
    end
    
endmodule
