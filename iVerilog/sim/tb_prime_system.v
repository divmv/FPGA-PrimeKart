`timescale 1ns / 1ps

module tb_prime_system;

    // -------------------------------------------------------------------------
    // Signals
    // -------------------------------------------------------------------------
    reg        clk;
    reg        rst_n;
    reg  [3:0] key_val;
    reg        key_pressed_pulse;
    reg        key_pressed_state;
    
    wire        sieve_start;
    wire [31:0] sieve_target;
    wire        prime_valid;
    wire [31:0] prime_value;
    wire        prime_done;
    
    wire [15:0] LED;
    wire [31:0] elapsed_time_ms;

    // Variables
    integer i, run;
    integer target_min, target_max, target_time, target_cand;
    integer expected_status;
    integer errors_found;
    
    integer mode_a_count;
    integer mode_b_count;

    // -------------------------------------------------------------------------
    // DUT Instantiations
    // -------------------------------------------------------------------------
    mode_controller DUT_CTRL (
        .clk(clk),
        .rst_n(rst_n),
        .key_val(key_val),
        .key_pressed_pulse(key_pressed_pulse),
        .key_pressed_state(key_pressed_state),
        .sieve_start(sieve_start),
        .sieve_target(sieve_target),
        .prime_valid(prime_valid),
        .prime_value(prime_value),
        .prime_done(prime_done),
        .LED(LED),
        .elapsed_time_ms(elapsed_time_ms)
    );

    prime_top DUT_PRIME (
        .clk(clk),
        .rst_n(rst_n),
        .start(sieve_start),
        .target_max(sieve_target),
        .prime_valid(prime_valid),
        .prime_value(prime_value),
        .done(prime_done)
    );

    // Clock Logic
    initial begin
        clk = 0;
        forever #5 clk = ~clk; 
    end

    // Silent Prime Tally
    always @(posedge clk) begin
        if (prime_valid) begin
            // STATE_RUN_A = 4'd8, STATE_RUN_B = 4'd9
            if (DUT_CTRL.sys_state == 4'd8) begin 
                if (prime_value >= DUT_CTRL.range_min && prime_value <= DUT_CTRL.sieve_target) begin
                    mode_a_count = mode_a_count + 1;
                end
            end else if (DUT_CTRL.sys_state == 4'd9) begin 
                mode_b_count = mode_b_count + 1;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Helper Tasks
    // -------------------------------------------------------------------------
    
    // Behavioral check to verify hardware results
    function automatic integer check_prime_beh(input integer n);
        integer j;
        begin
            if (n <= 1) check_prime_beh = 0;
            else if (n == 2) check_prime_beh = 1;
            else if (n % 2 == 0) check_prime_beh = 0;
            else begin
                check_prime_beh = 1;
                for (j = 3; j * j <= n; j = j + 2) begin
                    if (n % j == 0) check_prime_beh = 0;
                end
            end
        end
    endfunction

    task press_key(input [3:0] key);
        begin
            @(posedge clk);
            key_val = key;
            key_pressed_state = 1'b1;
            key_pressed_pulse = 1'b1;
            @(posedge clk);
            key_pressed_pulse = 1'b0; 
            repeat(5) @(posedge clk); 
            key_pressed_state = 1'b0;
            repeat(20) @(posedge clk); 
        end
    endtask

    // Fixed enter_number to handle larger values via decimal digits
    task enter_number(input integer num);
        integer temp;
        begin
            temp = num;
            if (temp >= 10000) press_key((temp / 10000) % 10);
            if (temp >= 1000)  press_key((temp / 1000) % 10);
            if (temp >= 100)   press_key((temp / 100) % 10);
            if (temp >= 10)    press_key((temp / 10) % 10);
            press_key(temp % 10);
            press_key(4'hE); // Final Enter
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        rst_n = 0;
        key_val = 0;
        key_pressed_pulse = 0;
        key_pressed_state = 0;
        errors_found = 0;

        #100; rst_n = 1; #100;

        // --- MODE A: RANGE TESTS (Includes Boundary Cross) ---
        for (run = 0; run < 3; run = run + 1) begin
            case(run)
                0: begin target_min = 1000;  target_max = 3000;  end
                1: begin target_min = 3560;  target_max = 4158;  end
                2: begin target_min = 4980; target_max = 7500; end 
            endcase
            
            mode_a_count = 0;
            $display("\n--- MODE A [Run %0d]: Primes between %0d and %0d ---", run+1, target_min, target_max);
            
            press_key(4'hA);          
            enter_number(target_min);   
            enter_number(target_max);   
            
            wait(DUT_CTRL.sys_state == 4'd15); 
            @(posedge clk); // FIX: Wait for states to settle
            
            $display("   --> [RESULT] Found %0d primes.", mode_a_count);
            press_key(4'hF); // Reset
            #200;
        end

        // --- MODE B: TIMED SEARCH ---
        for (run = 0; run < 2; run = run + 1) begin
            target_time = (run == 0) ? 5 : 10;
            mode_b_count = 0;
            $display("\n--- MODE B [Run %0d]: Find primes for %0d ms ---", run+1, target_time);
            
            press_key(4'hB);         
            enter_number(target_time); 
            
            wait(DUT_CTRL.sys_state == 4'd15); 
            @(posedge clk); // FIX: Wait for states to settle
            
            $display("   --> [RESULT] Calculated %0d primes in %0d ms.", mode_b_count, elapsed_time_ms);
            press_key(4'hF);
            #200;
        end

        // --- MODE C: SPECIFIC PRIMALITY CHECKS (TARGETING THE BUG) ---
        for (run = 0; run < 4; run = run + 1) begin
            case(run)
                0: target_cand = 190345; // Prime < 4096
                1: target_cand = 39914; // Prime > 4096 
                2: target_cand = 1284; // Large Prime
                3: target_cand = 314159; // Composite (89*89)
            endcase
            
            expected_status = check_prime_beh(target_cand);
            $display("\n--- MODE C [Run %0d]: Is %0d prime? ---", run+1, target_cand);
            
            press_key(4'hC);         
            enter_number(target_cand); 
            
            wait(DUT_CTRL.sys_state == 4'd15); 
            
            // THE FIX: Allow combinational LED logic to update before checking!
            @(posedge clk); 
            
            // LED[15] is the is_prime_result bit
            if (LED[15] !== expected_status) begin
                $display("ERROR: [FAIL] Mismatch for %0d! Expected %0d, Got %0d", target_cand, expected_status, LED[15]);
                errors_found = errors_found + 1;
            end else begin
                $display("[PASS] Correctly identified %0d as %s.", target_cand, (LED[15] ? "PRIME" : "NOT PRIME"));
            end
            
            press_key(4'hF);
            #200;
        end

        $display("\n=======================================================");
        if (errors_found == 0) $display(" ALL TESTS PASSED SUCCESSFULLY! PROJECT COMPLETE!");
        else                   $display(" TESTS FAILED! Total errors: %0d", errors_found);
        $display("=======================================================\n");
        $finish;
    end

endmodule