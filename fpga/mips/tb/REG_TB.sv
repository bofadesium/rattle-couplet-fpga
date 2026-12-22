module REG_TB();

	logic clock = 1'b0;
	logic register_write = 1'b1;
	logic [3:0] read_register_one, read_register_two, write_register;
	logic [14:0] write_data;
	logic [14:0] read_data_one, read_data_two;
	logic reset = 1'b1;
	
	REGISTERS DUT
	(
	.clock(clock),
	.register_write(register_write),
	.read_register_one(read_register_one),
	.read_register_two(read_register_two),
	.write_register(write_register),
	.write_data(write_data),
	.read_data_one(read_data_one),
	.read_data_two(read_data_two),
	.reset(reset)
	);
	
	always #50 clock <= ~clock;
	
	task REGMEM
	(
		input logic [14:0] input_data, [14:0] output_reg_one, [14:0] output_reg_two, input logic write_en
	);
	@(posedge clock);
	write_data <= input_data;
	register_write <= write_en;
	repeat(2) @(posedge clock);
	
	@(negedge clock);
	#1 check: assert((read_data_one == output_reg_one) && (read_data_two == output_reg_two))
		$display("CORRECT | at %t, input_data: %b, output_reg_one %b, output_reg_two: %b, write_en: %b | expected out one: %b, expected out two: %b",
			$time, input_data, output_reg_one, output_reg_two, write_en, read_data_one, read_data_two);
		else
		$display("INCORRECT | at %t, input_data: %b, output_reg_one %b, output_reg_two: %b, write_en: %b | expected out one: %b, expected out two: %b",
			$time, input_data, output_reg_one, output_reg_two, write_en, read_data_one, read_data_two);
	endtask
/*
	initial begin
	read_register_one = 0;
	read_register_two = 0;
	write_register = 0;

	reset = 1;
	repeat (2) @(posedge clock);
	reset = 0;
	@(posedge clock); // now safe to issue writes & checks

	
	
   REGMEM(15'b000_000_000_000_000, 15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
   read_register_one++; read_register_two++; write_register++;
	REGMEM(15'b000_001_000_000_001, 15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
   read_register_one++; read_register_two++; write_register++;
	REGMEM(15'b000_010_000_000_010, 15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b0);
   read_register_one++; read_register_two++; write_register++;
	REGMEM(15'b000_100_000_000_100, 15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
   read_register_one++; read_register_two++; write_register++;
	REGMEM(15'b001_000_000_001_000, 15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b0);
   read_register_one++; read_register_two++; write_register++;
	REGMEM(15'b010_000_000_010_000, 15'b000_000_000_000_000, 15'b000_000_000_000_000, 1'b1);
   read_register_one++; read_register_two++; write_register++;

	end
*/

initial begin
    $display("time input_data write_reg write_en read1 read2 stored_at_write_reg");
    forever begin
        @(posedge clock);
        $display("%0t %b %0d %b %b %b %b",
            $time,
            input_data,
            write_register,      // if accessible in TB, or print via DUT ports
            register_write,
            DUT.read_data_one,
            DUT.read_data_two,
            DUT.REGFILE.store_at_write_reg // (if you expose it)
        );
    end
end

endmodule