`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 17.03.2026 14:40:28
// Design Name: 
// Module Name: memory_manager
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


module memory_manager (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        boot_done, 

    input  wire        boot_scratch_we,
    input  wire [31:0] boot_scratch_addr,
    input  wire        boot_scratch_din,
    output reg         boot_scratch_dout,
    
    input  wire        boot_lut_we,
    input  wire [31:0] boot_lut_addr,
    input  wire [31:0] boot_lut_din,
    
    input  wire        boot_offset_we,
    input  wire [31:0] boot_offset_addr,
    input  wire [31:0] boot_offset_din,

    // --- OPTIMIZED: 32-bit BRAM Ports ---
    input  wire        seg_bram_we,
    input  wire [31:0] seg_bram_addr,
    input  wire [31:0] seg_bram_din,
    output reg  [31:0] seg_bram_dout,
    
    // --- FIX: Added the missing LUT read ports for the segmented sieve ---
    input  wire [31:0] seg_lut_raddr,
    output reg  [31:0] seg_lut_dout,
    
    input  wire        seg_offset_we,
    input  wire [31:0] seg_offset_addr,
    input  wire [31:0] seg_offset_din,
    input  wire [31:0] seg_offset_raddr,
    output reg  [31:0] seg_offset_dout
);

    localparam WINDOW_SIZE     = 8192; 
    localparam BOOT_MAX        = 1000;
    localparam MAX_BASE_PRIMES = 512;

    reg        boot_scratchpad_ff [0:BOOT_MAX];
    reg [31:0] bram_window_ff     [0:(WINDOW_SIZE/32)-1]; 
    reg [31:0] base_prime_lut_ff  [0:MAX_BASE_PRIMES-1]; 
    reg [31:0] prime_offsets_ff   [0:MAX_BASE_PRIMES-1]; 

    always @(posedge clk) begin
        if (!rst_n) begin
            // Memory arrays are purposely left uninitialized here for synthesis to BRAM
        end else begin
            // Boot Scratchpad
            if (boot_scratch_we) begin
                boot_scratchpad_ff[boot_scratch_addr] <= boot_scratch_din;
            end 
            boot_scratch_dout <= boot_scratchpad_ff[boot_scratch_addr];

            // --- OPTIMIZED: Segmented BRAM (32-bit) ---
            if (seg_bram_we) begin
                bram_window_ff[seg_bram_addr] <= seg_bram_din;
            end 
            seg_bram_dout <= bram_window_ff[seg_bram_addr];
            
            // Boot LUT Write
            if (boot_lut_we) begin
                base_prime_lut_ff[boot_lut_addr] <= boot_lut_din;
            end 
            
            // --- FIX: Added LUT Read logic ---
            seg_lut_dout <= base_prime_lut_ff[seg_lut_raddr];
            
            // Shared Offsets Memory
            if (!boot_done && boot_offset_we) begin
                prime_offsets_ff[boot_offset_addr] <= boot_offset_din;
            end else if (boot_done && seg_offset_we) begin
                prime_offsets_ff[seg_offset_addr] <= seg_offset_din;
            end
            
            seg_offset_dout <= prime_offsets_ff[seg_offset_raddr];
        end
    end

endmodule