`timescale 1ns / 1ps

/**
 * Module: Prime Testbench
 * This testbench module verfies the functioning of the code "prime.v"
 * This is a self checking exhaustive testbench.
 * It calculates the expected result using division (similar algorithm)
 */

module prime_tb();
    reg [9:0] NumMax;
    reg reset;
    reg clk;
    wire Prime;
    wire [9:0] NumberChecked;
    wire [9:0] NumberofPrimesFound;

    // Extra Variables required for Verification
    integer cycle_count;
    integer expected_primes;
    integer test_num, div;
    reg is_prime_ref;
    integer error_count = 0;
    integer loop_i;

    // Clock generation
    always #5 clk = ~clk;

    // Instantiate DUT
    prime dut (
        .NumMax(NumMax),
        .reset(reset),
        .clk(clk),
        .Prime(Prime),
        .NumberChecked(NumberChecked),
        .NumberofPrimesFound(NumberofPrimesFound)
    );

    // Cycle counter logic
    always @(posedge clk) begin
        if (!reset && dut.state != 3'd6) begin
            cycle_count <= cycle_count + 1;
        end
    end

    initial begin
	
		$dumpfile("prime_test.vcd"); // Name of the waveform file
        $dumpvars(0, prime_tb);      // Dump all variables in this module

        clk = 0;
        error_count = 0;

        $display("Starting Exhaustive Self-Checking Test");

        // --- Exhaustive Loop (Testing NumMax 2 to 1000) ---
        for (loop_i = 2; loop_i <= 1000; loop_i = loop_i + 1) begin
            
            // Calculating the Expected Result 
            expected_primes = 0;
            for (test_num = 2; test_num <= loop_i; test_num = test_num + 1) begin
                is_prime_ref = 1;
                for (div = 2; div * div <= test_num; div = div + 1) begin
                    if (test_num % div == 0) is_prime_ref = 0;
                end
                if (is_prime_ref) expected_primes = expected_primes + 1;
            end

            reset = 1;
            NumMax = loop_i;
            cycle_count = 0;
            #20 reset = 0;

            // 
            wait(dut.state == 3'd6); 
            #10;

            // Comparison Logic, checking if expected result is the same as obtained result
            if (NumberofPrimesFound !== expected_primes) begin
                $display("[ERROR] NumMax: %0d | Hardware: %0d | Expected: %0d", 
                         NumMax, NumberofPrimesFound, expected_primes);
                error_count = error_count + 1;
            end else begin
                $display("[PASS]  NumMax: %0d | Primes: %0d | Cycles: %0d", 
                         NumMax, NumberofPrimesFound, cycle_count);
            end
        end

        if (error_count == 0)
            $display("TEST RESULT: ALL %0d TEST CASES PASSED!", loop_i - 2);
        else
            $display("TEST RESULT: FAILED with %0d errors.", error_count);
        $finish;
    end

endmodule
