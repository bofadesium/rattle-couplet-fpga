// ALU.sv next to the proven circuit, on the same inputs. Each output is 1 where the two agree.
module COMPARE
(
	input logic [14:0] a, b,
	input logic [2:0] op,
	output logic result, sign, magnitude, overflow, zero
);
	logic [14:0] result_1, result_2, magnitude_1, magnitude_2;
	logic sign_1, sign_2, overflow_1, overflow_2, zero_1, zero_2;

	ALU THEIRS(.read_data_one(a), .read_data_two(b), .alu_op(op), .alu_result(result_1),
		.magnitude(magnitude_1), .zero(zero_1), .overflow(overflow_1), .sign(sign_1));
	REFERENCE PROVEN(.read_data_one(a), .read_data_two(b), .alu_op(op), .alu_result(result_2),
		.magnitude(magnitude_2), .zero(zero_2), .overflow(overflow_2), .sign(sign_2));

	assign result = result_1 == result_2;
	assign sign = sign_1 == sign_2;
	assign magnitude = magnitude_1 == magnitude_2;
	assign overflow = overflow_1 == overflow_2;
	assign zero = zero_1 == zero_2;
endmodule
