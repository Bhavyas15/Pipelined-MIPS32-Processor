`timescale 1ns / 1ps
// ================================================================
//  MIPS32 Pipeline - Forwarding + J-type  (ALL BUGS FIXED)
//
//  Bug fixes applied (marked inline):
//  [B1] JAL return address: add EX_MEM_LINK_REG + MEM_WB_LINK_REG
//       pipeline regs; WB writes MEM_WB_LINK_REG not MEM_WB_ALUOUT
//  [B2] TAKEN_BRANCH race: EX stage no longer writes TAKEN_BRANCH
//  [B3] fw_B EX?EX: now checks RR_ALU || RM_ALU (was RR_ALU only)
//  [B4] fw_B MEM?EX: now checks RM_ALU path (was missing)
//  [B5] LINK_REG propagated: ID_EX?EX_MEM?MEM_WB each clock edge
//  [B6] JUMP added to MEM case for clean passthrough
// ================================================================

module MIPS32_pipelined_forwarding_jump(
    input wire clk1,clk2 // 2 phase clock
    );
    reg [31:0] PC, IF_ID_IR, IF_ID_NPC;
    reg [31:0] ID_EX_IR, ID_EX_NPC, ID_EX_A, ID_EX_B, ID_EX_IMM; 
    reg [31:0] EX_MEM_IR, EX_MEM_ALUOUT, EX_MEM_B;
    reg [31:0] MEM_WB_IR, MEM_WB_ALUOUT, MEM_WB_LMD;
    reg [2:0]  ID_EX_TYPE, EX_MEM_TYPE, MEM_WB_TYPE;
    reg [31:0] ID_EX_LINK_REG, EX_MEM_LINK_REG, MEM_WB_LINK_REG;   // for JAL: holds PC+1 (return address)
    reg EX_MEM_COND;
    
    reg [31:0] REGBANK [0:31]; //Register bank (32X32)
    reg [31:0] MEM [0:1023]; //1024X32 memory
    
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
              BEQZ= 6'b001110,
              J  = 6'b010000, // unconditional jump
              JAL= 6'b010001, // jump and link (save retun address)
              JR = 6'b010010; // jump register (from reg value)
    
    parameter RR_ALU= 3'b000,
              RM_ALU= 3'b001,
              LOAD= 3'b010,
              STORE= 3'b011,
              BRANCH= 3'b100,
              HALT= 3'b101,
              JUMP = 3'b110;
              
    reg HALTED, TAKEN_BRANCH;
              
//     IF STAGE
    always @(posedge clk1) begin
        if(HALTED ==0) begin
            if((EX_MEM_IR[31:26]== BEQZ) && (EX_MEM_COND==1) || // COND= (A==0)
               (EX_MEM_IR[31:26]== BNEQZ) && (EX_MEM_COND==0) || // check if opcode is of branch type
               (EX_MEM_TYPE==JUMP) )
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
                TAKEN_BRANCH <= #2 0;                  // [B2] sole writer, clear
            end     
        end
    end    
    
//    ID Stage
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
                J, JAL: ID_EX_TYPE <= #2 JUMP;
                JR: ID_EX_TYPE <= #2 JUMP;  // uses register value
                default: ID_EX_TYPE <= #2 HALT; //invalid output
            endcase   
            
            if (IF_ID_IR[31:26] == JAL)
                ID_EX_LINK_REG <= #2 IF_ID_NPC;  // return address = PC+1
            else
                ID_EX_LINK_REG <= #2 0;
        end
    end
    
//    EX STAGE
    reg [31:0] fw_A, fw_B;  // forwarded operands, replace ID_EX_A/B in EX
 
    always @(*) begin
        // Forward A (rs = IF_ID_IR[25:21])
        // Priority: EX/MEM forward (most recent) > MEM/WB forward
        if (EX_MEM_TYPE == RR_ALU) begin
            if (EX_MEM_IR[15:11] == ID_EX_IR[25:21] && EX_MEM_IR[15:11] != 0)
                fw_A = EX_MEM_ALUOUT;
            else
                fw_A = ID_EX_A;
        end
        else if (EX_MEM_TYPE == RM_ALU) begin
            if (EX_MEM_IR[20:16] == ID_EX_IR[25:21] && EX_MEM_IR[20:16] != 0)
                fw_A = EX_MEM_ALUOUT;
            else
                fw_A = ID_EX_A;
        end
        else if (MEM_WB_TYPE == RR_ALU) begin
            if (MEM_WB_IR[15:11] == ID_EX_IR[25:21] && MEM_WB_IR[15:11] != 0)
                fw_A = MEM_WB_ALUOUT;
            else
                fw_A = ID_EX_A;
        end
        else if (MEM_WB_TYPE == RM_ALU) begin
            if (MEM_WB_IR[20:16] == ID_EX_IR[25:21] && MEM_WB_IR[20:16] != 0)
                fw_A = MEM_WB_ALUOUT;
            else
                fw_A = ID_EX_A;
        end
        else if (MEM_WB_TYPE == LOAD) begin
            if (MEM_WB_IR[20:16] == ID_EX_IR[25:21] && MEM_WB_IR[20:16] != 0)
                fw_A = MEM_WB_LMD;
            else
                fw_A = ID_EX_A;
        end
        else begin
            fw_A = ID_EX_A;
        end
     
        // Forward B (rt = IF_ID_IR[20:16])
        if (EX_MEM_TYPE == RR_ALU) begin
            // RR_ALU destination is rd = [15:11]
            if (EX_MEM_IR[15:11] == ID_EX_IR[20:16] && EX_MEM_IR[15:11] != 0)
                fw_B = EX_MEM_ALUOUT;
            else
                fw_B = ID_EX_B;
        end
        else if (EX_MEM_TYPE == RM_ALU) begin
            // RM_ALU destination is rt = [20:16]
            if (EX_MEM_IR[20:16] == ID_EX_IR[20:16] && EX_MEM_IR[20:16] != 0)
                fw_B = EX_MEM_ALUOUT;
            else
                fw_B = ID_EX_B;
        end
        else if (MEM_WB_TYPE == RR_ALU) begin
            // RR_ALU destination is rd = [15:11]
            if (MEM_WB_IR[15:11] == ID_EX_IR[20:16] && MEM_WB_IR[15:11] != 0)
                fw_B = MEM_WB_ALUOUT;
            else
                fw_B = ID_EX_B;
        end
        else if (MEM_WB_TYPE == RM_ALU) begin
            // RM_ALU destination is rt = [20:16]
            if (MEM_WB_IR[20:16] == ID_EX_IR[20:16] && MEM_WB_IR[20:16] != 0)
                fw_B = MEM_WB_ALUOUT;
            else
                fw_B = ID_EX_B;
        end
        else if (MEM_WB_TYPE == LOAD) begin
            // LOAD destination is rt = [20:16]
            if (MEM_WB_IR[20:16] == ID_EX_IR[20:16] && MEM_WB_IR[20:16] != 0)
                fw_B = MEM_WB_LMD;
            else
                fw_B = ID_EX_B;
        end
        else begin
            fw_B = ID_EX_B;
        end
    end

//    EXE
    always @(posedge clk1) begin
        if(HALTED==0)begin
            EX_MEM_TYPE<= #2 ID_EX_TYPE;
            EX_MEM_IR<= #2 ID_EX_IR;
            EX_MEM_LINK_REG <= #2 ID_EX_LINK_REG;  
//            TAKEN_BRANCH<= #2 0; //Reset, as instructions after this should again be able to write in the WB stage, as PC updated
            
            case(ID_EX_TYPE)
                RR_ALU: begin
                    case(ID_EX_IR[31:26]) // chee=ck opcode
                        ADD: EX_MEM_ALUOUT <= #2 fw_A + fw_B;
                        SUB: EX_MEM_ALUOUT <= #2 fw_A - fw_B;
                        AND: EX_MEM_ALUOUT <= #2 fw_A & fw_B;
                        OR: EX_MEM_ALUOUT <= #2 fw_A | fw_B;
                        SLT: EX_MEM_ALUOUT <= #2 fw_A < fw_B;
                        MUL: EX_MEM_ALUOUT <= #2 fw_A * fw_B;
                        default: EX_MEM_ALUOUT <= #2 32'Hxxxxxxxx;
                    endcase
                end
                RM_ALU: begin
                    case(ID_EX_IR[31:26])
                        ADDI: EX_MEM_ALUOUT <= #2 fw_A + ID_EX_IMM;
                        SUBI: EX_MEM_ALUOUT <= #2 fw_A - ID_EX_IMM;
                        SLTI: EX_MEM_ALUOUT <= #2 fw_A < ID_EX_IMM;
                        default: EX_MEM_ALUOUT <= #2 32'hxxxxxxxx;
                    endcase
                end
                LOAD, STORE: begin
                    EX_MEM_ALUOUT <= #2 fw_A + ID_EX_IMM;
                    EX_MEM_B <= #2 fw_B; 
                end
                BRANCH: begin // Results got here used in IF stage as well
                    EX_MEM_ALUOUT<= #2 ID_EX_NPC + ID_EX_IMM;
                    EX_MEM_COND<= #2 (fw_A==0); // signals the IF stage one cycle later whether the branch condition is true or not 
                end
                JUMP: begin
                   case(ID_EX_IR[31:26]) //opcode
                       J:   EX_MEM_ALUOUT <= #2 ID_EX_NPC + {{6{ID_EX_IR[25]}}, ID_EX_IR[25:0]};
                            // 26-bit sign-extended offset + NPC
                       JAL: EX_MEM_ALUOUT <= #2 ID_EX_NPC + {{6{ID_EX_IR[25]}}, ID_EX_IR[25:0]};
                            // same target; WB will write link address to R31
                       JR:  EX_MEM_ALUOUT <= #2 fw_A;
                            // jump to address in register rs
                   endcase
                   EX_MEM_COND <= #2 1;   // unconditional - always "taken"
                end
//                HALT: // no code given for this
            endcase            
        end 
    end      
    
//    MEM Stage
    always @(posedge clk2) begin
        if(HALTED==0) begin
            MEM_WB_TYPE<= #2 EX_MEM_TYPE;
            MEM_WB_IR<= #2 EX_MEM_IR;
            MEM_WB_LINK_REG <= #2 EX_MEM_LINK_REG;  // [B5]

            
            case (EX_MEM_TYPE)
                RR_ALU,RM_ALU: MEM_WB_ALUOUT<= #2 EX_MEM_ALUOUT;
                LOAD: MEM_WB_LMD <= #2 MEM[EX_MEM_ALUOUT];
                JUMP:         MEM_WB_ALUOUT <= #2 EX_MEM_ALUOUT; // [B6] passthrough
                STORE: if(TAKEN_BRANCH==0) // Disable write
                            MEM[EX_MEM_ALUOUT] <= #2 EX_MEM_B; // address already computed in EX Stage as A+IMM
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
                    JUMP: begin
                       if (MEM_WB_IR[31:26] == JAL)
//                          REGBANK[31] <= #2 MEM_WB_ALUOUT; // R31 = return address#
                          REGBANK[31] <= #2 MEM_WB_LINK_REG; // R31 = return address
                       // J and JR write nothing to register file
                    end
                    HALT: HALTED <= #2 1; //all further instructions stop
                endcase
            end     
        end  
    end
endmodule