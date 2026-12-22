// The lab testbench never calls $finish. This second top-level module ends the run,
// so the testbench itself stays unchanged.
module STOP();
	initial #3000 $finish;
endmodule
