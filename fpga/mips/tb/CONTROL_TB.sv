module CONTROL_TB();

	logic [2:0] opcode;
	logic RegDst, Branch, MemRead, MemtoReg, mem_write, ALUSrc, RegWrite;

	CONTROL DUT
	(
	.opcode(opcode),
	.RegDst(RegDst),
	.Branch(Branch),
	.MemRead(MemRead),
	.MemtoReg(MemtoReg),
	.mem_write(mem_write),
	.ALUSrc(ALUSrc),
	.RegWrite(RegWrite)
	);
	
	task testCRTL
	(
		input logic [2:0] ctrl_op
	);
		opcode <= ctrl_op;
	begin
		#1 check:
				assert(opcode == ctrl_op)
					$display("CORRECT | opcode inputed: %b, TRUE opcode: %b, RegDst: %b, Branch: %b, MemRead: %b, MemtoReg: %b, mem_write: %b, ALUSrc: %b, RegWrite: %b",
						ctrl_op, opcode, RegDst, Branch, MemRead, MemtoReg, mem_write, ALUSrc, RegWrite);
				else
					$display("CORRECT | opcode inputed: %b, TRUE opcode: %b, RegDst: %b, Branch: %b, MemRead: %b, MemtoReg: %b, mem_write: %b, ALUSrc: %b, RegWrite: %b",
						ctrl_op, opcode, RegDst, Branch, MemRead, MemtoReg, mem_write, ALUSrc, RegWrite);
	end
	endtask
	
	initial begin
		testCRTL(3'b000);
		testCRTL(3'b001);
		testCRTL(3'b010);
		testCRTL(3'b011);
		testCRTL(3'b100);
		testCRTL(3'b101);
		testCRTL(3'b110);
		testCRTL(3'b111);
	end
endmodule