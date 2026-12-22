// Compares ALU.sv with a plain reference on every pair of corner values plus random pairs.
// The reference is ordinary SystemVerilog, on sampled inputs. compare.sh has the proven one, on every input.
// Values are 15-bit two's complement. Each output is counted separately so one bug can't hide another.
module ALU_CHECK();
	logic [14:0] a, b, alu_result, magnitude;
	logic [2:0] op;
	logic zero, overflow, sign;
	ALU DUT(.read_data_one(a), .read_data_two(b), .alu_op(op), .alu_result(alu_result),
		.magnitude(magnitude), .zero(zero), .overflow(overflow), .sign(sign));

	int cases, bad_result, bad_sign, bad_mag, bad_ovf_add, bad_ovf_sub, bad_ovf_cmp;
	int equal_pairs, zero_high, cmp_signed_diff;
	logic [14:0] corner [0:9];
	logic [2:0] ops [0:4];

	function automatic int s15(input logic [14:0] v);
		s15 = v[14] ? int'(v) - 32768 : int'(v);
	endfunction

	task automatic one(input logic [14:0] x, input logic [14:0] y, input logic [2:0] o);
		int exact; logic [14:0] want; logic ovf;
		a = x; b = y; op = o;
		#1;
		exact = 0; ovf = 0;
		case (o)
			3'b001: exact = s15(x) + s15(y);
			3'b010: exact = s15(x) - s15(y);
			3'b100: exact = (x == y) ? 1 : 0;
			3'b101: exact = (x > y) ? 1 : 0;   // unsigned, as the design does
			3'b110: exact = (x < y) ? 1 : 0;   // unsigned, as the design does
		endcase
		want = exact[14:0];
		ovf = (exact > 16383) || (exact < -16384);
		cases++;
		if (alu_result !== want) bad_result++;
		if (sign !== want[14]) bad_sign++;
		if (magnitude !== (want[14] ? (~want + 15'd1) : want)) bad_mag++;
		if (overflow !== ovf) begin
			if (o == 3'b001) bad_ovf_add++;
			else if (o == 3'b010) begin
				if (bad_ovf_sub == 0)
					$display("first subtract overflow mismatch: %0d - %0d, expected %b, got %b", s15(x), s15(y), ovf, overflow);
				bad_ovf_sub++;
			end
			else begin
				if (bad_ovf_cmp == 0)
					$display("first compare overflow mismatch: op %b on %0d and %0d, expected %b, got %b", o, s15(x), s15(y), ovf, overflow);
				bad_ovf_cmp++;
			end
		end
		if (o == 3'b100 && x == y) equal_pairs++;
		if (zero !== 1'b0) zero_high++;
		if (o == 3'b101 && ((x > y) != (s15(x) > s15(y)))) cmp_signed_diff++;
	endtask

	initial begin
		corner[0]=0; corner[1]=1; corner[2]=2; corner[3]=15; corner[4]=30;
		corner[5]=15'h3fff; corner[6]=15'h4000; corner[7]=15'h4001; corner[8]=15'h7ffe; corner[9]=15'h7fff;
		ops[0]=3'b001; ops[1]=3'b010; ops[2]=3'b100; ops[3]=3'b101; ops[4]=3'b110;
		for (int k = 0; k < 5; k++) begin
			for (int i = 0; i < 10; i++) for (int j = 0; j < 10; j++) one(corner[i], corner[j], ops[k]);
			for (int n = 0; n < 20000; n++) one($urandom, $urandom, ops[k]);
		end
		// The named case from the existing testbench.
		one(15'd15, 15'd30, 3'b010);
		$display("15 - 30: sign=%b magnitude=%0d overflow=%b", sign, magnitude, overflow);
		$display("SUMMARY cases=%0d result=%0d sign=%0d magnitude=%0d overflow_add=%0d overflow_sub=%0d overflow_compare=%0d",
			cases, bad_result, bad_sign, bad_mag, bad_ovf_add, bad_ovf_sub, bad_ovf_cmp);
		$display("SUMMARY equal_pairs=%0d zero_seen_high=%0d greater_than_differs_if_signed=%0d", equal_pairs, zero_high, cmp_signed_diff);
		$finish;
	end
endmodule
