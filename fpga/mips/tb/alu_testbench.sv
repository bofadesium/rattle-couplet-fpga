module alu_testbench();

	logic [14:0] read_data_one, read_data_two;
	logic [2:0] alu_op;
	logic [14:0] alu_result, magnitude;
	logic overflow, zero, sign;
	
	ALU ALUDUT
	(
		.read_data_one(read_data_one),
		.read_data_two(read_data_two),
		.zero(zero),
		.alu_op(alu_op),
		.alu_result(alu_result),
		.overflow(overflow),
		.magnitude(magnitude),
		.sign(sign)
	);
	
	task TestALU(input logic [14:0] read_one, [14:0] read_two, [2:0] opcode, [14:0] result);
		begin
			read_data_one <= read_one;
			read_data_two <= read_two;
			alu_op <= opcode;
			
			#1 check:
				assert(magnitude == result)
					$display("CORRECT | one: %d, two: %d, opcode: %b | Expected result: %d, alu_result: %d, Overflow: %b, sign: %b, mag: %d",
						read_one, read_two, opcode, result, alu_result, overflow, sign, magnitude);
				else
					$display("INCORRECT | one: %d, two: %d, opcode: %b | Expected result: %d, alu_result: %d, Overflow: %b, sign: %b, mag: %d",
						read_one, read_two, opcode, result, alu_result, overflow, sign, magnitude);
		end
	endtask
	
	initial
	begin
		TestALU(15'd15, 15'd30, 3'b001, 15'd45); // add 45 = 15 + 30 | Cout = A + B   | 001
		TestALU(15'd33, 15'd33, 3'b001, 15'd66); // add 66 = 33 + 33 | Cout = B + A   | 001
		TestALU(15'd15, 15'd30, 3'b010, 15'd15); // sub 15 = 15 - 30 | Cout = A - B   | 010
		TestALU(15'd30, 15'd15, 3'b010, 15'd15); // sub 15 = 30 - 15 | Cout = A - B   | 010
		TestALU(15'd15, 15'd30, 3'b100, 15'd0);  // beq 00 = 15 = 30 | Cout = A == B  | 100
		TestALU(15'd30, 15'd30, 3'b100, 15'd1);  // bgt 01 = 30 = 30 | Cout = A == B  | 100
		TestALU(15'd15, 15'd30, 3'b101, 15'd0);  // bgt 00 = 15 > 30 | Cout = A > B   | 101
		TestALU(15'd30, 15'd15, 3'b101, 15'd1);  // bgt 01 = 30 > 15 | Cout = A > B   | 101
		TestALU(15'd15, 15'd30, 3'b110, 15'd1);  // blt 01 = 15 < 30 | Cout = A < B   | 110
		TestALU(15'd30, 15'd15, 3'b110, 15'd0);  // blt 00 = 30 < 15 | Cout = A < B   | 110
		
	end

endmodule