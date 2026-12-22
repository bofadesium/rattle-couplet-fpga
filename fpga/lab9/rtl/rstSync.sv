module rstSync(
	input logic clk,
	input logic resetButton,
	output logic resetSync
);
	logic intRst;
	
always_ff@(posedge clk or negedge resetButton)
begin
	if(!resetButton) begin
		intRst <= 1'b0;
		resetSync <= 1'b0;
	end
	
	else begin
		intRst <= 1'b1;
		resetSync <= intRst;
	end
	
end

endmodule