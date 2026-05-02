`timescale 1ns / 1ps

/**
 * Module: prime
 * Description: Implements the Sieve of Eratosthenes to find prime numbers up to BOOT_MAX.
 * This module manages two external BRAMs: a 'scratchpad' for marking composite numbers
 * and a 'LUT' for storing the discovered prime values and their squares.
 */
module prime (
    input  wire        clk,             // 100MHz System Clock
    input  wire        rst_n,           // Active-low asynchronous reset
    input  wire        start,           // Pulse to begin the prime search
    input  wire [31:0] target_max,      // Upper limit for valid prime reporting
    
    // Scratchpad BRAM Interface (1-bit wide: 0=Prime candidate, 1=Composite)
    output logic        scratch_we,     // Write enable for scratchpad
    output logic [31:0] scratch_addr,   // Address to read/write in scratchpad
    output logic        scratch_din,    // Data to write (always 1'b1 when marking)
    input  wire         scratch_dout,   // Data read (composite flag)
    
    // LUT BRAM Interface (32-bit wide: Stores the actual prime numbers)
    output logic        lut_we,         // Write enable for Prime LUT
    output logic [31:0] lut_addr,       // Index of the prime found
    output logic [31:0] lut_din,        // The prime value
    
    // Offset BRAM Interface (32-bit wide: Stores prime^2 for quick indexing)
    output logic        offset_we,      
    output logic [31:0] offset_addr,    
    output logic [31:0] offset_din,     
    
    // System Status
    output logic        prime_valid,    // High for one cycle when a prime is found
    output logic [31:0] prime_value,    // The specific prime value found
    output logic [31:0] final_lut_count,// Total count of primes discovered
    output logic        boot_done       // High when the entire sieve process is complete
);

    /**
     * Finite State Machine Definitions
     */
    typedef enum logic [3:0] {
        IDLE         = 4'd0, // Wait for start signal
        CLEAR        = 4'd1, // Initialize scratchpad memory to 0
        FIND_NEXT    = 4'd2, // Perform P*P calculation via DSP
        CHECK_PRIME  = 4'd3, // Check if current 'p' is marked in scratchpad
        MARK_MULT    = 4'd4, // Iteratively mark p*2, p*3, etc., as composite
        COLLECT_REQ  = 4'd5, // Prepare to read scratchpad for final collection
        COLLECT_SAVE = 4'd6, // Store verified primes into the LUT
        DONE         = 4'd7  // Sieve finished
    } state_t;

    localparam BOOT_MAX = 1000;

    // Sequential Registers (Flip-Flops)
    state_t      state_ff;
    logic [31:0] p_ff;                 // Current prime candidate being evaluated
    logic [31:0] mult_ff;              // Current multiple of p being marked
    logic [31:0] clear_idx_ff;         // Counter for memory initialization
    logic [31:0] num_checked_ff;       // Counter for the final collection pass
    logic [31:0] num_primes_found_ff;  // Counter for how many primes are in LUT
    logic [31:0] sq_ff;                // Stores result of p*p

    // Combinational Next-State Logic
    state_t      state_nxt;
    logic [31:0] p_nxt;
    logic [31:0] mult_nxt;
    logic [31:0] clear_idx_nxt;
    logic [31:0] num_checked_nxt;
    logic [31:0] num_primes_found_nxt;
    logic [31:0] sq_nxt;

    /**
     * Sequential Block
     * Note: All FF items have a reset value. The clock is NOT gated.
     * Logic uses a "mux-to-self" structure via the _nxt signals.
     */
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state_ff            <= IDLE;
            p_ff                <= 32'd2;
            mult_ff             <= 32'd0;
            clear_idx_ff        <= 32'd0;
            num_checked_ff      <= 32'd2;
            num_primes_found_ff <= 32'd0;
            sq_ff               <= 32'd0;
        end else begin
            state_ff            <= state_nxt;
            p_ff                <= p_nxt;
            mult_ff             <= mult_nxt;
            clear_idx_ff        <= clear_idx_nxt;
            num_checked_ff      <= num_checked_nxt;
            num_primes_found_ff <= num_primes_found_nxt;
            sq_ff               <= sq_nxt;
        end
    end

    /**
     * Combinational Logic Block
     * Defines state transitions and generates memory control signals.
     */
    always_comb begin
        // Default register assignments (Maintain current value if no change)
        state_nxt            = state_ff;
        p_nxt                = p_ff;
        sq_nxt               = sq_ff;
        mult_nxt             = mult_ff;
        clear_idx_nxt        = clear_idx_ff;
        num_checked_nxt      = num_checked_ff;
        num_primes_found_nxt = num_primes_found_ff;

        // Default Control/Output Signals (Ensures zero-latency defaults)
        scratch_we      = 1'b0;
        scratch_din     = 1'b0;
        scratch_addr    = 32'd0;
        lut_we          = 1'b0;
        lut_addr        = 32'd0;
        lut_din         = 32'd0;
        offset_we       = 1'b0;
        offset_addr     = 32'd0;
        offset_din      = 32'd0;
        prime_valid     = 1'b0;
        prime_value     = 32'd0;
        boot_done       = 1'b0;
        final_lut_count = num_primes_found_ff;

        // Major State Machine Logic
        case (state_ff)
            
            // IDLE: Wait for user trigger to start calculation
            IDLE: begin
                if (start) begin
                    clear_idx_nxt = 32'd0;
                    state_nxt     = CLEAR;
                end
            end

            // CLEAR: Set all addresses in scratchpad to 0 (assume all are prime initially)
            CLEAR: begin
                scratch_we   = 1'b1;
                scratch_addr = clear_idx_ff;
                scratch_din  = 1'b0; 
                if (clear_idx_ff >= BOOT_MAX) begin
                    p_nxt     = 32'd2; // Start sieving at the first prime, 2
                    state_nxt = FIND_NEXT;
                end else begin
                    clear_idx_nxt = clear_idx_ff + 32'd1;
                end
            end

            // FIND_NEXT: Trigger the square calculation (used to start marking at p^2)
            FIND_NEXT: begin
                sq_nxt    = p_ff * p_ff; 
                state_nxt = CHECK_PRIME;
            end

            // CHECK_PRIME: Read scratchpad to see if 'p' has been marked by a previous prime
            CHECK_PRIME: begin
                scratch_addr = p_ff;
                // If p^2 is beyond our bounds, sieving is mathematically complete
                if (sq_ff > BOOT_MAX) begin
                    num_checked_nxt      = 32'd2;
                    num_primes_found_nxt = 32'd0;
                    state_nxt            = COLLECT_REQ;
                end 
                // If scratch_dout is 0, 'p' is prime. Start marking its multiples.
                else if (!scratch_dout) begin
                    mult_nxt  = sq_ff;
                    state_nxt = MARK_MULT;
                end 
                // Otherwise, 'p' is composite, skip to next number.
                else begin
                    p_nxt     = p_ff + 32'd1;
                    state_nxt = FIND_NEXT;
                end
            end

            // MARK_MULT: Sieve step - Mark all multiples of current prime 'p' as composite
            MARK_MULT: begin
                scratch_we   = 1'b1;
                scratch_din  = 1'b1; // Mark as composite
                scratch_addr = mult_ff;
                // Increment by 'p' to find the next multiple
                if ((mult_ff + p_ff) <= BOOT_MAX) begin
                    mult_nxt  = mult_ff + p_ff;
                end else begin
                    // Done marking multiples for this 'p'
                    p_nxt     = p_ff + 32'd1;
                    state_nxt = FIND_NEXT;
                end
            end

            // COLLECT_REQ: Final pass - Request data from scratchpad for all numbers
            COLLECT_REQ: begin
                scratch_addr = num_checked_ff;
                sq_nxt       = num_checked_ff * num_checked_ff;
                state_nxt    = COLLECT_SAVE;
            end

            // COLLECT_SAVE: If scratchpad confirms it's prime, save it to the LUT
            COLLECT_SAVE: begin
                scratch_addr = num_checked_ff;
                if (!scratch_dout) begin
                    // Write value to Prime LUT
                    lut_we       = 1'b1;
                    lut_addr     = num_primes_found_ff;
                    lut_din      = num_checked_ff;
                    
                    // Write square to Offset LUT
                    offset_we    = 1'b1;
                    offset_addr  = num_primes_found_ff;
                    offset_din   = sq_ff;

                    // Update system status
                    prime_value  = num_checked_ff;
                    prime_valid  = (num_checked_ff <= target_max);
                    num_primes_found_nxt = num_primes_found_ff + 32'd1;
                end
                
                // Check if we have checked every number in the range
                if (num_checked_ff >= BOOT_MAX) begin
                    state_nxt = DONE;
                end else begin
                    num_checked_nxt = num_checked_ff + 32'd1;
                    state_nxt       = COLLECT_REQ;
                end
            end

            // DONE: Signal process completion
            DONE: begin
                boot_done = 1'b1;
                if (!start) state_nxt = IDLE; // Return to IDLE only after start is released
            end
            
            default: state_nxt = IDLE;
        endcase
    end

endmodule
