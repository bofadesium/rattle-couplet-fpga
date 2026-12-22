// Uses the calculator the way a person would: set the switches, press a button, let go, read the display.
// Every press lasts several clocks and nothing moves near a clock edge, so the checker adds no races.
// The model is a plain queue in ordinary SystemVerilog. It is NOT the proven Rattle reference.
module CALCULATOR_CHECK();
	logic clk = 1'b0, resetButton = 1'b1, readWriteButton = 1'b1, operatorButton = 1'b1;
	logic [14:0] dataIn = 15'd0;
	logic FIFO_full, FIFO_empty, sign, overflow;
	logic [6:0] hexTensA, hexOnesA, hexTensB, hexOnesB, hexTensC, hexOnesC;

	lab9TopLevel dut(.clk(clk), .operatorButton(operatorButton), .resetButton(resetButton),
		.readWriteButton(readWriteButton), .dataIn(dataIn), .FIFO_full(FIFO_full), .FIFO_empty(FIFO_empty),
		.sign(sign), .overflow(overflow), .hexTensA(hexTensA), .hexOnesA(hexOnesA), .hexTensB(hexTensB),
		.hexOnesB(hexOnesB), .hexTensC(hexTensC), .hexOnesC(hexOnesC));

	always #10 clk = ~clk;

	integer right, wrong, flag_errors, i, n, k, head, tail;
	reg writing;
	reg [14:0] model [0:1023];

	// Segment codes back to digits. -1 means the code isn't a digit.
	function integer digit(input [6:0] seg);
		case (seg)
			7'b1000000: digit = 0;
			7'b1111001: digit = 1;
			7'b0100100: digit = 2;
			7'b0110000: digit = 3;
			7'b0011001: digit = 4;
			7'b0010010: digit = 5;
			7'b0000010: digit = 6;
			7'b1111000: digit = 7;
			7'b0000000: digit = 8;
			7'b0010000: digit = 9;
			default:    digit = -1;
		endcase
	endfunction

	function integer number(input [6:0] tens, input [6:0] ones);
		number = (digit(tens) < 0 || digit(ones) < 0) ? -1 : 10 * digit(tens) + digit(ones);
	endfunction

	function integer s6(input [5:0] v);
		s6 = v[5] ? v - 64 : v;
	endfunction

	function integer magnitude(input integer v);
		magnitude = v < 0 ? -v : v;
	endfunction

	// The 6-bit answer for one entry: [14:12] operation, [11:6] A, [5:0] B.
	function integer answer(input [14:0] d);
		reg [5:0] a, b, r;
		begin
			a = d[11:6];
			b = d[5:0];
			case (d[14:12])
				3'b000: r = a + b;
				3'b001: r = a - b;
				3'b100: r = a == b;
				3'b101: r = a > b;
				3'b110: r = a < b;
				3'b111: r = a == 0;
				default: r = 0;
			endcase
			answer = s6(r);
		end
	endfunction

	task pressOperator;
		begin
			@(negedge clk) operatorButton = 1'b0;
			repeat (6) @(negedge clk);
			operatorButton = 1'b1;
			repeat (8) @(negedge clk);
		end
	endtask

	task pressMode;
		begin
			@(negedge clk) readWriteButton = 1'b0;
			repeat (6) @(negedge clk);
			readWriteButton = 1'b1;
			repeat (8) @(negedge clk);
			writing = !writing;
		end
	endtask

	task pressReset;
		begin
			@(negedge clk) resetButton = 1'b0;
			repeat (6) @(negedge clk);
			resetButton = 1'b1;
			repeat (8) @(negedge clk);
			head = 0;
			tail = 0;
		end
	endtask

	task checkFlags;
		if (FIFO_empty !== (tail == head) || FIFO_full !== (tail - head == 8)) begin
			flag_errors = flag_errors + 1;
			if (flag_errors <= 3) $display("  with %0d stored: full=%b empty=%b", tail - head, FIFO_full, FIFO_empty);
		end
	endtask

	task store(input [14:0] d);
		begin
			dataIn = d;
			pressOperator;
			if (tail - head < 8) begin
				model[tail] = d;
				tail = tail + 1;
			end
			checkFlags;
		end
	endtask

	task read(input reg print);
		reg [14:0] d;
		integer a, b, c;
		begin
			dataIn = $random;   // moving the switches must not disturb a read
			pressOperator;
			if (tail > head) begin
				d = model[head];
				head = head + 1;
				a = number(hexTensA, hexOnesA);
				b = number(hexTensB, hexOnesB);
				c = number(hexTensC, hexOnesC);
				if (sign === 1'b1) c = -c;
				if (a == magnitude(s6(d[11:6])) && b == magnitude(s6(d[5:0])) && c == answer(d)) right = right + 1;
				else wrong = wrong + 1;
				if (print) $display("  stored op %b A=%0d B=%0d, answer %0d | display A=%0d B=%0d C=%0d overflow=%b",
					d[14:12], s6(d[11:6]), s6(d[5:0]), answer(d), a, b, c, overflow);
			end
			checkFlags;
		end
	endtask

	initial begin
		right = 0; wrong = 0; flag_errors = 0; head = 0; tail = 0;
		writing = 1'b0;   // the design starts in read mode
		repeat (8) @(negedge clk);
		pressReset;

		// The eight entries from the lab testbench.
		pressMode;
		store(15'b000_000010_000101);
		store(15'b001_000010_000101);
		store(15'b000_010100_010100);
		store(15'b100_010100_010100);
		store(15'b110_001010_010100);
		store(15'b101_001010_010100);
		store(15'b000_001111_011001);
		store(15'b001_011110_001010);
		pressMode;
		repeat (8) read(1'b1);
		$display("SUMMARY lab_entries right=%0d wrong=%0d flag_errors=%0d", right, wrong, flag_errors);

		// 400 rounds of random stores, reads, mode changes and resets, past full and past empty.
		right = 0; wrong = 0; flag_errors = 0;
		pressReset;
		for (i = 0; i < 400; i = i + 1) begin
			k = $random;
			n = k[2:0] + 1;
			if (k[8:4] == 0 || tail > 1000) pressReset;
			if (k[3] != writing) pressMode;
			repeat (n) if (writing) store($random); else read(1'b0);
		end
		$display("SUMMARY random_entries right=%0d wrong=%0d flag_errors=%0d", right, wrong, flag_errors);
		$finish;
	end
endmodule
