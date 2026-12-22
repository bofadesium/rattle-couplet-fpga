module INST_MEM_TB();

	logic clock = 1'b0;
	logic read_address = 1'b1;
	logic [14:0] instruction_input, instruction_output;
	logic [5:0] write_adder, read_adder;
	
	INSTRUCTION_MEMORY DUT
	(
	.clock(clock),
	.read_address(read_address),
	.instruction_input(instruction_input),
	.instruction_output(instruction_output),
	.write_adder(write_adder),
	.read_adder(read_adder)
	);
	
	always #50 clock <= ~clock;
	
	task INSTMEM
	(
		input logic [14:0] input_inst, [14:0] output_inst, input logic write_en
	);
	@(posedge clock);
	instruction_input <= input_inst;
	read_address <= write_en;
	repeat(2) @(posedge clock);
	
	@(negedge clock);
	#1 check: assert(instruction_output == output_inst)
		$display("CORRECT | at %t, input: %b, output: %b, write_en: %d| actual output: %b, read_addr: %b, write_addr: %b",
			$time, input_inst, output_inst, write_en, instruction_output, read_adder, write_adder);
		else
		$display("INCORRECT | at %t, input: %b, output: %b, write_en: %d| actual output: %b, read_addr: %b, write_addr: %b",
			$time, input_inst, output_inst, write_en, instruction_output, read_adder, write_adder);
	endtask
	/*
	initial
	begin
	
		INSTMEM(15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
		INSTMEM(15'b000_000_000_000_001, 15'b000_000_000_000_000, 1'b1);
		INSTMEM(15'b000_000_000_000_010, 15'b000_000_000_000_000, 1'b0);
		INSTMEM(15'b000_000_000_000_011, 15'b000_000_000_000_000, 1'b0);
		INSTMEM(15'b000_000_000_000_100, 15'b000_000_000_000_000, 1'b0);
		INSTMEM(15'b000_000_000_000_101, 15'b000_000_000_000_000, 1'b1);
		
		INSTMEM(15'b000_000_010_000_000, 15'b000_000_000_000_000, 1'b0);
		INSTMEM(15'b000_000_101_000_000, 15'b000_000_000_000_000, 1'b0);
		INSTMEM(15'b000_000_010_010_010, 15'b000_000_000_000_000, 1'b0);
		INSTMEM(15'b000_000_001_000_000, 15'b000_000_000_000_000, 1'b1);
		INSTMEM(15'b000_000_001_000_000, 15'b000_000_000_000_000, 1'b1);
	end
	*/
	
	initial begin
   write_adder = 0;
   read_adder  = 0;

   INSTMEM(15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
   write_adder++; read_adder++;

   INSTMEM(15'b000_000_000_000_001, 15'b000_000_000_000_001, 1'b1);
   write_adder++; read_adder++;

   INSTMEM(15'b000_000_000_000_010, 15'b000_000_000_000_010, 1'b1);
   write_adder++; read_adder++;
	 
	INSTMEM(15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_000_000_001, 15'b000_000_000_000_001, 1'b1);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_000_000_010, 15'b000_000_000_000_010, 1'b1);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_000_000_011, 15'b000_000_000_000_011, 1'b1);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_000_000_100, 15'b000_000_000_000_100, 1'b0);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_000_000_101, 15'b000_000_000_000_101, 1'b1);
	write_adder++; read_adder++;
		
	INSTMEM(15'b000_000_010_000_000, 15'b000_000_010_000_000, 1'b0);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_101_000_000, 15'b000_000_101_000_000, 1'b0);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_010_010_010, 15'b000_000_010_010_010, 1'b0);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_001_000_000, 15'b000_000_001_000_000, 1'b1);
	write_adder++; read_adder++;
	INSTMEM(15'b000_000_001_000_000, 15'b000_000_001_000_000, 1'b1);
	write_adder++; read_adder++;

   // add more tests...
	end

endmodule