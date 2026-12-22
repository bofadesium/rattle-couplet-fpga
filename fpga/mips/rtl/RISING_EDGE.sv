module RISING_EDGE(
    input logic clk,
    input logic async_signal, // Asynchronous input signal
    //output logic sync_signal, // Synchronized version of the input signal
    output logic rise_edge   // Rising edge indicator
);
// Two-stage synchronizer registers
	logic sync_reg1;
	logic sync_reg2;
	

    // Two-stage synchronization
    always_ff @(posedge clk) begin
        sync_reg1 <= async_signal; // First stage
        sync_reg2 <= sync_reg1;    // Second stage
    end

    // Synchronized signal output
    //assign sync_signal = sync_reg2;

    // Detect rising edge (sync_reg2 goes from 0 to 1)
    always_ff @(posedge clk) begin
        rise_edge <= sync_reg1 & ~sync_reg2;
    end

endmodule