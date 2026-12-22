module lab9TopLevel(
	input logic clk,
	input logic operatorButton, resetButton, readWriteButton,
	input logic [14:0] dataIn,
	output logic FIFO_full, FIFO_empty, sign, overflow,
	output logic [6:0] hexTensA, hexOnesA, hexTensB, hexOnesB, hexTensC, hexOnesC
	
);

	logic resetSync, rise_edge, rise_edge1, w_en, r_en, readWriteSignal;
	logic [3:0] w_addr, r_addr;
	logic [14:0] dataOut;
	logic [5:0] A_val, B_val, result;
	logic [2:0] operation;
	

rstSync RstButtonSync(
	.clk(clk),
	.resetButton(resetButton),
	.resetSync(resetSync)
);

sync pushButton1(
	.clk(clk), 
	.async_signal(operatorButton), 
	.rise_edge(rise_edge)
);

sync pushButton2(
	.clk(clk), 
	.async_signal(readWriteButton), 
	.rise_edge(rise_edge1)
);

readWriteFSM myFSM(
	.clock(clk),
	.readWriteSignal(readWriteSignal),
	.readWriteRise(rise_edge1)
);

lab9Control Control(
	.clock(clk),
	.reset(resetSync),
	.wr_en(readWriteSignal), 
	.btn(rise_edge),
	.w_addr(w_addr), 
	.r_addr(r_addr),
	.FIFO_full(FIFO_full), 
	.FIFO_empty(FIFO_empty), 
	.r_en(r_en), 
	.w_en(w_en)
);

lab9FIFO FIFOFunc(
	.clock(clk), 
	.write_en(w_en), 
	.read_en(r_en), 
	//.reset(resetSync),
	.w_addr(w_addr), 
	.r_addr(r_addr),
	.data_IN(dataIn),
	.data_OUT(dataOut)
);

fifteenBitSplitter Splitter(
	.data_IN(dataOut),
	.A(A_val), 
	.B(B_val),
	.operation(operation)
);

lab9ALU ALUFunc(
	.A(A_val), 
	.B(B_val),
	.operation(operation),
	.overflow(overflow),
	.result(result)
);

dualDisplay displayA(
	.inputValue(A_val), 
	.disp1(hexTensA), 
	.disp2(hexOnesA)
);

dualDisplay displayB(
	.inputValue(B_val), 
	.disp1(hexTensB), 
	.disp2(hexOnesB)
);

dualDisplay displayResult(
	.inputValue(result), 
	.disp1(hexTensC), 
	.disp2(hexOnesC), 
	.neg(sign)
);
endmodule