module fifteenBitSplitter(
	input logic [14:0] data_IN,
	output logic [5:0] A, B,
	output logic [2:0] operation
);

// Layout: [14:12] = operation, [11:6] = A, [5:0] = B
assign operation = data_IN[14:12];
assign A         = data_IN[11:6];
assign B         = data_IN[5:0];

endmodule
