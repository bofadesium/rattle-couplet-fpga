module REGISTERS
(
	input logic clock, register_write, reset,
	input logic [3:0] read_register_one, read_register_two, write_register,
	input logic [14:0] write_data,

	output logic [14:0] read_data_one, read_data_two
);

	logic [14:0] register [15:0]; // 15 bits of information in 16 entries

	always_ff @(posedge clock)
	begin
		if(reset)
			register[write_register] <= 15'd0;
		else if(register_write)
			register[write_register] <= write_data;
	end
	
	assign read_data_one = register[read_register_one];
	assign read_data_two = register[read_register_two];

endmodule