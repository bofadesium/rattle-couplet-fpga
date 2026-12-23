// The proven circuit from contract.antt. check.py --proofs prints this file, so change the circuit instead.
module REFERENCE(
	input wire [5:0] a, b,
	input wire [2:0] op,
	output wire [5:0] result,
	output wire overflow
);
	wire b1 = op == 3'd0;
	wire [5:0] w2 = a + b;
	wire b3 = op == 3'd1;
	wire [5:0] w4 = a - b;
	wire b5 = op == 3'd4;
	wire b6 = a == b;
	wire [5:0] w7 = 6'd1;
	wire [5:0] w8 = 6'd0;
	wire [5:0] w9 = b6 ? w7 : w8;
	wire b10 = op == 3'd5;
	wire b11 = a > b;
	wire [5:0] w12 = b11 ? w7 : w8;
	wire b13 = op == 3'd6;
	wire b14 = b > a;
	wire [5:0] w15 = b14 ? w7 : w8;
	wire b16 = op == 3'd7;
	wire b17 = a == w8;
	wire b18 = b16 & b17;
	wire [5:0] w19 = b18 ? w7 : w8;
	wire [5:0] w20 = b13 ? w15 : w19;
	wire [5:0] w21 = b10 ? w12 : w20;
	wire [5:0] w22 = b5 ? w9 : w21;
	wire [5:0] w23 = b3 ? w4 : w22;
	wire [5:0] w24 = b1 ? w2 : w23;
	wire b25 = a[5];
	wire b26 = b[5];
	wire b27 = b25 ^ b26;
	wire b28 = ~b27;
	wire b29 = w2[5];
	wire b30 = b29 ^ b25;
	wire b31 = b28 & b30;
	wire b32 = b1 & b31;
	wire b33 = w4[5];
	wire b34 = b33 ^ b25;
	wire b35 = b27 & b34;
	wire b36 = b3 & b35;
	wire b37 = b32 | b36;
	assign result = w24;
	assign overflow = b37;
endmodule
