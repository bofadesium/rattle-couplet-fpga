// Random programs with branches, run with the switch off, next to the same programs worked out in plain integers.
// Every instruction has at least four idle slots after it. An idle slot is a compare or the unused code, with
// anything in its other bits. Registers, memory and the program counter are compared after every instruction.
module PROGRAMS;
	localparam int PROGRAMS = 5000, CLOCKS = 300;

	logic clock = 1'b0;
	always #50 clock = ~clock;
	TOP_LEVEL DUT(.clock(clock), .reset(1'b0), .switch(1'b0), .input_data(15'd0),
		.write_data_output(), .overflow(), .sign());

	int unsigned seed = 1; // the same programs in every simulator
	function automatic int pick(input int n); // 0 to n - 1
		seed = seed * 1103515245 + 12345;
		return int'((seed >> 8) % n);
	endfunction

	function automatic int wrap(input int v); // the signed number that the last fifteen bits of v stand for
		int w = v & 32767;
		return w > 16383 ? w - 32768 : w;
	endfunction

	logic [14:0] slots[64];
	int register[16], memory[64], pc; // what they should be
	int wrong = 0, instructions = 0, loads = 0, stores = 0, branches = 0;
	int s, t, d, offset;
	logic bad;

	function automatic logic [14:0] idle();
		return {3'(5 + pick(3)), 12'(pick(4096))};
	endfunction

	// Few registers and small numbers half of the time, so that programs read what they wrote and branch.
	task automatic write_program();
		int narrow = pick(2), at, first;
		for (int k = 0; k < 64; k++) slots[k] = idle();
		first = pick(5);
		for (at = first; at + 5 <= 64 + first && at < 64; at += 5 + pick(2))
			slots[at] = {3'(pick(5)), 4'(narrow == 1 ? pick(4) : pick(16)), 4'(narrow == 1 ? pick(4) : pick(16)),
				4'(narrow == 1 ? pick(4) : pick(16))};
		for (int k = 0; k < 16; k++) register[k] = wrap(narrow == 1 ? pick(3) : pick(32768));
		for (int k = 0; k < 64; k++) memory[k] = wrap(narrow == 1 ? pick(3) : pick(32768));
	endtask

	initial
	begin
		for (int n = 0; n < PROGRAMS; n++) begin
			// Idle until nothing is left in the pipeline, then put the program in, wherever the program counter is.
			for (int k = 0; k < 64; k++) DUT.INSTMEM.memory[k] = idle();
			repeat (10) @(negedge clock);
			write_program();
			pc = int'(DUT.pc_output);
			slots[(pc + 63) % 64] = idle(); // this slot is being fetched already, but isn't part of the run
			for (int k = 0; k < 64; k++) DUT.INSTMEM.memory[k] = slots[k];
			for (int k = 0; k < 16; k++) DUT.REGMEM.register[k] = 15'(register[k]);
			for (int k = 0; k < 64; k++) DUT.DATAMEM.mem[k] = 15'(memory[k]);
			bad = 0;
			for (int c = 0; c < CLOCKS && !bad; c++) begin
				// One clock into this slot, the last instruction has written what it had to.
				@(negedge clock);
				for (int k = 0; k < 16; k++) if (DUT.REGMEM.register[k] != 15'(register[k])) bad = 1;
				for (int k = 0; k < 64; k++) if (DUT.DATAMEM.mem[k] != 15'(memory[k])) bad = 1;
				s = register[slots[pc][11:8]];
				t = register[slots[pc][7:4]];
				d = int'(slots[pc][3:0]);
				offset = d > 7 ? d - 16 : d;
				if (slots[pc][14:12] < 5) begin
					for (int k = 1; k < 5; k++) begin
						if (int'(DUT.pc_output) != (pc + k) % 64) bad = 1;
						@(negedge clock);
						c++;
					end
					instructions++;
				end
				case (slots[pc][14:12])
					0: begin memory[(s + offset) & 63] = t; stores++; pc = (pc + 5) % 64; end
					1: begin register[d] = wrap(s + t); pc = (pc + 5) % 64; end
					2: begin register[d] = wrap(s - t); pc = (pc + 5) % 64; end
					3: begin register[slots[pc][7:4]] = memory[(s + offset) & 63]; loads++; pc = (pc + 5) % 64; end
					4: if (s == t) begin branches++; pc = d; end else pc = (pc + 5) % 64;
					default: pc = (pc + 1) % 64;
				endcase
				if (int'(DUT.pc_output) != pc) bad = 1;
			end
			wrong += int'(bad);
		end
		$display("SUMMARY programs=%0d wrong=%0d instructions=%0d loads=%0d stores=%0d branches_taken=%0d",
			PROGRAMS, wrong, instructions, loads, stores, branches);
		$finish;
	end
endmodule
