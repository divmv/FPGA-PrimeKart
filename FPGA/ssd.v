`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04.04.2026 10:34:25
// Design Name: 
// Module Name: ssd
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

`timescale 1ns / 1ps

/**
 * Module: ssd
 * Description: Eight-digit Seven-Segment Display (SSD) Driver with Shift Register.
 * This module maintains a 32-bit value (8 hex digits). New values from the keypad
 * are shifted in from the right. A refresh timer multiplexes the 8 digits 
 * across the display hardware at a high frequency.
 */
module ssd (
    input  wire        clk,        // 100MHz System Clock
    input  wire        rst_n,      // Active-low asynchronous reset
    input  wire        shift_en,   // Clock Enable pulse (from debouncer) to shift in new data
    input  wire [3:0]  hex_in,     // 4-bit value to shift in (from keypad)
    output logic [6:0] seg,        // Cathodes (A-G, Active Low)
    output logic [7:0] an          // Anodes (Digit selection, Active Low)
);

    // --- Internal Registers ---
    logic [31:0] display_num_ff;     // Memory for 8 hex digits
    logic [19:0] refresh_counter_ff; // Timer for display multiplexing

    // --- Combinational Signals ---
    logic [31:0] display_num_nxt;
    logic [19:0] refresh_counter_nxt;
    logic [2:0]  digit_select;

    /**
     * Top of Shift Register Logic
     * Manages the "Memory" of what is currently shown on the display.
     * Uses shift_en as a synchronous clock enable.
     */
    always_comb begin
        // Default: Hold current display value
        display_num_nxt = display_num_ff;
        
        // Shift left by 4 bits and insert new hex value on the rightmost nibble
        if (shift_en) begin
            display_num_nxt = {display_num_ff[27:0], hex_in};
        end
    end

    /**
     * Top of Refresh Timer Logic
     * Continuously increments to create the multiplexing "sweep" effect.
     */
    always_comb begin
        refresh_counter_nxt = refresh_counter_ff + 20'd1;
        // Use the upper bits to select which of the 8 digits to illuminate
        digit_select        = refresh_counter_ff[19:17];
    end

    /**
     * Hex to 7-Segment Decoder Function
     * Encodes 4-bit Hex to 7-bit Cathode patterns.
     * Segments: GFEDCBA (Bit 6 to Bit 0)
     * Common Anode: 0 = LED ON, 1 = LED OFF.
     */
    function [6:0] seg_encode(input [3:0] val);
        case (val)
            4'h0: seg_encode = 7'b1000000; 
            4'h1: seg_encode = 7'b1111001;
            4'h2: seg_encode = 7'b0100100; 
            4'h3: seg_encode = 7'b0110000;
            4'h4: seg_encode = 7'b0011001; 
            4'h5: seg_encode = 7'b0010010;
            4'h6: seg_encode = 7'b0000010; 
            4'h7: seg_encode = 7'b1111000;
            4'h8: seg_encode = 7'b0000000; 
            4'h9: seg_encode = 7'b0010000; 
            4'hA: seg_encode = 7'b0001000; 
            4'hB: seg_encode = 7'b0000011;
            4'hC: seg_encode = 7'b1000110; 
            4'hD: seg_encode = 7'b0100001;
            4'hE: seg_encode = 7'b0000110; 
            4'hF: seg_encode = 7'b0001110;
            default: seg_encode = 7'b1111111; // Display OFF
        endcase
    endfunction

    /**
     * Top of Anode and Segment Multiplexing
     * Drives physical pins based on the current refresh state.
     */
    always_comb begin
        // Default Safety: Turn everything off
        an  = 8'hFF; 
        seg = 7'h7F;
        
        case (digit_select)
            3'd0: begin
                an  = 8'b11111110; // Rightmost Digit
                seg = seg_encode(display_num_ff[3:0]);
            end
            3'd1: begin
                an  = 8'b11111101;
                seg = seg_encode(display_num_ff[7:4]);
            end
            3'd2: begin
                an  = 8'b11111011;
                seg = seg_encode(display_num_ff[11:8]);
            end
            3'd3: begin
                an  = 8'b11110111;
                seg = seg_encode(display_num_ff[15:12]);
            end
            3'd4: begin
                an  = 8'b11101111;
                seg = seg_encode(display_num_ff[19:16]);
            end
            3'd5: begin
                an  = 8'b11011111;
                seg = seg_encode(display_num_ff[23:20]);
            end
            3'd6: begin
                an  = 8'b10111111;
                seg = seg_encode(display_num_ff[27:24]);
            end
            3'd7: begin
                an  = 8'b01111111; // Leftmost Digit
                seg = seg_encode(display_num_ff[31:28]);
            end
            default: begin
                an  = 8'hFF;
                seg = 7'h7F;
            end
        endcase
    end

    /**
     * Sequential Block: Flip-Flop Updates
     * CLOCK IS NOT GATED: All registers update on every posedge clk.
     */
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset to clean state (Display zeroes)
            display_num_ff     <= 32'h0000_0000;
            refresh_counter_ff <= 20'd0;
        end else begin
            // Synchronous updates
            display_num_ff     <= display_num_nxt;
            refresh_counter_ff <= refresh_counter_nxt;
        end
    end

endmodule
