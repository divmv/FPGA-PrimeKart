`timescale 1ns / 1ps

/**
 * Module: debouncer
 * This module filters mechanical button bounce by requiring a signal to 
 * remain low for a specific duration (20ms @ 100MHz) before transitioning.
 * It provides a stable state output and a single-cycle pulse output.
 */

module debouncer (
    // Standardizing on ANSI port declarations
    input  wire clk,
    input  wire reset,
    input  wire signal_in,
    output wire pulse_out,
    output wire state_out
);

    // Internal flip-flop signals use the _ff suffix 
    logic [20:0] release_timer_ff; 
    logic        pressed_state_ff;
    logic        pressed_state_prev_ff;

    // Combinational signals to calculate the next state
    logic [20:0] release_timer_nxt;
    logic        pressed_state_nxt;

    // Combinational Logic Block:
    // Separates logic calculations from the clock edge 
    always_comb begin
        // Mux inputs to hold prior values by default
        release_timer_nxt = release_timer_ff;
        pressed_state_nxt = pressed_state_ff;

        if (signal_in == 1'b1) begin
            // Reset the countdown timer whenever the signal is active
            release_timer_nxt = 21'd2_000_000; 
            pressed_state_nxt = 1'b1;
        end else if (release_timer_ff > 21'd0) begin
            // Decrement timer while signal is inactive but timer is running
            release_timer_nxt = release_timer_ff - 21'd1;
        end else begin
            // Final else to prevent unintended latches
            pressed_state_nxt = 1'b0;
        end
    end

    // Sequential Logic Block:
    // Dedicated strictly to non-blocking register updates 
    always_ff @(posedge clk or posedge reset) begin
        if (reset == 1'b1) begin
            // Ensure all registers have a reset value
            release_timer_ff      <= 21'd0;
            pressed_state_ff      <= 1'b0;
            pressed_state_prev_ff <= 1'b0;
        end else begin
            // Update registers with calculated next-state values
            release_timer_ff      <= release_timer_nxt;
            pressed_state_ff      <= pressed_state_nxt;
            // Captures previous state for edge detection
            pressed_state_prev_ff <= pressed_state_ff;
        end
    end

    // Combinational output assignments
    // Note: Hierarchical top-levels shouldn't have logic here, 
    // but this is standard for sub-modules.
    assign pulse_out = pressed_state_ff & ~pressed_state_prev_ff;
    assign state_out = pressed_state_ff;

endmodule
