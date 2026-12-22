// The proven circuit from src/Lib.antt. print.py writes this file, so change the circuit instead.
module REFERENCE
(
	input wire [14:0] read_data_one, read_data_two,
	input wire [2:0] alu_op,
	output wire [14:0] alu_result, magnitude,
	output wire zero, overflow, sign
);
	wire b1 = alu_op == 3'd1;
	wire [14:0] w2 = read_data_one + read_data_two;
	wire b3 = alu_op == 3'd2;
	wire [14:0] w4 = read_data_one - read_data_two;
	wire b5 = alu_op == 3'd4;
	wire b6 = read_data_one == read_data_two;
	wire [14:0] w7 = 15'd1;
	wire [14:0] w8 = 15'd0;
	wire [14:0] w9 = b6 ? w7 : w8;
	wire b10 = alu_op == 3'd5;
	wire b11 = read_data_one > read_data_two;
	wire [14:0] w12 = b11 ? w7 : w8;
	wire b13 = alu_op == 3'd6;
	wire b14 = read_data_two > read_data_one;
	wire [14:0] w15 = b14 ? w7 : w8;
	wire [14:0] w16 = b13 ? w15 : w8;
	wire [14:0] w17 = b10 ? w12 : w16;
	wire [14:0] w18 = b5 ? w9 : w17;
	wire [14:0] w19 = b3 ? w4 : w18;
	wire [14:0] w20 = b1 ? w2 : w19;
	wire b21 = read_data_one[14];
	wire b22 = read_data_two[14];
	wire b23 = b21 ^ b22;
	wire b24 = ~b23;
	wire b25 = w2[14];
	wire b26 = b25 ^ b21;
	wire b27 = b24 & b26;
	wire b28 = b1 & b27;
	wire b29 = w4[14];
	wire b30 = b29 ^ b21;
	wire b31 = b23 & b30;
	wire b32 = b3 & b31;
	wire b33 = b28 | b32;
	wire b34 = w20[14];
	wire [14:0] w35 = w8 - w20;
	wire [14:0] w36 = b34 ? w35 : w20;
	wire b37 = b5 & b6;
	assign alu_result = w20;
	assign magnitude = w36;
	assign zero = b37;
	assign overflow = b33;
	assign sign = b34;
endmodule
