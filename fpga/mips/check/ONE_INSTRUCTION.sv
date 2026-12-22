// One instruction in the whole processor, next to one step of the proven circuit in spec/STEP.sv.
// OP is its operation, and its other bits can be anything. Four idle slots come before it and four after.
// The registers, the memory, the program counter and the pipeline start with anything in them.
// Where this instruction's check ends, the next one's begins: with the same four idle slots, and the registers and
// memory as they are by then. So what holds here for one instruction holds for one after another.
// When the instruction is itself an idle slot, the next one can begin a clock later instead.
// The first four outputs are 1 where the two differ. processor.sh asks whether they ever are.
module ONE_INSTRUCTION #(parameter logic [2:0] OP = 0)
(
	input logic clock,
	input logic [11:0] any_fields,
	input logic [3:0] any_register,
	input logic [5:0] any_word,
	input logic [13:0] any_idle,
	output logic registers, memory, next, screen,
	output logic ran // 1 in the last clock, to show that the check gets there
);
	// What to run, and which register and which word of memory to look at. Free, then held still.
	logic [3:0] now = 0;
	logic [11:0] fields;
	logic [3:0] r;
	logic [5:0] k;
	always_ff @(posedge clock)
	begin
		now <= now == 15 ? now : now + 1;
		if (now == 0)
		begin
			fields <= any_fields;
			r <= any_register;
			k <= any_word;
		end
	end

	// An idle slot is code 101, 110 or 111 with anything after it. None of them writes. All zeros would be a store.
	wire [14:0] idle = {1'b1, any_idle[13:12] == 0 ? 2'b01 : any_idle[13:12], any_idle[11:0]};

	// The instruction reaches the decoder at clock 4, two clocks after its slot.
	logic [14:0] shown;
	logic sign;
	TOP_LEVEL DUT(.clock(clock), .reset(1'b0), .switch(1'b1), .input_data(now == 4 ? {OP, fields} : idle),
		.write_data_output(shown), .sign(sign), .overflow());

	// The processor's registers, memory and program counter. processor.sh connects them.
	wire [16*15-1:0] all_registers;
	wire [64*15-1:0] all_memory;
	wire [5:0] pc;
	wire [14:0] a_now, b_now, m_now, r_now, k_now;
	READ_16 READ_A(all_registers, fields[11:8], a_now);
	READ_16 READ_B(all_registers, fields[7:4], b_now);
	READ_16 READ_R(all_registers, r, r_now);
	READ_64 READ_M(all_memory, address[5:0], m_now);
	READ_64 READ_K(all_memory, k, k_now);

	// The same instruction in the proven circuits. The registers are read when it is in the decoder,
	// and the memory one clock later, when the address is known.
	logic [14:0] a, b, m, r_before, k_before;
	logic [5:0] slot;
	always_ff @(posedge clock)
	begin
		if (now == 2)
			slot <= pc;
		if (now == 4)
		begin
			a <= a_now;
			b <= b_now;
			r_before <= r_now;
		end
		if (now == 5)
		begin
			m <= m_now;
			k_before <= k_now;
		end
	end
	wire [14:0] address, reg_to, reg_value, next_slot, number_on_screen;
	wire reg_write, mem_write, taken, sign_on_screen;
	STEP PROVEN(.op(OP), .a(a), .b(b), .m(m), .t({11'd0, fields[7:4]}), .d({11'd0, fields[3:0]}), .pc({9'd0, slot}),
		.address(address), .reg_write(reg_write), .reg_to(reg_to), .reg_value(reg_value), .mem_write(mem_write),
		.taken(taken), .next(next_slot));
	REFERENCE PROVEN_ALU(.read_data_one(a), .read_data_two(b), .alu_op(OP), .magnitude(number_on_screen),
		.sign(sign_on_screen), .alu_result(), .zero(), .overflow());

	// The ALU has its turn at clock 5. The next instruction would have its slot at clock 7: a branch's target, or
	// the slot after the four idle ones. It would find the registers at clock 9 and the memory at clock 10.
	assign screen = now == 5 && {shown, sign} != {number_on_screen, sign_on_screen};
	assign next = (now > 2 && now < 7 && pc != slot + now - 6'd2)
		|| (now == 7 && pc != (taken ? next_slot[5:0] : next_slot[5:0] + 6'd4));
	assign registers = (now == 9 && r_now != (reg_write && reg_to == r ? reg_value : r_before))
		|| (OP > 4 && now == 5 && r_now != r_before);
	assign memory = (now == 10 && k_now != (mem_write && address == k ? b : k_before))
		|| (OP > 4 && now == 6 && k_now != k_before);
	assign ran = now == 10;
endmodule

// Stands in for the instruction memory: what goes in reaches the decoder at once. ONE_FETCH.sv checks the real one.
module INSTRUCTION_MEMORY
(
	input logic clock, read_address,
	input logic [14:0] instruction_input,
	input logic [5:0] write_adder, read_adder,
	output logic [14:0] instruction_output
);
	assign instruction_output = instruction_input;
endmodule
