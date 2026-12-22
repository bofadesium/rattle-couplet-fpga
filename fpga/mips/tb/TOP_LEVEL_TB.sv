module TOP_LEVEL_TB();

	logic clock = 1'b0;
	logic reset = 1'b1;
	logic switch = 1'b1;
	logic [14:0] input_data;

	logic overflow, sign;
	logic [14:0] write_data_output;
	
	TOP_LEVEL DUT
	(
	.clock(clock),
	.switch(switch),
	.input_data(input_data),
	.overflow(overflow),
	.sign(sign),
	.write_data_output(write_data_output),
	.reset(reset)
	);
	
	always #50 clock <= ~clock;
	
	task TPLVL
	(
		input logic pushBtn,
		input logic [14:0] dataIn,
		input logic [14:0] output_write
	);
	@(posedge clock);
	switch <= pushBtn;
	input_data <= dataIn;
	repeat(10) @(posedge clock);
	
	@(negedge clock);
	#1 check: assert(write_data_output == output_write)
		$display("CORRECT | at %t, pushin: %b, datain: %b | expected out: %b, actual out: %b | overflow: %b, sign: %b",
			$time, pushBtn, dataIn, output_write, write_data_output, overflow, sign);
		else
		$display("INCORRECT | at %t, pushin: %b, datain: %b | expected out: %b, actual out: %b | overflow: %b, sign: %b",
			$time, pushBtn, dataIn, output_write, write_data_output, overflow, sign);
	endtask
	
	initial
	begin
	reset = 1'b1;
	repeat(3) @(posedge clock);
	reset = 1'b0;
	@(posedge clock);

		TPLVL(1'b1, 15'b000000000000000, 15'b000000000000000);
		// write 1'b0
		TPLVL(1'b0, 15'b001000101000110, 15'b000000000001011);
		TPLVL(1'b0, 15'b000011000000110, 15'b000000000000000);
		TPLVL(1'b1, 15'b000000110001111, 15'b000000000000000);
		TPLVL(1'b1, 15'b000000000000000, 15'b000000000000000);
		TPLVL(1'b0, 15'b000000110001111, 15'b000000000000000);
		TPLVL(1'b1, 15'b000100000000000, 15'b000000000000000);
		TPLVL(1'b1, 15'b000000110001111, 15'b000000000000000);
		TPLVL(1'b1, 15'b000010000100000, 15'b000000000000000);
		TPLVL(1'b0, 15'b000000110001111, 15'b000000000000000);
		TPLVL(1'b1, 15'b000100000100000, 15'b000000000000000);
	end

endmodule