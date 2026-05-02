`timescale 1ns / 1ps

/**
 * Module: ip_top
 * Acts as the top-level wrapper for System IPs (Clock Wiz, MIG, FIFO).
 * Integrates clocking, memory, and buffering resources.
 */
module ip_top (
    // Board Level Inputs
    input  wire         sys_clk_i,      
    input  wire         sys_rst_i,      

    // Generated Status/Clock Outputs
    output wire         ui_clk,         
    output wire         ui_clk_sync_rst,
    output wire         clk_25MHz,
    output wire         mmcm_locked,    
    output wire         init_calib_complete, 

    // FIFO Interface - Write Side
    input  wire         fifo_wr_en,
    input  wire [31:0]  fifo_din, 
    output wire         fifo_full,

    // FIFO Interface - Read Side
    input  wire         fifo_rd_en,
    output wire [31:0]  fifo_dout,
    output wire         fifo_empty,

    // MIG User Interface
    input  wire [26:0]  app_addr,
    input  wire [2:0]   app_cmd,
    input  wire         app_en,
    input  wire [127:0] app_wdf_data,
    input  wire         app_wdf_end,
    input  wire [15:0]  app_wdf_mask,
    input  wire         app_wdf_wren,
    output wire [127:0] app_rd_data,
    output wire         app_rd_data_valid,
    output wire         app_rdy,
    output wire         app_wdf_rdy,

    // DDR2 Physical Ports
    inout  wire [15:0]  ddr2_dq,
    inout  wire [1:0]   ddr2_dqs_n,
    inout  wire [1:0]   ddr2_dqs_p,
    output wire [12:0]  ddr2_addr,
    output wire [2:0]   ddr2_ba,
    output wire         ddr2_ras_n,
    output wire         ddr2_cas_n,
    output wire         ddr2_we_n,
    output wire [0:0]   ddr2_ck_p,
    output wire [0:0]   ddr2_ck_n,
    output wire [0:0]   ddr2_cke,
    output wire [1:0]   ddr2_dm,
    output wire [0:0]   ddr2_odt
);

    // Internal Signal Declarations
    wire clk_200MHz; 
    wire combined_fifo_rst;
    wire inv_sys_rst_n;

    // Separate logic from instance ports: No combinational logic at top level
    assign inv_sys_rst_n = ~sys_rst_i;
    assign combined_fifo_rst = sys_rst_i || ui_clk_sync_rst;

    // 1. Clocking Wizard Instance
    clk_wiz_0 clk_gen (
        .clk_in1  (sys_clk_i),
        .clk_mem  (clk_200MHz), 
        .clk_vga  (clk_25MHz),  
        .resetn   (inv_sys_rst_n),
        .locked   (mmcm_locked)
    );

    // 2. MIG 7-Series DDR2 Controller Instance
    mig_7series_1 mig_inst (
        .ddr2_dq             (ddr2_dq),
        .ddr2_dqs_n          (ddr2_dqs_n),
        .ddr2_dqs_p          (ddr2_dqs_p),
        .ddr2_addr           (ddr2_addr),
        .ddr2_ba             (ddr2_ba),
        .ddr2_ras_n          (ddr2_ras_n),
        .ddr2_cas_n          (ddr2_cas_n),
        .ddr2_we_n           (ddr2_we_n),
        .ddr2_ck_p           (ddr2_ck_p),
        .ddr2_ck_n           (ddr2_ck_n),
        .ddr2_cke            (ddr2_cke),
        .ddr2_dm             (ddr2_dm),
        .ddr2_odt            (ddr2_odt),

        .app_addr            (app_addr),
        .app_cmd             (app_cmd),
        .app_en              (app_en),
        .app_wdf_data        (app_wdf_data),
        .app_wdf_end         (app_wdf_end),
        .app_wdf_mask        (app_wdf_mask),
        .app_wdf_wren        (app_wdf_wren),
        .app_rd_data         (app_rd_data),
        .app_rd_data_valid   (app_rd_data_valid),
        .app_rdy             (app_rdy),
        .app_wdf_rdy         (app_wdf_rdy),
        .app_sr_req          (1'b0),
        .app_ref_req         (1'b0),
        .app_zq_req          (1'b0),

        .sys_clk_i           (clk_200MHz), 
        .sys_rst             (mmcm_locked), 
        .ui_clk              (ui_clk),
        .ui_clk_sync_rst     (ui_clk_sync_rst),
        .init_calib_complete (init_calib_complete)
    );
    
    // 3. FIFO Buffer Instance
    fifo_generator_0 prime_fifo (
        .wr_clk (sys_clk_i),
        .rd_clk (ui_clk),
        .rst    (combined_fifo_rst),
        .din    (fifo_din),
        .wr_en  (fifo_wr_en),
        .rd_en  (fifo_rd_en),
        .dout   (fifo_dout),
        .full   (fifo_full),
        .empty  (fifo_empty)
    );

endmodule
