module TOP_LEVEL
(
	input logic clock, switch, reset,
	input logic [14:0] input_data,
	output logic overflow, sign,
	output logic [14:0] write_data_output
);

	// internal logic
	logic [3:0] Write_register;
	// PROGRAM_COUNTER.sv
	logic [5:0] pc_output;
	// INSTRUCTION_MEMORY.sv
	logic [14:0] instruction_output;
	// CONTROL.sv
	logic RegDst, Branch, MemRead, MemtoReg, mem_write, ALUSrc, RegWrite;
	// REGISTERS.sv
	logic [14:0] read_data_one, read_data_two;
	// ALU.sv
	logic [14:0] alu_result, magnitude;
	logic zero;
	//DATA_MEMORY.sv
	logic [14:0] write_data, read_data;
	//RISING_EDGE.SV
	logic pc_exmem_zero;
	logic [5:0] pc_next;
	//logic btn_sig;
	//logic r_en, w_en;
/*
	RISING_EDGE RISE_EDGE
	(
	.clk(clock), 
	.async_signal(psh_btn), 
	.rise_edge(btn_sig)
);

	BUTTON_CONTROL BUTTON_CTRL
	(
	.clock(clock), 
	//.wr_en(wr_en), 
	.btn(btn_sig),
	.r_en(r_en), 
	.w_en(w_en)
);
*/
	always_comb
	begin
		pc_next = pc_output + 1;
	end

	PROGRAM_COUNTER PGRMCTR
	(
	.clock(clock),
	.reset(reset),
	.zero(pc_exmem_zero),
	.pc_input(pc_next),
	.pc_output(pc_output),
	.Baddress(target_exmem)
	);

	logic [5:0] pc_ifid;
	always_ff @(posedge clock)
	begin
		pc_ifid <= pc_output;
	end

	INSTRUCTION_MEMORY INSTMEM
	(
	.clock(clock),
	.read_address(switch),
	.instruction_input(input_data),
	.write_adder(pc_output),
	.read_adder(pc_ifid),
	.instruction_output(instruction_output)
	);
	

	CONTROL CTRL
	(
	.opcode(instruction_output[14:12]),
	.RegDst(RegDst),
	.Branch(Branch),
	.MemRead(MemRead),
	.MemtoReg(MemtoReg),
	.mem_write(mem_write),
	.ALUSrc(ALUSrc),
	.RegWrite(RegWrite)
	);

	always_comb
	begin
		if(RegDst)
			Write_register = (instruction_output[3:0]);
		else
			Write_register = (instruction_output[7:4]);
	end

	// each stage keeps the control signals of its own instruction
	logic ALUSrc_idex, RegWrite_idex, MemtoReg_idex, mem_write_idex;
	logic RegWrite_exmem, MemtoReg_exmem, mem_write_exmem;
	logic RegWrite_memwb, MemtoReg_memwb;
	logic [3:0] Write_register_idex, Write_register_exmem, Write_register_memwb;
	logic [3:0] target_idex, target_exmem; // where a branch goes, or the offset of a load or store

	always_ff @(posedge clock)
	begin
		ALUSrc_idex <= ALUSrc;
		RegWrite_idex <= RegWrite;
		MemtoReg_idex <= MemtoReg;
		mem_write_idex <= mem_write;
		Write_register_idex <= Write_register;
		target_idex <= instruction_output[3:0];

		RegWrite_exmem <= RegWrite_idex;
		MemtoReg_exmem <= MemtoReg_idex;
		mem_write_exmem <= mem_write_idex;
		Write_register_exmem <= Write_register_idex;
		target_exmem <= target_idex;

		RegWrite_memwb <= RegWrite_exmem;
		MemtoReg_memwb <= MemtoReg_exmem;
		Write_register_memwb <= Write_register_exmem;
	end

	REGISTERS REGMEM
	(
	.clock(clock),
	.reset(reset),
	.register_write(RegWrite_memwb),
	.read_register_one(instruction_output[11:8]),
	.read_register_two(instruction_output[7:4]),
	.write_register(Write_register_memwb),
	.write_data(write_data),
	.read_data_one(read_data_one),
	.read_data_two(read_data_two)
	);
	
	logic [14:0] pc_idex_one, pc_idex_two;
	logic [2:0] opcode_idex;

	always_ff @(posedge clock)
	begin
		pc_idex_one <= read_data_one;
		pc_idex_two <= read_data_two;
		opcode_idex <= instruction_output[14:12];
	end
	ALU ALUMOD
	(
	.read_data_one(pc_idex_one),
	.read_data_two(pc_idex_two),
	.alu_op(opcode_idex),
	.alu_result(alu_result),
	.magnitude(magnitude),
	.zero(zero),
	.overflow(overflow),
	.sign(sign)
	);

	logic [14:0] pc_exmem_address, pc_exmem_write_data;
	
	always_ff @(posedge clock)
	begin
		if(ALUSrc_idex) // a load or store goes to the first register plus its offset, -8 to 7
			pc_exmem_address <= pc_idex_one + {{11{target_idex[3]}}, target_idex};
		else
			pc_exmem_address <= alu_result;
		pc_exmem_write_data <= pc_idex_two;
		pc_exmem_zero <= zero;
	end
	
	DATA_MEMORY DATAMEM
	(
	.clock(clock),
	.mem_write(mem_write_exmem),
	.address({9'd0, pc_exmem_address[5:0]}), // 64 slots
	.write_data(pc_exmem_write_data),
	.read_data(read_data),
	.reset(reset)
);

	logic [14:0] pc_memwb_address;
	
	always_ff @(posedge clock)
	begin
		pc_memwb_address <= pc_exmem_address;
	end

	always_comb
	begin
		if(MemtoReg_memwb)
			write_data = read_data; // the memory already holds it for one clock
		else
			write_data = pc_memwb_address;
		
	end
	
	assign write_data_output = magnitude;
endmodule