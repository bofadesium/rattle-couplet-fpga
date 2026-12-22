// STAND-IN, not the original file. PROGRAM_COUNTER.sv is listed in TOP_LEVEL.qsf but is missing
// from the source repository. The ports come from TOP_LEVEL.sv; the behaviour is a guess:
// reset clears the counter, `zero` jumps to the absolute address Baddress, otherwise take pc_input.
module PROGRAM_COUNTER
(
	input  logic clock, reset, zero,
	input  logic [5:0] pc_input,
	input  logic [3:0] Baddress,
	output logic [5:0] pc_output
);
	always_ff @(posedge clock)
	begin
		if (reset)
			pc_output <= 6'd0;
		else if (zero)
			pc_output <= {2'b00, Baddress};
		else
			pc_output <= pc_input;
	end
endmodule
