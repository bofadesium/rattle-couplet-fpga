module INSTRUCTION_MEMORY
(
	input logic clock, read_address,
	input logic [14:0] instruction_input, // m-bits of data input
	input logic [5:0] write_adder, read_adder, // n-bits write & read pointer (2^n); based on memory entries

	output logic [14:0] instruction_output
);

	logic [14:0] memory [63:0]; // logic memory output with 64 entries

	always_ff @(posedge clock)
	begin
		if(read_address)
		begin
			memory[write_adder] <= instruction_input;
		end

	instruction_output <= memory[read_adder]; // always read mode

	end

endmodule