`timescale 1ns / 1ps

/**
 * Module: memory_manager
 * Description: Centralized memory controller for the Prime Sieve system.
 * Manages four distinct memory regions (BRAMs):
 * 1. Boot Scratchpad (1-bit)
 * 2. Window Segment BRAM (32-bit)
 * 3. Base Prime LUT (32-bit)
 * 4. Prime Offsets (32-bit)
 */
module memory_manager (
    input  wire        clk,
    input  wire        rst_n,             // Active-low reset
    input  wire        boot_done,         // Status signal from boot sieve

    // --- Boot Scratchpad Interface ---
    input  wire        boot_scratch_we,
    input  wire [31:0] boot_scratch_addr,
    input  wire        boot_scratch_din,
    output logic       boot_scratch_dout, 
    
    // --- Boot LUT Interface ---
    input  wire        boot_lut_we,
    input  wire [31:0] boot_lut_addr,
    input  wire [31:0] boot_lut_din,
    
    // --- Boot Offset Interface ---
    input  wire        boot_offset_we,
    input  wire [31:0] boot_offset_addr,
    input  wire [31:0] boot_offset_din,

    // --- Segmented BRAM Interface ---
    input  wire        seg_bram_we,
    input  wire [31:0] seg_bram_addr,
    input  wire [31:0] seg_bram_din,
    output logic [31:0] seg_bram_dout,
    
    // --- Segmented LUT Interface ---
    input  wire [31:0] seg_lut_raddr,
    output logic [31:0] seg_lut_dout,
    
    // --- Segmented Offset Interface ---
    input  wire        seg_offset_we,
    input  wire [31:0] seg_offset_addr,
    input  wire [31:0] seg_offset_din,
    input  wire [31:0] seg_offset_raddr,
    output logic [31:0] seg_offset_dout
);

    // Configuration Parameters
    localparam WINDOW_SIZE     = 8192; 
    localparam BOOT_MAX        = 1000;
    localparam MAX_BASE_PRIMES = 512;

    // Memory Array Definitions (Inferred as BRAM by Synthesis Tools)
    logic        boot_scratchpad_ff [0:BOOT_MAX];
    logic [31:0] bram_window_ff     [0:(WINDOW_SIZE/32)-1]; 
    logic [31:0] base_prime_lut_ff  [0:MAX_BASE_PRIMES-1]; 
    logic [31:0] prime_offsets_ff   [0:MAX_BASE_PRIMES-1]; 

    /**
     * Sequential Block: Memory Writes and Synchronous Reads
     * NO GATED CLOCKS: The clock is connected directly to memory elements.
     * Synchronous reads are used to ensure BRAM inference.
     */
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            // Memory arrays are purposely left uninitialized for synthesis to BRAM.
            // Reset logic for output registers.
            boot_scratch_dout <= 1'b0;
            seg_bram_dout    <= 32'd0;
            seg_lut_dout     <= 32'd0;
            seg_offset_dout  <= 32'd0;
        end else begin
            
            // --- Boot Scratchpad Logic ---
            // Handles initialization and result storage for the small sieve.
            if (boot_scratch_we) begin
                boot_scratchpad_ff[boot_scratch_addr] <= boot_scratch_din;
            end 
            boot_scratch_dout <= boot_scratchpad_ff[boot_scratch_addr];

            // --- Segmented BRAM Logic ---
            // Stores the current 8192-bit window being sieved.
            if (seg_bram_we) begin
                bram_window_ff[seg_bram_addr] <= seg_bram_din;
            end 
            seg_bram_dout <= bram_window_ff[seg_bram_addr];
            
            // --- Base Prime LUT Logic ---
            // Stores primes found during boot for use in segment marking.
            if (boot_lut_we) begin
                base_prime_lut_ff[boot_lut_addr] <= boot_lut_din;
            end 
            seg_lut_dout <= base_prime_lut_ff[seg_lut_raddr];
            
            // --- Shared Offsets Memory Logic ---
            // Muxed write access between boot sieve and segmented sieve.
            // No gated clock: Logic uses a multiplexer to decide which write signal to listen to.
            if (!boot_done && boot_offset_we) begin
                prime_offsets_ff[boot_offset_addr] <= boot_offset_din;
            end else if (boot_done && seg_offset_we) begin
                prime_offsets_ff[seg_offset_addr] <= seg_offset_din;
            end
            
            seg_offset_dout <= prime_offsets_ff[seg_offset_raddr];
        end
    end

endmodule
