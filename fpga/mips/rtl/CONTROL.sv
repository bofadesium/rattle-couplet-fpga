/*
module CONTROL
(
	input logic [2:0] opcode,

	output logic RegDst, Branch, MemRead, MemtoReg, mem_write, ALUSrc, RegWrite
);

	// 3'b001 add
	// 3'b010 subtract
	// 3'b100 equal check
	// 3'b101 greater than check
	// 3'b110 less than check
	// 3'b111 addi check
	// 3'b011 load word
	// 3'b000 store word

	always_comb
	begin
		RegDst <= 1'b0;
		ALUSrc <= 1'b0;
		MemtoReg <= 1'b0;
		RegWrite <= 1'b0;
		MemRead <= 1'b0;
		mem_write <= 1'b0;
		Branch <= 1'b0;

		case(opcode)
			3'b000: // store word
			begin
				Branch <= 1'b0;
				RegWrite <= 1'b0;
				MemRead <= 1'b1;
				mem_write <= 1'b1;
				ALUSrc <= 1'b1;
			end

			3'b001: // add
			begin
				RegDst <= 1'b1;
				MemtoReg <= 1'b0;
				RegWrite <= 1'b1;
				MemRead <= 1'b0;
				mem_write <= 1'b0;
				ALUSrc <= 1'b0;
			end

			3'b010: // subtract
			begin
				RegDst <= 1'b1;
				MemtoReg <= 1'b0;
				RegWrite <= 1'b1;
				MemRead <= 1'b0;
				mem_write <= 1'b0;
				ALUSrc <= 1'b0;
			end

			3'b011: // load word
			begin
				RegDst <= 1'b0;
				MemtoReg <= 1'b1;
				RegWrite <= 1'b1;
				MemRead <= 1'b1;
				mem_write <= 1'b0;
				ALUSrc <= 1'b1;
			end

			3'b100: // branch equal check
			begin
				RegWrite <= 1'b0;
				MemRead <= 1'b0;
				mem_write <= 1'b0;
				ALUSrc <= 1'b0;
				//Branch <= 1'b1;
			end

			3'b101: // greater than check
			begin
				RegDst <= 1'b1;
				MemtoReg <= 1'b0;
				RegWrite <= 1'b0;
				MemRead <= 1'b0;
				mem_write <= 1'b0;
				ALUSrc <= 1'b0;
			end

			3'b110: // less than check
			begin
				RegDst <= 1'b1;
				MemtoReg <= 1'b0;
				RegWrite <= 1'b0;
				MemRead <= 1'b0;
				mem_write <= 1'b0;
				ALUSrc <= 1'b0;
			end
/*
			3'b111: // addi check
			begin
				RegDst <= 1'b0;
				ALUSrc <= 1'b0;
				MemtoReg <= 1'b0;
				RegWrite <= 1'b0;
				MemRead <= 1'b0;
				MemWrite <= 1'b0;
				Branch <= 1'b0;
				ALUOp <= 2'b00;
			end
*/
/*
			default:
			begin
				RegDst <= 1'b0;
				MemtoReg <= 1'b0;
				RegWrite <= 1'b0;
				MemRead <= 1'b0;
				mem_write <= 1'b0;
				ALUSrc <= 1'b0;
				//Branch <= 1'b0;
			end
		endcase
	end

endmodule
*/

module CONTROL
(
    input  logic [2:0] opcode,

    output logic RegDst, Branch, MemRead, MemtoReg, mem_write, ALUSrc, RegWrite
);

    // opcode mapping:
    // 3'b001 add
    // 3'b010 subtract
    // 3'b100 branch equal check
    // 3'b101 greater than check
    // 3'b110 less than check
    // 3'b111 addi (unused)
    // 3'b011 load word
    // 3'b000 store word

    always_comb begin
        // defaults (drive everything)
        RegDst    = 1'b0;
        ALUSrc    = 1'b0;
        MemtoReg  = 1'b0;
        RegWrite  = 1'b0;
        MemRead   = 1'b0;
        mem_write = 1'b0;
        Branch    = 1'b0;

        case (opcode)
            3'b000: begin // store word (SW)
                // SW: use ALU to compute address, write data to memory
                RegWrite  = 1'b0;
                MemRead   = 1'b0;   // do NOT read
                mem_write = 1'b1;   // write enabled
                ALUSrc    = 1'b1;   // immediate/address offset used
                MemtoReg  = 1'b0;
            end

            3'b001: begin // add (R-type)
                RegDst    = 1'b1;   // write to rd
                MemtoReg  = 1'b0;   // write ALU result, not memory
                RegWrite  = 1'b1;
                MemRead   = 1'b0;
                mem_write = 1'b0;
                ALUSrc    = 1'b0;
            end

            3'b010: begin // subtract (R-type)
                RegDst    = 1'b1;
                MemtoReg  = 1'b0;
                RegWrite  = 1'b1;
                MemRead   = 1'b0;
                mem_write = 1'b0;
                ALUSrc    = 1'b0;
            end

            3'b011: begin // load word (LW)
                RegDst    = 1'b0;   // write to rt
                MemtoReg  = 1'b1;   // write memory data back
                RegWrite  = 1'b1;
                MemRead   = 1'b1;
                mem_write = 1'b0;
                ALUSrc    = 1'b1;   // immediate/address offset used
            end

            3'b100: begin // branch equal (BEQ)
                // BEQ: set Branch = 1 and ALUSrc = 0 (compare regs)
                RegWrite  = 1'b0;
                MemRead   = 1'b0;
                mem_write = 1'b0;
                ALUSrc    = 1'b0;
                Branch    = 1'b1;
            end

            3'b101: begin // greater than (R-type / compare)
                RegDst    = 1'b1;
                MemtoReg  = 1'b0;
                RegWrite  = 1'b0; // you had RegWrite=0 for compare ops
                MemRead   = 1'b0;
                mem_write = 1'b0;
                ALUSrc    = 1'b0;
            end

            3'b110: begin // less than (R-type / compare)
                RegDst    = 1'b1;
                MemtoReg  = 1'b0;
                RegWrite  = 1'b0;
                MemRead   = 1'b0;
                mem_write = 1'b0;
                ALUSrc    = 1'b0;
            end

            default: begin
                // keep defaults (everything already zero)
					 RegDst <= 1'b0;
					 MemtoReg <= 1'b0;
					 RegWrite <= 1'b0;
					 MemRead <= 1'b0;
					 mem_write <= 1'b0;
					 ALUSrc <= 1'b0;
					 //Branch <= 1'b0;
            end
        endcase
    end

endmodule