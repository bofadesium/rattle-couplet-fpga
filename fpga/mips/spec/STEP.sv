// The proven circuit from src/Instruction.antt. print.py writes this file, so change the circuit instead.
module STEP
(
	input wire [14:0] a, b, m, t, d, pc,
	input wire [2:0] op,
	output wire [14:0] address, reg_to, reg_value, next,
	output wire reg_write, mem_write, taken
);
	wire [14:0] w1 = 15'd7;
	wire b2 = d > w1;
	wire [14:0] w3 = 15'd16;
	wire [14:0] w4 = d - w3;
	wire [14:0] w5 = b2 ? w4 : d;
	wire [14:0] w6 = a + w5;
	wire [14:0] w7 = w6 & 15'd63;
	wire b8 = op == 3'd1;
	wire b9 = op == 3'd2;
	wire b10 = op == 3'd3;
	wire b11 = b9 | b10;
	wire b12 = b8 | b11;
	wire [14:0] w13 = b10 ? t : d;
	wire [14:0] w14 = a - b;
	wire [14:0] w15 = a + b;
	wire [14:0] w16 = b9 ? w14 : w15;
	wire [14:0] w17 = b10 ? m : w16;
	wire b18 = op == 3'd0;
	wire b19 = op == 3'd4;
	wire b20 = a == b;
	wire b21 = b19 & b20;
	wire [14:0] w22 = 15'd1;
	wire [14:0] w23 = pc + w22;
	wire [14:0] w24 = w23 & 15'd63;
	wire [14:0] w25 = b21 ? d : w24;
	assign address = w7;
	assign reg_to = w13;
	assign reg_value = w17;
	assign next = w25;
	assign reg_write = b12;
	assign mem_write = b18;
	assign taken = b21;
endmodule
