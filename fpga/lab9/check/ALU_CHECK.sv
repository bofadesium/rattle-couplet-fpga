// Compares the ALU with the proven reference on every input: 8 operations, 64 values of A, 64 of B.
// spec/alu_table.hex holds the reference's answers, and spec/check.sh checks the proof that they are right.
// The address is the switch setting, {operation, A, B}. Each word is {overflow, result}.
module ALU_CHECK();
	logic [5:0] A, B, result;
	logic [2:0] operation;
	logic overflow;
	lab9ALU dut(.A(A), .B(B), .operation(operation), .overflow(overflow), .result(result));

	logic [6:0] table_words [0:32767];
	logic [5:0] want;
	logic light;
	integer i, cases, bad_result, bad_add, bad_sub, bad_cmp, bad_unused, missed, false_alarm, sign_order;

	initial begin
		cases = 0; bad_result = 0; bad_add = 0; bad_sub = 0; bad_cmp = 0; bad_unused = 0;
		missed = 0; false_alarm = 0; sign_order = 0;
		$readmemh("spec/alu_table.hex", table_words);
		for (i = 0; i < 32768; i = i + 1) begin
			{operation, A, B} = i[14:0];
			#1;
			{light, want} = table_words[i];
			cases = cases + 1;
			if (result !== want) bad_result = bad_result + 1;
			if (operation == 3'b101 && (A > B) != ($signed(A) > $signed(B))) sign_order = sign_order + 1;
			if (overflow !== light) case (operation)
				3'b000: bad_add = bad_add + 1;
				3'b001: begin
					bad_sub = bad_sub + 1;
					if (light) missed = missed + 1; else false_alarm = false_alarm + 1;
				end
				3'b010, 3'b011: bad_unused = bad_unused + 1;
				default: bad_cmp = bad_cmp + 1;
			endcase
		end
		$display("SUMMARY cases=%0d result=%0d overflow_add=%0d overflow_sub=%0d overflow_compare=%0d overflow_unused_ops=%0d",
			cases, bad_result, bad_add, bad_sub, bad_cmp, bad_unused);
		$display("SUMMARY subtract_light_off_but_wrong=%0d subtract_light_on_but_right=%0d", missed, false_alarm);
		$display("SUMMARY greater_than_differs_if_signed=%0d", sign_order);
		$finish;
	end
endmodule
