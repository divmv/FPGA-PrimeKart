`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04.04.2026 16:18:36
// Design Name: 
// Module Name: prime_top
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


module prime_top (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire [31:0] target_max, 
    
    output wire        prime_valid,
    output wire [31:0] prime_value,
    output wire        done
);

    // -------------------------------------------------------------------------
    // Internal Wires
    // -------------------------------------------------------------------------
    wire        boot_done;
    wire [31:0] lut_count;
    
    wire        boot_scratch_we;
    wire [31:0] boot_scratch_addr;
    wire        boot_scratch_din;
    wire        boot_scratch_dout;
    
    wire        boot_lut_we;
    wire [31:0] boot_lut_addr;
    wire [31:0] boot_lut_din;
    
    wire        boot_offset_we;
    wire [31:0] boot_offset_addr;
    wire [31:0] boot_offset_din;

    wire        seg_bram_we;
    wire [31:0] seg_bram_addr;
    wire [31:0] seg_bram_din;
    wire [31:0] seg_bram_dout;
    
    wire [31:0] seg_lut_raddr;
    wire [31:0] seg_lut_dout;
    
    wire        seg_offset_we;
    wire [31:0] seg_offset_addr;
    wire [31:0] seg_offset_din;
    wire [31:0] seg_offset_raddr;
    wire [31:0] seg_offset_dout;

    // -------------------------------------------------------------------------
    // Module Instantiations
    // -------------------------------------------------------------------------
    memory_manager mem_inst (
        .clk(clk),
        .rst_n(rst_n),
        .boot_done(boot_done),
        .boot_scratch_we(boot_scratch_we),
        .boot_scratch_addr(boot_scratch_addr),
        .boot_scratch_din(boot_scratch_din),
        .boot_scratch_dout(boot_scratch_dout),
        .boot_lut_we(boot_lut_we),
        .boot_lut_addr(boot_lut_addr),
        .boot_lut_din(boot_lut_din),
        .boot_offset_we(boot_offset_we),
        .boot_offset_addr(boot_offset_addr),
        .boot_offset_din(boot_offset_din),
        .seg_bram_we(seg_bram_we),
        .seg_bram_addr(seg_bram_addr),
        .seg_bram_din(seg_bram_din),
        .seg_bram_dout(seg_bram_dout),
        .seg_lut_raddr(seg_lut_raddr),
        .seg_lut_dout(seg_lut_dout),
        .seg_offset_we(seg_offset_we),
        .seg_offset_addr(seg_offset_addr),
        .seg_offset_din(seg_offset_din),
        .seg_offset_raddr(seg_offset_raddr),
        .seg_offset_dout(seg_offset_dout)
    );

    primes prime_inst (
        .clk(clk),
        .rst_n(rst_n),
        .start(1'b1),            // <--- ALWAYS 1. Runs exactly once at power-on!
        .target_max(32'd1000),   // <--- Hardcoded to 1000
        .scratch_we(boot_scratch_we),
        .scratch_addr(boot_scratch_addr),
        .scratch_din(boot_scratch_din),
        .scratch_dout(boot_scratch_dout),
        .lut_we(boot_lut_we),
        .lut_addr(boot_lut_addr),
        .lut_din(boot_lut_din),
        .offset_we(boot_offset_we),
        .offset_addr(boot_offset_addr),
        .offset_din(boot_offset_din),
        .prime_valid(),          // <--- IGNORED! Prevents double counting!
        .prime_value(),          
        .final_lut_count(lut_count),
        .boot_done(boot_done)
    );

    prime_segmented seg_inst (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),           // <--- Controlled by Mode Controller
        .target_max(target_max),
        .boot_done(boot_done),
        .lut_count_in_wire(lut_count),
        .bram_we(seg_bram_we),
        .bram_addr(seg_bram_addr),
        .bram_din(seg_bram_din),
        .bram_dout(seg_bram_dout),
        .lut_raddr(seg_lut_raddr),
        .lut_dout(seg_lut_dout),
        .offset_we(seg_offset_we),
        .offset_addr(seg_offset_addr),
        .offset_din(seg_offset_din),
        .offset_raddr(seg_offset_raddr),
        .offset_dout(seg_offset_dout),
        .prime_valid(prime_valid), // <--- Only Seg Sieve outputs primes!
        .prime_value(prime_value),
        .done(done)
    );

endmodule