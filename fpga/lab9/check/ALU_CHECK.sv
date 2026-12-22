// Tries every input the ALU has: 64 values of A, 64 of B, 8 operations.
// The reference is ordinary SystemVerilog. It is NOT the proven Rattle reference, which comes later.
// Values are 6-bit two's complement, the way the display and the overflow light treat them.
module ALU_CHECK();
	logic [5:0] A, B, result;
	logic [2:0] operation;
	logic overflow;
	lab9ALU dut(.A(A), .B(B), .operation(operation), .overflow(overflow), .result(result));

	integer i, sa, sb, exact, cases, bad_result, bad_add, bad_sub, bad_cmp, bad_unused, sign_order;
	reg [5:0] want;
	reg ovf;

	function integer s6(input [5:0] v);
		s6 = v[5] ? v - 64 : v;
	endfunction

	initial begin
		cases = 0; bad_result = 0; bad_add = 0; bad_sub = 0; bad_cmp = 0; bad_unused = 0; sign_order = 0;
		for (i = 0; i < 32768; i = i + 1) begin
			{operation, A, B} = i[14:0];
			#1;
			sa = s6(A); sb = s6(B); exact = 0; ovf = 1'b0;
			case (operation)
				3'b000: begin exact = sa + sb; ovf = exact > 31 || exact < -32; end
				3'b001: begin exact = sa - sb; ovf = exact > 31 || exact < -32; end
				3'b100: exact = A == B;
				3'b101: exact = A > B;   // unsigned, as the design does
				3'b110: exact = A < B;   // unsigned, as the design does
				3'b111: exact = A == 0;
				default: exact = 0;      // 010 and 011 are unused
			endcase
			want = exact[5:0];
			cases = cases + 1;
			if (result !== want) bad_result = bad_result + 1;
			if (operation == 3'b101 && (A > B) != (sa > sb)) sign_order = sign_order + 1;
			if (overflow !== ovf) case (operation)
				3'b000: bad_add = bad_add + 1;
				3'b001: begin
					if (bad_sub == 0) $display("first subtract overflow mismatch: %0d - %0d, expected %b, got %b", sa, sb, ovf, overflow);
					bad_sub = bad_sub + 1;
				end
				3'b010, 3'b011: bad_unused = bad_unused + 1;
				default: begin
					if (bad_cmp == 0) $display("first compare overflow mismatch: op %b on %0d and %0d, expected %b, got %b", operation, sa, sb, ovf, overflow);
					bad_cmp = bad_cmp + 1;
				end
			endcase
		end
		$display("SUMMARY cases=%0d result=%0d overflow_add=%0d overflow_sub=%0d overflow_compare=%0d overflow_unused_ops=%0d",
			cases, bad_result, bad_add, bad_sub, bad_cmp, bad_unused);
		$display("SUMMARY greater_than_differs_if_signed=%0d", sign_order);
		$finish;
	end
endmodule
