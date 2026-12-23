module lab9ALU(
	input logic [5:0] A, B, // 6b' input values
	input logic [2:0] operation, //instructions
	output logic overflow, // 1 = overflow
	output logic [5:0] result // 6b' value
);


always_comb
begin
	case(operation)
	3'b000: //ADD
	
		result = A + B;
	
	3'b001: //SUBTRACT
	
		result = A + (~B+1);
	
	3'b100: //EQUAL
	
		result = (A == B);
	
	3'b101: //GREATER THAN
	
		result = (A > B);
	
	3'b110: //LESS THAN
	
		result = (A < B);
	
	3'b111: //A EQUAL 0
	
		result = (A == 6'b000000);
	
	default: result <= 6'b000000;
	
	endcase
end
assign overflow = (operation == 3'b000) ? (A[5] == B[5] && result[5] != A[5]) :
                  (operation == 3'b001) ? (A[5] != B[5] && result[5] != A[5]) : 1'b0;
endmodule
