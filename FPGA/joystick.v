`timescale 1ns / 1ps

/**
 * Module: joystick
 * -------------------
 * This module implements an SPI Master to communicate with the PmodJSTK.
 * It sends a 5-byte command sequence and receives 5 bytes back containing
 * X/Y axis data and button statuses.
 */
module joystick (
    input  wire        clk,      // System Clock
    input  wire        rst_n,    // Active-low Reset
    input  wire        miso,     // Master In Slave Out (Data from Joystick)
    output logic       sclk,     // SPI Clock
    output logic       mosi,     // Master Out Slave In (Data to Joystick)
    output logic       cs,       // Chip Select (Active Low)
    output logic [9:0] jstk_x,   // Processed X-axis
    output logic [9:0] jstk_y,   // Processed Y-axis
    output logic [2:0] buttons,  // Processed Buttons
    output logic       done      // Pulse indicating transaction complete
);

    /**
     * Top of FSM Definition
     * Defined as a typed enum for better readability during simulation.
     */
    typedef enum logic [2:0] {
        IDLE        = 3'd0, // Waiting between samples
        CS_LOW_WAIT = 3'd1, // CS pulled low, waiting for hardware wake-up
        SEND_BIT_0  = 3'd2, // SCLK falling edge: Setup MOSI
        SEND_BIT_1  = 3'd3, // SCLK rising edge: Sample MISO
        BYTE_DELAY  = 3'd4, // Required inter-byte silence
        CS_END_WAIT = 3'd5, // Hold time after last bit
        DONE_PULSE  = 3'd6  // Update output registers
    } state_t;

    // --- Sequential Registers ---
    state_t      state_ff;
    logic [6:0]  clk_div_ff;     // 100MHz -> 1MHz Divider
    logic [15:0] delay_cnt_ff;   // General timer for SPI constraints
    logic [2:0]  byte_cnt_ff;    // Tracking bytes 0 through 4
    logic [2:0]  bit_cnt_ff;     // Tracking bits 0 through 7
    logic [39:0] shift_out_ff;   // Buffer for outgoing data
    logic [39:0] shift_in_ff;    // Buffer for incoming data

    // --- Next State Logic Signals ---
    state_t      state_nxt;
    logic [6:0]  clk_div_nxt;
    logic [15:0] delay_cnt_nxt;
    logic [2:0]  byte_cnt_nxt;
    logic [2:0]  bit_cnt_nxt;
    logic [39:0] shift_out_nxt;
    logic [39:0] shift_in_nxt;
    logic        tick_1us;

    // Tick generation: Provides the "Clock Enable" pulse to synchronize logic to 1MHz
    assign tick_1us = (clk_div_ff == 7'd99);

    /**
     * Top of Combinational Logic
     * Calculates SPI transitions and FSM movement.
     */
    always_comb begin
        // Defaults to avoid latches and keep clock ungated
        state_nxt      = state_ff;
        delay_cnt_nxt  = delay_cnt_ff;
        byte_cnt_nxt   = byte_cnt_ff;
        bit_cnt_nxt    = bit_cnt_ff;
        shift_out_nxt  = shift_out_ff;
        shift_in_nxt   = shift_in_ff;
        
        // Timer always increments independently
        clk_div_nxt = tick_1us ? 7'd0 : clk_div_ff + 7'd1;

        // Default SPI Line States
        cs   = 1'b1;
        sclk = 1'b0;
        mosi = 1'b0;
        done = 1'b0;

        /**
         * Major Case: SPI State Transitions
         * Only triggers on the 1us tick to maintain SPI timing.
         */
        if (tick_1us) begin
            case (state_ff)
                IDLE: begin
                    byte_cnt_nxt = 3'd0;
                    bit_cnt_nxt  = 3'd0;
                    // Wait ~2ms between samples to avoid flooding the Pmod
                    if (delay_cnt_ff == 16'd2000) begin
                        delay_cnt_nxt = 16'd0;
                        state_nxt     = CS_LOW_WAIT;
                        shift_out_nxt = 40'h84_00_00_FF_00; // Standard JSTK command
                    end else begin
                        delay_cnt_nxt = delay_cnt_ff + 16'd1;
                    end
                end

                CS_LOW_WAIT: begin
                    // 20us delay after CS low before clock starts
                    if (delay_cnt_ff == 16'd20) begin
                        delay_cnt_nxt = 16'd0;
                        state_nxt     = SEND_BIT_0;
                    end else begin
                        delay_cnt_nxt = delay_cnt_ff + 16'd1;
                    end
                end

                SEND_BIT_0: state_nxt = SEND_BIT_1; // SCLK goes high in next phase

                SEND_BIT_1: begin
                    // Shift in data from Joystick on the rising edge
                    shift_in_nxt  = {shift_in_ff[38:0], miso};
                    shift_out_nxt = {shift_out_ff[38:0], 1'b0};
                    
                    // Bit/Byte counter logic
                    if (bit_cnt_ff == 3'd7) begin
                        bit_cnt_nxt = 3'd0;
                        if (byte_cnt_ff == 3'd4) state_nxt = CS_END_WAIT;
                        else begin
                            byte_cnt_nxt = byte_cnt_ff + 3'd1;
                            state_nxt    = BYTE_DELAY;
                        end
                    end else begin
                        bit_cnt_nxt = bit_cnt_ff + 3'd1;
                        state_nxt   = SEND_BIT_0;
                    end
                end

                BYTE_DELAY: begin
                    // 15us silence between each 8-bit transfer
                    if (delay_cnt_ff == 16'd15) begin
                        delay_cnt_nxt = 16'd0;
                        state_nxt     = SEND_BIT_0;
                    end else begin
                        delay_cnt_nxt = delay_cnt_ff + 16'd1;
                    end
                end

                CS_END_WAIT: begin
                    if (delay_cnt_ff == 16'd5) begin
                        delay_cnt_nxt = 16'd0;
                        state_nxt     = DONE_PULSE;
                    end else begin
                        delay_cnt_nxt = delay_cnt_ff + 16'd1;
                    end
                end

                DONE_PULSE: state_nxt = IDLE;
                default:    state_nxt = IDLE;
            endcase
        end

        /**
         * Physical Signal Mapping
         * Logic to drive the pins based on the current state register.
         */
        if (state_ff != IDLE && state_ff != DONE_PULSE) cs = 1'b0;
        if (state_ff == SEND_BIT_1) sclk = 1'b1;
        if (state_ff == SEND_BIT_0 || state_ff == SEND_BIT_1) mosi = shift_out_ff[39];
        if (state_ff == DONE_PULSE) done = 1'b1;
    end

    /**
     * Sequential Block: Register Updates
     * Synchronous to the 100MHz clock. Logic is strictly separated.
     */
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset to default values
            state_ff      <= IDLE;
            clk_div_ff    <= 7'd0;
            delay_cnt_ff  <= 16'd0;
            byte_cnt_ff   <= 3'd0;
            bit_cnt_ff    <= 3'd0;
            shift_out_ff  <= 40'h84_00_00_FF_00;
            shift_in_ff   <= 40'd0;
            jstk_x        <= 10'd512;
            jstk_y        <= 10'd512;
            buttons       <= 3'd0;
        end else begin
            state_ff      <= state_nxt;
            clk_div_ff    <= clk_div_nxt;
            delay_cnt_ff  <= delay_cnt_nxt;
            byte_cnt_ff   <= byte_cnt_nxt;
            bit_cnt_ff    <= bit_cnt_nxt;
            shift_out_ff  <= shift_out_nxt;
            shift_in_ff   <= shift_in_nxt;

            /**
             * Data Parsing
             * Executed only at the very end of a 5-byte transaction.
             */
            if (tick_1us && state_ff == DONE_PULSE) begin
                jstk_x  <= {shift_in_nxt[25:24], shift_in_nxt[39:32]};
                jstk_y  <= {shift_in_nxt[9:8],   shift_in_nxt[23:16]};
                buttons <= shift_in_nxt[2:0];
            end
        end
    end

endmodule
