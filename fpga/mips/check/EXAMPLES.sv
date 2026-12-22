// Five instructions and what the processor does with them. Each gets one slot with idle slots around it, and is
// then held for 11 clocks, the way TOP_LEVEL_TB holds them. Last comes that testbench's add, which expects 11.
module EXAMPLES;
	localparam logic [14:0] IDLE = 15'b101_0000_0000_0000;

	logic clock = 1'b0, switch = 1'b1;
	logic [14:0] input_data = IDLE, shown;
	always #50 clock = ~clock;

	TOP_LEVEL DUT(.clock(clock), .reset(1'b0), .switch(switch), .input_data(input_data),
		.write_data_output(shown), .overflow(), .sign());

	function automatic int value(input logic [14:0] word); // as a signed number
		return word[14] ? int'(word) - 32768 : int'(word);
	endfunction

	// Registers 1 and 4 get r1 and r4, and register k gets 200 + k. Word k of the memory gets 100 + k.
	// Everything changes on the falling edge, halfway between two clocks.
	task automatic prepare(input int r1, r4);
		switch = 1'b1;
		input_data = IDLE;
		repeat (10) @(negedge clock);
		for (int k = 0; k < 16; k++) DUT.REGMEM.register[k] = 15'(k == 1 ? r1 : k == 4 ? r4 : 200 + k);
		for (int k = 0; k < 64; k++) DUT.DATAMEM.mem[k] = 15'(100 + k);
	endtask

	string landed; // the slot after the instruction and its four idle slots, if it isn't simply the next one
	task automatic give(input logic [14:0] instruction, input int clocks);
		logic [5:0] slot = DUT.pc_output;
		input_data = instruction;
		for (int k = 1; k <= clocks + 10; k++) begin
			@(negedge clock);
			if (k == clocks) input_data = IDLE;
			if (k == 5) landed = DUT.pc_output == slot + 6'd5 ? "no_jump" : $sformatf("%0d", DUT.pc_output);
		end
	endtask

	function automatic string changed(); // the words of memory that don't hold 100 + k any more
		string list = "";
		for (int k = 0; k < 64; k++)
			if (DUT.DATAMEM.mem[k] != 15'(100 + k)) list = {list, list == "" ? "" : ",", $sformatf("%0d", k)};
		return list == "" ? "none" : list;
	endfunction

	int number[2];
	string words[2];
	initial
	begin
		for (int held = 0; held < 2; held++) begin
			prepare(5, 6);
			give(15'b001_0001_0100_0110, held == 1 ? 11 : 1);
			number[held] = value(DUT.REGMEM.register[6]);
		end
		$display("SUMMARY r6 = 5 + 6: wanted=11 one_slot=%0d held=%0d", number[0], number[1]);

		for (int held = 0; held < 2; held++) begin
			prepare(15, 30);
			give(15'b010_0001_0100_0110, held == 1 ? 11 : 1);
			number[held] = value(DUT.REGMEM.register[6]);
		end
		$display("SUMMARY r6 = 15 - 30: wanted=-15 one_slot=%0d held=%0d", number[0], number[1]);

		for (int held = 0; held < 2; held++) begin
			prepare(10, 113);
			give(15'b011_0001_0100_0011, held == 1 ? 11 : 1);
			number[held] = value(DUT.REGMEM.register[4]);
		end
		$display("SUMMARY r4 = word 10 + 3: wanted=113 one_slot=%0d held=%0d", number[0], number[1]);

		for (int held = 0; held < 2; held++) begin
			prepare(10, 77);
			give(15'b000_0001_0100_0011, held == 1 ? 11 : 1);
			words[held] = changed();
		end
		$display("SUMMARY store in word 10 + 3: wanted=13 one_slot=%s held=%s", words[0], words[1]);

		for (int held = 0; held < 2; held++) begin
			prepare(7, 7);
			give(15'b100_0001_0100_1001, held == 1 ? 11 : 1);
			words[held] = landed;
		end
		$display("SUMMARY branch to slot 9 if 7 = 7: wanted=9 one_slot=%s held=%s", words[0], words[1]);

		// The second step of TOP_LEVEL_TB, r6 = r1 + r4. It has the switch off and never sets the registers.
		for (int on = 0; on < 2; on++)
			for (int filled = 0; filled < 2; filled++) begin
				prepare(filled == 1 ? 5 : 0, filled == 1 ? 6 : 0);
				switch = on == 1;
				input_data = 15'b001_0001_0100_0110;
				repeat (11) @(negedge clock);
				words[filled] = $sformatf("%0d", shown);
				if (filled == 1)
					$display("SUMMARY TOP_LEVEL_TB's add with switch=%0d: wanted=11 registers_0_and_0=%s registers_5_and_6=%s",
						on, words[0], words[1]);
			end
		$finish;
	end
endmodule
