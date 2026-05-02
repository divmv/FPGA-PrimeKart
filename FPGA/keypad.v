`timescale 1ns / 1ps

/**
 * Module: keypad
 * -------------------
 * This module interface with a 4x4 matrix keypad. It operates by sequentially
 * pulling one row low at a time and reading the column inputs. If a button
 * is pressed, a circuit is completed, pulling a specific column bit to 0.
 */
module keypad (
    input  wire        clk,        // 100MHz System Clock
    input  wire        rst_n,      // Active-low asynchronous reset
    input  wire  [3:0] col,        // Columns (Inputs from Pmod)
    output logic [3:0] row,        // Rows (Outputs to Pmod)
    output logic [3:0] key_val,    // Hex value of the key pressed
    output logic       key_valid   // Pulsed high when a full scan identifies a key
);

    // --- Internal Register Definitions ---
    // All flip-flops use the _ff suffix per naming conventions.
    logic [19:0] scan_timer_ff;    // Counter to slow down scanning for hardware stability
    logic [1:0]  scan_state_ff;    // Current row being targeted (0-3)
    logic        key_found_ff;     // Internal flag: was any key found in this scan cycle?
    logic [3:0]  key_val_ff;       // Buffer for the identified hex value
    logic        key_valid_ff;     // Output register for validity

    // --- Combinational Signals ---
    logic [19:0] scan_timer_nxt;
    logic [1:0]  scan_state_nxt;
    logic        key_found_nxt;
    logic [3:0]  key_val_nxt;
    logic        key_valid_nxt;
    logic        scan_tick;

    /**
     * Timing Logic
     * Generates a 1ms tick from the 100MHz clock. 
     * This ensures the scanning doesn't happen too fast for the hardware pins.
     */
    assign scan_tick = (scan_timer_ff == 20'd0);

    /**
     * Combinational Logic Block
     * Defines the "Next State" logic for all registers and decodes the keypad matrix.
     */
    always_comb begin
        // --- Default Assignments ---
        // These ensure registers hold their value if no condition is met (Mux-to-self)
        scan_state_nxt = scan_state_ff;
        key_found_nxt  = key_found_ff;
        key_val_nxt    = key_val_ff;
        key_valid_nxt  = key_valid_ff;
        
        // Timer always decrements until it hits zero (tick)
        scan_timer_nxt = scan_tick ? 20'd100_000 : scan_timer_ff - 20'd1;

        /**
         * Top of Major Scanning FSM
         * Logic executes only on the 1ms tick to avoid high-frequency switching.
         */
        if (scan_tick) begin
            scan_state_nxt = scan_state_ff + 2'd1;
            
            // If we have just finished Row 3 (state 11), update the output status
            if (scan_state_ff == 2'b11) begin
                key_valid_nxt = key_found_ff;
                key_found_nxt = 1'b0; // Reset flag for the next 4-row scan
            end
        end

        /**
         * Top of Row Driving Logic
         * Determines which row wire to pull to Ground (Logic 0).
         */
        case (scan_state_ff)
            2'b00: row = 4'b1110; // Row 0 Active
            2'b01: row = 4'b1101; // Row 1 Active
            2'b10: row = 4'b1011; // Row 2 Active
            2'b11: row = 4'b0111; // Row 3 Active
            default: row = 4'b1111;
        endcase

        /**
         * Top of Key Decoding Logic
         * If 'col' is not all 1s, a button is being held down.
         */
        if (col != 4'b1111) begin
            key_found_nxt = 1'b1; // Mark that we found a press during this cycle

            // Identify the exact intersection of the active Row and active Column
            case (row)
                4'b1110: begin // Row 0 decoding
                    if (!col[0])      key_val_nxt = 4'h1;
                    else if (!col[1]) key_val_nxt = 4'h2;
                    else if (!col[2]) key_val_nxt = 4'h3;
                    else if (!col[3]) key_val_nxt = 4'hA;
                end
                4'b1101: begin // Row 1 decoding
                    if (!col[0])      key_val_nxt = 4'h4;
                    else if (!col[1]) key_val_nxt = 4'h5;
                    else if (!col[2]) key_val_nxt = 4'h6;
                    else if (!col[3]) key_val_nxt = 4'hB;
                end
                4'b1011: begin // Row 2 decoding
                    if (!col[0])      key_val_nxt = 4'h7;
                    else if (!col[1]) key_val_nxt = 4'h8;
                    else if (!col[2]) key_val_nxt = 4'h9;
                    else if (!col[3]) key_val_nxt = 4'hC;
                end
                4'b0111: begin // Row 3 decoding
                    if (!col[0])      key_val_nxt = 4'h0;
                    else if (!col[1]) key_val_nxt = 4'hF;
                    else if (!col[2]) key_val_nxt = 4'hE;
                    else if (!col[3]) key_val_nxt = 4'hD;
                end
                default: key_val_nxt = key_val_ff;
            endcase
        end
        
        // Final Output mapping from Internal Registers
        key_val   = key_val_ff;
        key_valid = key_valid_ff;
    end

    /**
     * Sequential Block: Flip-Flop Updates
     * Strictly follows "No gated clocks" - CLK is connected directly to the FF.
     */
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // All FFs must have a reset value per standards
            scan_timer_ff <= 20'd100_000;
            scan_state_ff <= 2'b00;
            key_found_ff  <= 1'b0;
            key_val_ff    <= 4'h0;
            key_valid_ff  <= 1'b0;
        end else begin
            // Synchronous update of the next-state logic
            scan_timer_ff <= scan_timer_nxt;
            scan_state_ff <= scan_state_nxt;
            key_found_ff  <= key_found_nxt;
            key_val_ff    <= key_val_nxt;
            key_valid_ff  <= key_valid_nxt;
        end
    end

endmodule
