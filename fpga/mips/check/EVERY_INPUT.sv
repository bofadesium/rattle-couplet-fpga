// Runs ALU.sv and the proven circuit on every A and B for one alu_op, and counts the wrong answers.
// The right answers are worked out here a second way, in plain integers, so a mistake in AnTT, in
// print.py or in Yosys would show up as a disagreement. compare.sh --simulate runs it.
module ONE_INPUT
(
	input logic [14:0] a, b,
	input logic [2:0] op,
	output logic [4:0] alu_wrong, circuit_wrong // result, sign, magnitude, overflow, zero
);
	logic [14:0] result_1, result_2, magnitude_1, magnitude_2;
	logic sign_1, sign_2, overflow_1, overflow_2, zero_1, zero_2;
	int x, y, exact, shown;

	ALU THEIRS(.read_data_one(a), .read_data_two(b), .alu_op(op), .alu_result(result_1),
		.magnitude(magnitude_1), .zero(zero_1), .overflow(overflow_1), .sign(sign_1));
	REFERENCE PROVEN(.read_data_one(a), .read_data_two(b), .alu_op(op), .alu_result(result_2),
		.magnitude(magnitude_2), .zero(zero_2), .overflow(overflow_2), .sign(sign_2));

	function automatic int signed_value(input logic [14:0] v);
		signed_value = v[14] ? int'(v) - 32768 : int'(v);
	endfunction

	function automatic logic [4:0] wrong(input logic [14:0] result, magnitude, input logic sign, overflow, zero);
		wrong[4] = signed_value(result) != shown;
		wrong[3] = sign != (shown < 0);
		wrong[2] = int'(magnitude) != (shown < 0 ? -shown : shown);
		wrong[1] = overflow != (exact < -16384 || exact > 16383);
		wrong[0] = zero != (op == 3'b100 && a == b);
	endfunction

	always_comb
	begin
		x = signed_value(a);
		y = signed_value(b);
		case (op)
			3'b001: exact = x + y;
			3'b010: exact = x - y;
			3'b100: exact = (a == b) ? 1 : 0;
			3'b101: exact = (a > b) ? 1 : 0;
			3'b110: exact = (a < b) ? 1 : 0;
			default: exact = 0;
		endcase
		// what fifteen bits can show: 32768 too many or too few wraps around
		shown = (exact > 16383) ? exact - 32768 : (exact < -16384) ? exact + 32768 : exact;
		alu_wrong = wrong(result_1, magnitude_1, sign_1, overflow_1, zero_1);
		circuit_wrong = wrong(result_2, magnitude_2, sign_2, overflow_2, zero_2);
	end
endmodule

module EVERY_INPUT();
	logic [14:0] a;
	logic [7:0] b_high;
	logic [2:0] op;
	logic [127:0] result, sign, magnitude, overflow, zero;
	logic [127:0][4:0] circuit;
	longint n_result, n_sign, n_magnitude, n_overflow, n_zero, n_circuit;

	// 128 values of B at a time
	generate
		for (genvar g = 0; g < 128; g++) begin : low
			ONE_INPUT one(.a(a), .b({b_high, 7'(g)}), .op(op), .circuit_wrong(circuit[g]),
				.alu_wrong({result[g], sign[g], magnitude[g], overflow[g], zero[g]}));
		end
	endgenerate

	initial begin
		if (!$value$plusargs("op=%d", op)) $fatal(1, "say which operation, +op=0 to +op=7");
		for (int i = 0; i < 32768; i++)
			for (int j = 0; j < 256; j++) begin
				a = 15'(i);
				b_high = 8'(j);
				#1;
				n_result += $countones(result);
				n_sign += $countones(sign);
				n_magnitude += $countones(magnitude);
				n_overflow += $countones(overflow);
				n_zero += $countones(zero);
				n_circuit += $countones(circuit);
			end
		$display("COUNT %0d result=%0d sign=%0d magnitude=%0d overflow=%0d zero=%0d circuit=%0d",
			op, n_result, n_sign, n_magnitude, n_overflow, n_zero, n_circuit);
		$finish;
	end
endmodule
