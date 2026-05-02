`timescale 1ns / 1ps

/**
 * Module: prime_top
 * Description: Top-level wrapper for the Prime Sieve system.
 * Connects the Memory Manager, the Boot Sieve, and the Segmented Sieve.
 * This module coordinates the transition between initial sieving and segmented sieving.
 */
module prime_top (
    input  wire        clk,
    input  wire        rst_n,      // Active-low reset
    input  wire        start,      // Pulse to begin calculation
    input  wire [31:0] target_max, // Final number to sieve to

    output logic       prime_valid, // Asserted when a found prime is reported
    output logic [31:0] prime_value, // The reported prime value
    output logic       done         // Asserted when all sieving is finished
);

    // --- Internal Signal Interconnects ---
    logic        boot_done;
    logic [31:0] lut_count;
    
    // Boot Sieve Interfaces
    logic        boot_scratch_we;
    logic [31:0] boot_scratch_addr;
    logic        boot_scratch_din;
    logic        boot_scratch_dout;
    logic        boot_lut_we;
    logic [31:0] boot_lut_addr;
    logic [31:0] boot_lut_din;
    logic        boot_offset_we;
    logic [31:0] boot_offset_addr;
    logic [31:0] boot_offset_din;

    // Segmented Sieve Interfaces
    logic        seg_bram_we;
    logic [31:0] seg_bram_addr;
    logic [31:0] seg_bram_din;
    logic [31:0] seg_bram_dout;
    logic [31:0] seg_lut_raddr;
    logic [31:0] seg_lut_dout;
    logic        seg_offset_we;
    logic [31:0] seg_offset_addr;
    logic [31:0] seg_offset_din;
    logic [31:0] seg_offset_raddr;
    logic [31:0] seg_offset_dout;

    // Valid/Value Internal Lines
    logic        boot_prime_valid;
    logic [31:0] boot_prime_value;
    logic        seg_prime_valid;
    logic [31:0] seg_prime_value;

    /**
     * Memory Manager Instance
     * Centralized BRAM storage for all sieve phases.
     */
    memory_manager mem_inst (
        .clk               (clk),
        .rst_n             (rst_n),
        .boot_done         (boot_done),
        .boot_scratch_we   (boot_scratch_we),
        .boot_scratch_addr (boot_scratch_addr),
        .boot_scratch_din  (boot_scratch_din),
        .boot_scratch_dout (boot_scratch_dout),
        .boot_lut_we       (boot_lut_we),
        .boot_lut_addr     (boot_lut_addr),
        .boot_lut_din      (boot_lut_din),
        .boot_offset_we    (boot_offset_we),
        .boot_offset_addr  (boot_offset_addr),
        .boot_offset_din   (boot_offset_din),
        .seg_bram_we       (seg_bram_we),
        .seg_bram_addr     (seg_bram_addr),
        .seg_bram_din      (seg_bram_din),
        .seg_bram_dout     (seg_bram_dout),
        .seg_lut_raddr     (seg_lut_raddr),
        .seg_lut_dout      (seg_lut_dout),
        .seg_offset_we     (seg_offset_we),
        .seg_offset_addr   (seg_offset_addr),
        .seg_offset_din    (seg_offset_din),
        .seg_offset_raddr  (seg_offset_raddr),
        .seg_offset_dout   (seg_offset_dout)
    );

    /**
     * Boot Sieve Instance
     * Finds base primes up to BOOT_MAX to populate the LUT for later segmentation.
     */
    prime prime_inst (
        .clk             (clk),
        .rst_n           (rst_n),
        .start           (start),            
        .target_max      (target_max),
        .scratch_we      (boot_scratch_we),
        .scratch_addr    (boot_scratch_addr),
        .scratch_din     (boot_scratch_din),
        .scratch_dout    (boot_scratch_dout),
        .lut_we          (boot_lut_we),
        .lut_addr        (boot_lut_addr),
        .lut_din         (boot_lut_din),
        .offset_we       (boot_offset_we),
        .offset_addr     (boot_offset_addr),
        .offset_din      (boot_offset_din),
        .prime_valid     (boot_prime_valid),  
        .prime_value     (boot_prime_value),          
        .final_lut_count (lut_count),
        .boot_done       (boot_done)
    );

    /**
     * Segmented Sieve Instance
     * Efficiently finds primes between BOOT_MAX and target_max.
     */
    prime_segmented seg_inst (
        .clk               (clk),
        .rst_n             (rst_n),
        .start             (start),           
        .target_max        (target_max),
        .boot_done         (boot_done),
        .lut_count_in_wire (lut_count),
        .bram_we           (seg_bram_we),
        .bram_addr         (seg_bram_addr),
        .bram_din          (seg_bram_din),
        .bram_dout         (seg_bram_dout),
        .lut_raddr         (seg_lut_raddr),
        .lut_dout          (seg_lut_dout),
        .offset_we         (seg_offset_we),
        .offset_addr       (seg_offset_addr),
        .offset_din        (seg_offset_din),
        .offset_raddr      (seg_offset_raddr),
        .offset_dout       (seg_offset_dout),
        .prime_valid       (seg_prime_valid), 
        .prime_value       (seg_prime_value),
        .done              (done)
    );

    /**
     * Combinational Output Logic
     * Splicing logic to merge output streams from both sieves.
     * Prevents double counting and enforces the target boundary.
     */
    always_comb begin
        // Segmented sieve results are only valid if they are beyond the boot threshold
        logic seg_is_new;
        seg_is_new = seg_prime_valid && (seg_prime_value > 32'd1000) && (seg_prime_value <= target_max);

        // Priority mux: Report boot primes first, then segmented primes
        prime_valid = boot_prime_valid || seg_is_new;
        prime_value = boot_prime_valid ? boot_prime_value : seg_prime_value;
    end

endmodule
