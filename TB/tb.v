`timescale 1ns / 1ps

module tb;
    reg clk1, clk2;
    integer k;
    MIPS32_pipeline mips(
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
        for (k=0;k<31;k=k+1) begin
            mips.REGBANK[k]=k;
        end
        
        //Example 1 
//        mips.MEM[0]=32'h2801000a; //ADDI R1,R0,10
//        mips.MEM[1]=32'h28020014; //ADDI R1,R0,20
//        mips.MEM[2]=32'h28030019; //ADDI R1,R0,30
//        mips.MEM[3]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
//        mips.MEM[4]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
//        mips.MEM[5]=32'h00222000; //ADD R4,R1,R2
//        mips.MEM[6]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
//        mips.MEM[7]=32'h00832800; //ADDI R5,R4,R3
//        mips.MEM[8]=32'hfc000000; //HALT
//        #280
//        for (k=0;k<6;k=k+1)
//            $display("R%1d - %2d",k,mips.REGBANK[k]);
        
        
        //Example 2
//        mips.MEM[0]=32'h28010078; //ADDI R1,R0,120
//        mips.MEM[1]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
//        mips.MEM[2]=32'h20220000; //LW R2, 0(R1)
//        mips.MEM[3]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
//        mips.MEM[4]=32'h2842002d; //ADDI R2,R2,45
//        mips.MEM[5]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
//        mips.MEM[6]=32'h24220001; //SW R2,1(R1)
//        mips.MEM[7]=32'hfc000000; //HALT
//        mips.MEM[120]= 85;
        
//        mips.HALTED=0;
//        mips.PC=0;
//        mips.TAKEN_BRANCH=0;
       
//         #500
//         $display("Mem[120]= %d \n Mem[121] = %4d", mips.MEM[120], mips.MEM[121]);
                 
//        Example 3
        $display("Example 3");
        mips.MEM[0]=32'h280a00c8; //ADDI R10,R0,200
        mips.MEM[1]=32'h28020001; //R2,R0,1
        mips.MEM[2]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
        mips.MEM[3]=32'h21430000; //LW R3, 0(R10)
        mips.MEM[4]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
        mips.MEM[5]=32'h14431000; //LOOP MUL R3,R3,1
        mips.MEM[6]=32'h2c630001; //SUBI R3,R3,1
        mips.MEM[7]=32'h0ce77800; //OR R7,R7,R7 -- dummy instruction
        mips.MEM[8]=32'h3460fffc; //BNEQZ R3,LOOP (-4 OFFSET)
        mips.MEM[9]=32'h2542fffe; //SW R2,-2(R10) 
        mips.MEM[10]=32'hfc000000; //HALT
        mips.MEM[200]= 7; // FInd factorial of 7
        #2000;
        $display("MEM[200] = %2d, Mem[198] = %6d", mips.MEM[200], mips.MEM[198]);        
        $finish;
        
    end
    
endmodule
