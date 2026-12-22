module lab9FIFO(
input logic clock, write_en, read_en, //reset,
input logic [3:0] w_addr, r_addr,
input logic [14:0] data_IN,
output logic [14:0] data_OUT
);

logic [14:0] mem [7:0];

always_ff @(posedge clock) begin
	if(write_en ) begin //&& !reset
		mem[w_addr[2:0]] <= data_IN;
	end
	data_OUT <= mem[r_addr[2:0]];
	
	

	/*if(read_en && !reset) begin
		data_OUT <= mem[r_addr[2:0]];
	end else data_OUT <= data_OUT;
	
	if (reset) begin
	data_OUT <= 0;
	end*/
	
end
endmodule