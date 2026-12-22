module lab9TopLevelTestbench();
    logic clk = 1'b0;
    logic resetButton = 1'b1;
    logic readWriteButton = 1'b1;
    logic operatorButton = 1'b1;
    logic FIFO_full, FIFO_empty, overflow, sign;
    logic [14:0] dataIn;
    logic [6:0] hexTensA, hexOnesA, hexTensB, hexOnesB, hexTensC, hexOnesC;
    
    lab9TopLevel dut(
        .clk(clk), 
        .operatorButton(operatorButton), 
        .resetButton(resetButton), 
        .readWriteButton(readWriteButton),
        .dataIn(dataIn), 
        .FIFO_full(FIFO_full), 
        .FIFO_empty(FIFO_empty), 
        .overflow(overflow), 
        .sign(sign),
        .hexTensA(hexTensA), 
        .hexOnesA(hexOnesA), 
        .hexTensB(hexTensB), 
        .hexOnesB(hexOnesB), 
        .hexTensC(hexTensC), 
        .hexOnesC(hexOnesC)
    );
    
    always #10 clk <= ~clk;
    
    task writeMode();
        $display("\n\nWrite mode enabled\n");
	repeat(5)@(posedge clk);
	@(posedge clk);
	readWriteButton = 1'b0;
	@(posedge clk);
	readWriteButton = 1'b1;
	repeat(5)@(posedge clk);
    endtask

	task writeData(input logic [14:0] data);
		dataIn = data;
	@(posedge clk);
		operatorButton = 1'b0;
	@(posedge clk);
		operatorButton = 1'b1;
    endtask
    
    task readMode();
        $display("\n\nRead mode enabled\n");
	@(posedge clk);
	readWriteButton = 1'b0;
	@(posedge clk);
	readWriteButton = 1'b1;
	repeat(5)@(posedge clk);
    endtask
    
    task readData(input logic [6:0] expectedTens, input logic [6:0] expectedOnes);
        $display("Reading data...");
        @(posedge clk);
        // Press operator button
        operatorButton = 1'b1;
        @(posedge clk);
        @(posedge clk);
        // Release operator button
        operatorButton = 1'b0;
        repeat(10)@(posedge clk);
        $display("Time: %t", $time);
        $display("  A Display: Tens=%b Ones=%b", hexTensA, hexOnesA);
        $display("  B Display: Tens=%b Ones=%b", hexTensB, hexOnesB);
        $display("  C Display: Tens=%b Ones=%b", hexTensC, hexOnesC);
        $display("  Status: Full=%b | Empty=%b | Overflow=%b | Sign=%b", 
                 FIFO_full, FIFO_empty, overflow, sign);
        
        if (expectedTens !== 7'bx && expectedOnes !== 7'bx) begin
            assert(expectedTens == hexTensC && expectedOnes == hexOnesC)
                $display("PASS: Expected Tens=%b Ones=%b, Result Tens=%b Ones=%b\n", 
                        expectedTens, expectedOnes, hexTensC, hexOnesC);
            else 
                $error("FAIL: Expected Tens=%b Ones=%b, Result Tens=%b Ones=%b\n", 
                      expectedTens, expectedOnes, hexTensC, hexOnesC);
        end
    endtask
    
    initial begin

        writeMode();
        
        $display("\n1. Adding 2+5");
        writeData(15'b000_000010_000101);
        
        $display("\n2. Subtracting 2-5");
        writeData(15'b001_000010_000101);
        
        $display("\n3. Adding 20 + 20");
        writeData(15'b000_010100_010100);
        
        $display("\n4. Is 20 == 20?");
        writeData(15'b100_010100_010100);
        
        $display("\n5. Is 10 < 20?");
        writeData(15'b110_001010_010100);
        
        $display("\n6. Is 10 > 20?");
        writeData(15'b101_001010_010100);
        
        $display("\n7. Adding 15 + 25");
        writeData(15'b000_001111_011001);
        
        $display("\n8. Subtracting 30 - 10");
        writeData(15'b001_011110_001010);
        
        $display("\n--- FIFO should now be FULL. FIFO_full = %b ---\n", FIFO_full);
        
        readMode();
        
        $display("\n1. Reading: 2+5 = 7");
        readData(7'b1111111, 7'b0000111);
        
        $display("\n2. Reading: 2-5 = -3");
        readData(7'b1111111, 7'b0000011);
        
        $display("\n3. Reading: 20+20 = 40");
        readData(7'b0100000, 7'b1111111);
        
        $display("\n4. Reading: 20==20 = 1");
        readData(7'b1111111, 7'b0000001);
        
        $display("\n5. Reading: 10<20 = 1");
        readData(7'b1111111, 7'b0000001);
        
        $display("\n6. Reading: 10>20 = 0");
        readData(7'b1111111, 7'b1000000);
        
        $display("\n7. Reading: 15+25 = 40");
        readData(7'b0100000, 7'b1111111);
        
        $display("\n8. Reading: 30-10 = 20");
        readData(7'b0000010, 7'b1111111);
        
        $display("\n--- FIFO should now be EMPTY. FIFO_empty = %b ---\n", FIFO_empty);
    end
endmodule