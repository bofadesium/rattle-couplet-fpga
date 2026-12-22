// The instruction memory in the whole processor, with anything in it and the program counter anywhere.
// Two clocks after its slot, an instruction reaches the decoder. With the switch on it is the one on input_data,
// and the slot keeps it. With the switch off it is the one in the slot. No other slot changes.
// The first two outputs are 1 where that fails. processor.sh asks whether they ever are.
module ONE_FETCH
(
	input logic clock, any_switch,
	input logic [14:0] any_input,
	input logic [5:0] any_slot,
	output logic fetched, kept,
	output logic ran
);
	logic [1:0] now = 0;
	always_ff @(posedge clock)
		now <= now == 3 ? now : now + 1;

	TOP_LEVEL DUT(.clock(clock), .reset(1'b0), .switch(any_switch), .input_data(any_input),
		.write_data_output(), .sign(), .overflow());

	// The processor's instruction memory, program counter and decoder input. processor.sh connects them.
	wire [64*15-1:0] all_slots;
	wire [5:0] pc;
	wire [14:0] decoded, here, j_now;
	READ_64 READ_HERE(all_slots, pc, here);
	logic [5:0] j; // the slot to look at
	READ_64 READ_J(all_slots, now == 0 ? any_slot : j, j_now);

	logic [14:0] expected, j_expected;
	always_ff @(posedge clock)
		if (now == 0)
		begin
			j <= any_slot;
			expected <= any_switch ? any_input : here;
			j_expected <= any_switch && pc == any_slot ? any_input : j_now;
		end

	assign kept = now == 1 && j_now != j_expected;
	assign fetched = now == 2 && decoded != expected;
	assign ran = now == 2;
endmodule
