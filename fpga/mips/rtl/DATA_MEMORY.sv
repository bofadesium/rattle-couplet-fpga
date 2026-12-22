module DATA_MEMORY
(
	input logic clock, reset,
	input logic mem_write,
	input logic [14:0] address, write_data,
	output logic [14:0] read_data
);

	logic[14:0] mem [63:0];
	
	always_ff @(posedge clock)
	begin
		if(reset)
			mem[address] <= 15'd0;
		else if(mem_write)
		begin
			mem[address] <= write_data;
		end
		read_data <= mem[address];
	end
			
endmodule