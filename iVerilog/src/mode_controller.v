`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04.04.2026 17:32:21
// Design Name: 
// Module Name: mode_controller
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.02 - Added Global F Reset
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module mode_controller (
    input  wire        clk,
    input  wire        rst_n,
    
    // Keypad Interface
    input  wire [3:0]  key_val,
    input  wire        key_pressed_pulse,
    input  wire        key_pressed_state,
    
    // Sieve Interface
    output reg         sieve_start,
    output reg  [31:0] sieve_target,
    input  wire        prime_valid,
    input  wire [31:0] prime_value,
    input  wire        prime_done,
    
    // System Outputs
    output reg  [15:0] LED,
    output reg  [31:0] elapsed_time_ms,
    output reg  [31:0] range_min,
    
    // Exposed signals for VGA UI
    output wire [3:0]  sys_state_out,
    output wire [31:0] user_input_out,
    output wire [31:0] target_duration_out,
    output wire        is_prime_result_out,
    output reg  [31:0] prime_count
);

    // State Definitions
    localparam STATE_IDLE      = 4'd0,
               STATE_INPUT_A1  = 4'd1, // Min for Mode A
               STATE_INPUT_A2  = 4'd2, // Max for Mode A
               STATE_INPUT_B   = 4'd3, // Duration for Mode B
               STATE_INPUT_C   = 4'd4, // Candidate for Mode C
               STATE_RUN_A     = 4'd8,
               STATE_RUN_B     = 4'd9,
               STATE_RUN_C     = 4'd10,
               STATE_DONE      = 4'd15;

    reg [3:0]  sys_state;
    reg [31:0] user_input;
    reg        is_prime_result;
    reg [31:0] target_duration;

    // Assign internal registers to output ports for VGA
    assign sys_state_out = sys_state;
    assign user_input_out = user_input;
    assign target_duration_out = target_duration;
    assign is_prime_result_out = is_prime_result;

    // Timer Logic (Assuming 100MHz clock for 1ms ticks)
    reg [31:0] tick_count;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tick_count <= 0;
            elapsed_time_ms <= 0;
        end else if (sys_state == STATE_RUN_A || sys_state == STATE_RUN_B || sys_state == STATE_RUN_C) begin
            if (tick_count >= 100000) begin // 1ms at 100MHz
                tick_count <= 0;
                elapsed_time_ms <= elapsed_time_ms + 1;
            end else begin
                tick_count <= tick_count + 1;
            end
        end else if (sys_state == STATE_IDLE) begin
            tick_count <= 0;
            elapsed_time_ms <= 0;
        end
    end

    // Main State Machine & Prime Counter
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sys_state <= STATE_IDLE;
            user_input <= 0;
            sieve_start <= 0;
            sieve_target <= 0;
            range_min <= 0;
            is_prime_result <= 0;
            target_duration <= 0;
            prime_count <= 0;
            
        // --- GLOBAL ESCAPE HATCH ---
        // Pressing 'F' forces an immediate jump to IDLE, killing the sieve process
        end else if (key_pressed_pulse && key_val == 4'hF) begin
            sys_state <= STATE_IDLE;
            sieve_start <= 1'b0;
            
        end else begin
            case (sys_state)
                STATE_IDLE: begin
                    is_prime_result <= 0;
                    user_input <= 0;
                    sieve_start <= 0;     // Keep Sieve cleanly off
                    prime_count <= 0; 
                    range_min <= 0;       
                    sieve_target <= 0;    
                    target_duration <= 0; 
                    
                    if (key_pressed_pulse) begin
                        case (key_val)
                            4'hA: sys_state <= STATE_INPUT_A1;
                            4'hB: sys_state <= STATE_INPUT_B;
                            4'hC: sys_state <= STATE_INPUT_C;
                        endcase
                    end
                end

                // --- Input Handling ---
                STATE_INPUT_A1, STATE_INPUT_A2, STATE_INPUT_B, STATE_INPUT_C: begin
                    if (key_pressed_pulse) begin
                        if (key_val <= 4'd9) begin
                            user_input <= (user_input * 10) + key_val;
                        end else if (key_val == 4'hE) begin // Enter key
                            user_input <= 0; // Reset for next input
                            case (sys_state)
                                STATE_INPUT_A1: begin 
                                    range_min <= user_input; 
                                    sys_state <= STATE_INPUT_A2; 
                                end
                                STATE_INPUT_A2: begin 
                                    sieve_target <= user_input; 
                                    sys_state <= STATE_RUN_A; 
                                end
                                STATE_INPUT_B: begin 
                                    target_duration <= user_input; 
                                    sieve_target <= 32'hFFFFFFFF; // Run until time up
                                    sys_state <= STATE_RUN_B; 
                                end
                                STATE_INPUT_C: begin 
                                    sieve_target <= user_input; 
                                    sys_state <= STATE_RUN_C; 
                                end
                            endcase
                        end
                    end
                end

                // --- Execution Logic ---
                STATE_RUN_A: begin
                    sieve_start <= 1'b1;
                    
                    // Strictly count every valid prime that falls within our bounds
                    if (prime_valid && prime_value >= range_min && prime_value <= sieve_target) begin
                        prime_count <= prime_count + 1;
                    end

                    if (prime_done) begin
                        sieve_start <= 1'b0;
                        sys_state <= STATE_DONE;
                    end
                end

                STATE_RUN_B: begin
                    sieve_start <= 1'b1;
                    
                    if (prime_valid) begin
                        prime_count <= prime_count + 1;
                    end

                    if (elapsed_time_ms >= target_duration || prime_done) begin
                        sieve_start <= 1'b0;
                        sys_state <= STATE_DONE;
                    end
                end

                STATE_RUN_C: begin
                    sieve_start <= 1'b1;
                    
                    // Catch primality result if target is hit
                    if (prime_valid && (prime_value == sieve_target)) begin
                        is_prime_result <= 1'b1;
                    end
                    
                    if (prime_done) begin
                        sieve_start <= 1'b0;
                        sys_state <= STATE_DONE;
                    end
                end

                STATE_DONE: begin
                    // State is held here to display the final result.
                    // The global 'F' check at the top handles returning to IDLE.
                end
            endcase
        end
    end

    // LED Output Logic
    always @(*) begin
        LED = 16'd0;
        LED[3:0] = sys_state; // State visualization
        if (sys_state == STATE_DONE) begin
            LED[15] = is_prime_result; // Mode C result
            LED[14] = 1'b1;            // Ready for Reset flag
        end
    end

endmodule