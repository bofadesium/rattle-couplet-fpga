// The original testbenches never call $finish. This second top-level module ends the run,
// so the testbenches themselves stay unchanged.
module STOP();
	initial #20000 $finish;
endmodule
