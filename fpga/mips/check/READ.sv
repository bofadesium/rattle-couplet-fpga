// Reads one fifteen-bit word out of 16 or 64, as a tree. Yosys builds a much larger circuit from all[15*n +: 15].
module READ_16(input wire [16*15-1:0] all, input wire [3:0] n, output wire [14:0] word);
	wire [8*15-1:0] eight = n[3] ? all[16*15-1:8*15] : all[8*15-1:0];
	wire [4*15-1:0] four = n[2] ? eight[8*15-1:4*15] : eight[4*15-1:0];
	wire [2*15-1:0] two = n[1] ? four[4*15-1:2*15] : four[2*15-1:0];
	assign word = n[0] ? two[2*15-1:15] : two[14:0];
endmodule

module READ_64(input wire [64*15-1:0] all, input wire [5:0] n, output wire [14:0] word);
	wire [32*15-1:0] half = n[5] ? all[64*15-1:32*15] : all[32*15-1:0];
	wire [16*15-1:0] quarter = n[4] ? half[32*15-1:16*15] : half[16*15-1:0];
	READ_16 REST(quarter, n[3:0], word);
endmodule
