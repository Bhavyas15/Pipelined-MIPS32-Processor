`timescale 1ns / 1ps

module MIPS32_pipeline(
    input wire clk1,clk2 // 2 phase clock
    );
    reg [31:0] PC, IF_ID_IR, IF_ID_NPC;
    reg [31:0] ID_EX_IR, ID_EX_NPC, ID_EX_A, ID_EX_B, ID_EX_IMM; 
    reg [31:0] EX_MEM_IR, EX_MEM_ALUOUT, EX_MEM_B;
    reg [31:0] MEM_WB_IR, MEM_WB_ALUOUT, MEM_WB_LMD;
    reg [2:0]  ID_EX_TYPE, EX_MEM_TYPE, MEM_WB_TYPE;
    reg EX_MEM_COND;
    
    reg [31:0] REGBANK [0:31]; //Register bank (32X32)
    reg [31:0] MEM [0:1023]; //1024X32 memory
    
//    INSTRUCTION TYPES-
//    R- Opcode(31:26) rs(25:21) rt(20:16) rd(15:11) shamt(10:6) funct(6)        
//    I- Opcode(31:26) rs(25:21) rt(20:16) imm(15:0)
//    J- Opcode(31:26) addr(25:0)    
    
    // Defining opcode values
//    In real architecture, opcode for instructions 
//    of same type- share same opcode
//    while funct bits separaate them
    
    parameter ADD= 6'b000000, 
              SUB= 6'b000001,
              AND= 6'b000010,
              OR= 6'b000011,
              SLT= 6'b000100,
              MUL= 6'b000101,
              HLT= 6'b111111,
              LW= 6'b001000,
              SW= 6'b001001,
              ADDI= 6'b001010,
              SUBI= 6'b001011,
              SLTI= 6'b001100,
              BNEQZ= 6'b001101,
              BEQZ= 6'b001110;
    
//    type of instruction encoded in 3 bits (ID_EX_TYPE, EX_MEM_TYPE, MEM_WB_TYPE)
    parameter RR_ALU= 3'b000,
              RM_ALU= 3'b001,
              LOAD= 3'b010,
              STORE= 3'b011,
              BRANCH= 3'b100,
              HALT= 3'b101;
              
    reg HALTED, TAKEN_BRANCH;
              
//     IF STAGE - fetch the instruction and branch instruction checking
    always @(posedge clk1) begin
        if(HALTED ==0) begin
            if((EX_MEM_IR[31:26]== BEQZ) && (EX_MEM_COND==1) || // COND= (A==0)
               (EX_MEM_IR[31:26]== BNEQZ) && (EX_MEM_COND==0)) // check if opcode is of branch type
                begin
                    IF_ID_IR<= #2 MEM[EX_MEM_ALUOUT]; // decode instruction of the label next
                    TAKEN_BRANCH<= #2 1; //set here - will not allow instruction to write in the wb stage
                    IF_ID_NPC<= #2 EX_MEM_ALUOUT+1; // set to instruction next to the label
                    PC<= #2 EX_MEM_ALUOUT+1;    
                end
            else begin
                IF_ID_IR<= #2 MEM[PC];
                IF_ID_NPC<= #2 PC+1;
                PC<= #2 PC+1;
            end     
        end
    end    
    
//    ID Stage - Decode the type of instruction using opcode
    always @(posedge clk2) begin  
        if(HALTED ==0) begin
            if(IF_ID_IR[25:21]==5'b00000) ID_EX_A<=0; // not put in R0 as it is always =0 // R1
            else ID_EX_A<= #2 REGBANK[IF_ID_IR[25:21]];
            
            if(IF_ID_IR[20:16]==5'b00000) ID_EX_B<=0; //R2
            else ID_EX_B<= #2 REGBANK[IF_ID_IR[20:16]];
                        
            ID_EX_NPC<= #2 IF_ID_NPC;
            ID_EX_IR<= #2 IF_ID_IR;
            ID_EX_IMM<= #2 {{16{IF_ID_IR[15]}},{IF_ID_IR[15:0]}}; //Sign extended immediate 
            
            case (IF_ID_IR[31:26])
                ADD,SUB,AND,OR,SLT,MUL: ID_EX_TYPE <= #2 RR_ALU; // RegtoReg
                ADDI,SUBI,SLTI: ID_EX_TYPE <= #2 RM_ALU;
                LW: ID_EX_TYPE <= #2 LOAD;
                SW: ID_EX_TYPE <= #2 STORE;
                BNEQZ,BEQZ: ID_EX_TYPE <= #2 BRANCH;
                HLT: ID_EX_TYPE <= #2 HALT;
                default: ID_EX_TYPE <= #2 HALT; //invalid output
            endcase   
        end
    end
    
//    EX STAGE - dependoing on the type of instruction, calculate ALU result
    always @(posedge clk1) begin
        if(HALTED==0)begin
            EX_MEM_TYPE<= #2 ID_EX_TYPE;
            EX_MEM_IR<= #2 ID_EX_IR;
            TAKEN_BRANCH<= #2 0; //Reset, as instructions after this should again be able to write in the WB stage, as PC updated
            
            case(ID_EX_TYPE)
                RR_ALU: begin
                    case(ID_EX_IR[31:26]) // chee=ck opcode
                        ADD: EX_MEM_ALUOUT <= #2 ID_EX_A + ID_EX_B;
                        SUB: EX_MEM_ALUOUT <= #2 ID_EX_A - ID_EX_B;
                        AND: EX_MEM_ALUOUT <= #2 ID_EX_A & ID_EX_B;
                        OR: EX_MEM_ALUOUT <= #2 ID_EX_A | ID_EX_B;
                        SLT: EX_MEM_ALUOUT <= #2 ID_EX_A < ID_EX_B;
                        MUL: EX_MEM_ALUOUT <= #2 ID_EX_A * ID_EX_B;
                        default: EX_MEM_ALUOUT <= #2 32'Hxxxxxxxx;
                    endcase
                end
                RM_ALU: begin
                    case(ID_EX_IR[31:26])
                        ADDI: EX_MEM_ALUOUT <= #2 ID_EX_A + ID_EX_IMM;
                        SUBI: EX_MEM_ALUOUT <= #2 ID_EX_A - ID_EX_IMM;
                        SLTI: EX_MEM_ALUOUT <= #2 ID_EX_A < ID_EX_IMM;
                        default: EX_MEM_ALUOUT <= #2 32'hxxxxxxxx;
                    endcase
                end
                LOAD, STORE: begin
                    EX_MEM_ALUOUT <= #2 ID_EX_A + ID_EX_IMM;
                    EX_MEM_B <= #2 ID_EX_B; 
                end
                BRANCH: begin // Results got here used in IF stage as well
                    EX_MEM_ALUOUT<= #2 ID_EX_NPC + ID_EX_IMM;
                    EX_MEM_COND<= #2 (ID_EX_A==0); // signals the IF stage one cycle later whether the branch condition is true or not 
                end
            endcase            
        end 
    end      
    
//    MEM Stage - used for instructions which r4equire memory acces (load, store)
    always @(posedge clk2) begin
        if(HALTED==0) begin
            MEM_WB_TYPE<= #2 EX_MEM_TYPE;
            MEM_WB_IR<= #2 EX_MEM_IR;
            
            case (EX_MEM_TYPE)
                RR_ALU,RM_ALU: MEM_WB_ALUOUT<= #2 EX_MEM_ALUOUT;
                LOAD: MEM_WB_LMD <= #2 MEM[EX_MEM_ALUOUT];
                STORE: if(TAKEN_BRANCH==0) // Disable write
                            MEM[EX_MEM_ALUOUT] <= #2 EX_MEM_B; // value already computed in EX Stage as A+IMM
            endcase            
        end 
    end        
      
//    WB
    always @(posedge clk1) begin
        begin
            if(TAKEN_BRANCH==0) begin
                case(MEM_WB_TYPE)
                    RR_ALU: REGBANK[MEM_WB_IR[15:11]] <= #2 MEM_WB_ALUOUT; //rd
                    RM_ALU: REGBANK[MEM_WB_IR[20:16]] <= #2 MEM_WB_ALUOUT; //rt
                    LOAD: REGBANK[MEM_WB_IR[20:16]] <= #2 MEM_WB_LMD; //rt
                    HALT: HALTED <= #2 1; //all further instructions stop
                endcase
            end     
        end  
    end
endmodule
