`timescale 1ns / 1ps

module tb_keypad;

    // Inputs
    reg clk;
    reg rst_n;
    reg [3:0] col;

    // Outputs
    wire [3:0] row;
    wire [3:0] key_val;
    wire key_valid;

    // Instantiate the Unit Under Test (UUT)
    keypad uut (
        .clk(clk), 
        .rst_n(rst_n), 
        .col(col), 
        .row(row), 
        .key_val(key_val), 
        .key_valid(key_valid)
    );

    // Clock generation (50MHz)
    always #10 clk = ~clk;

    // Simulation variables
    reg [1:0] sim_press_row;
    reg [1:0] sim_press_col;
    reg is_pressed;
    
    // Counters for self-checking
    integer pass_count;
    integer fail_count;

    // -----------------------------------------------------------------
    // Physical keypad simulation
    // -----------------------------------------------------------------
    always @(*) begin
        col = 4'b1111; // Default: all columns pulled high via pull-ups
        if (is_pressed) begin
            // If the row being driven low by the scanner matches our pressed row,
            // pull the corresponding column low.
            if (~row[sim_press_row]) 
                col[sim_press_col] = 1'b0;
        end
    end

    // -----------------------------------------------------------------
    // Helper Function: Get Expected Key Value
    // -----------------------------------------------------------------
    function [3:0] get_expected_key(input [1:0] r, input [1:0] c);
        begin
            case (r)
                2'd0: case (c) 2'd0: get_expected_key = 4'h1; 2'd1: get_expected_key = 4'h2; 2'd2: get_expected_key = 4'h3; 2'd3: get_expected_key = 4'hA; endcase
                2'd1: case (c) 2'd0: get_expected_key = 4'h4; 2'd1: get_expected_key = 4'h5; 2'd2: get_expected_key = 4'h6; 2'd3: get_expected_key = 4'hB; endcase
                2'd2: case (c) 2'd0: get_expected_key = 4'h7; 2'd1: get_expected_key = 4'h8; 2'd2: get_expected_key = 4'h9; 2'd3: get_expected_key = 4'hC; endcase
                2'd3: case (c) 2'd0: get_expected_key = 4'hE; 2'd1: get_expected_key = 4'h0; 2'd2: get_expected_key = 4'hF; 2'd3: get_expected_key = 4'hD; endcase
            endcase
        end
    endfunction

    // -----------------------------------------------------------------
    // Task: Press a button and verify the UUT output
    // -----------------------------------------------------------------
    task press_and_check(input [1:0] r, input [1:0] c);
        reg [3:0] expected_val;
        begin
            expected_val = get_expected_key(r, c);
            $display("Time=%0t | Pressing Row %0d, Col %0d (Expected: %0h)", $time, r, c, expected_val);
            
            // Apply the physical button press
            sim_press_row = r;
            sim_press_col = c;
            is_pressed = 1;

            // Wait for the scanner to detect the press and assert key_valid
            @(posedge key_valid);
            
            // Self-checking logic
            if (key_val === expected_val) begin
                $display("  -> PASS: Detected %0h", key_val);
                pass_count = pass_count + 1;
            end else begin
                $display("  -> FAIL: Detected %0h, Expected %0h", key_val, expected_val);
                fail_count = fail_count + 1;
            end

            // Hold the button for a random time (between 1ms and 5ms) to test stability
            #($urandom_range(1000000, 5000000));
            
            // Release the button
            is_pressed = 0;
            
            wait(key_valid == 1'b0);
            
            // Wait long enough for a full scan cycle (4 states * 1ms = 4ms) 
            // to guarantee the scanner registers the release across all rows
            #5000000;
            
            // Wait a random idle time before the next press
            #($urandom_range(500000, 2000000));
        end
    endtask

    // -----------------------------------------------------------------
    // Main Test Sequence
    // -----------------------------------------------------------------
    integer i;
    reg [1:0] rand_r, rand_c;

    initial begin
        // Initialization
        clk = 0;
        rst_n = 0;
        is_pressed = 0;
        sim_press_row = 0;
        sim_press_col = 0;
        pass_count = 0;
        fail_count = 0;

        // Reset sequence
        #100;
        rst_n = 1;
        #1000;

        $display("===============================================");
        $display("--- Starting Random Self-Checking Testbench ---");
        $display("===============================================");

        // Run 20 randomized tests
        for (i = 0; i < 20; i = i + 1) begin
            rand_r = $urandom_range(0, 3);
            rand_c = $urandom_range(0, 3);
            press_and_check(rand_r, rand_c);
        end

        // Print final summary report
        $display("===============================================");
        $display("--- Simulation Complete ---");
        $display("Total Passes: %0d", pass_count);
        $display("Total Fails:  %0d", fail_count);
        
        if (fail_count == 0)
            $display("RESULT: ALL TESTS PASSED!");
        else
            $display("RESULT: SOME TESTS FAILED.");
        $display("===============================================");
            
        $stop;
    end

endmodule