`timescale 1ns / 1ps

module topMod (
    input  wire        clk,
    input  wire        BTNC,
    inout  wire [10:1] JA,
    inout  wire [10:1] JB,
    output wire [15:0] LED,
    output wire [6:0]  seg,
    output wire [7:0]  an,
    input  wire [15:0] SW,
    output wire [3:0]  VGA_R,
    output wire [3:0]  VGA_G,
    output wire [3:0]  VGA_B,
    output wire        VGA_HS,
    output wire        VGA_VS,
    output wire        SD_SCK,
    inout  wire        SD_CMD,
    inout  wire [3:0]  SD_DAT,
    output wire        SD_RESET,
    input  wire        SD_CD,
    output wire [12:0] ddr2_addr,
    output wire [2:0]  ddr2_ba,
    output wire        ddr2_cas_n,
    output wire [0:0]  ddr2_ck_n,
    output wire [0:0]  ddr2_ck_p,
    output wire [0:0]  ddr2_cke,
    output wire        ddr2_ras_n,
    output wire        ddr2_we_n,
    inout  wire [15:0] ddr2_dq,
    inout  wire [1:0]  ddr2_dqs_n,
    inout  wire [1:0]  ddr2_dqs_p,
    output wire [0:0]  ddr2_odt,
    output wire [1:0]  ddr2_dm
);
    // -------------------------------------------------------------------------
    // Internal signals
    // -------------------------------------------------------------------------
    wire ui_clk, ui_clk_sync_rst, init_calib_complete, clk_25MHz, mmcm_locked;

    wire [31:0] fifo_to_ddr_data;
    wire        fifo_empty_w, fifo_rd_en_w, fifo_full_w;
    wire        prime_valid_pulse_w;
    wire [31:0] prime_value_w;

    wire [26:0]  app_addr;
    wire [2:0]   app_cmd;
    wire         app_en, app_wdf_wren, app_wdf_end;
    wire         app_rd_data_valid, app_rdy, app_wdf_rdy;
    wire [127:0] app_wdf_data, app_rd_data;
    wire [15:0]  app_wdf_mask;

    wire        sieve_start_w, prime_done_w;
    wire [31:0] sieve_target_w, elapsed_time_w, range_min_w;
    wire [3:0]  sys_state_w;
    wire        sys_state_idle_w;
    wire [31:0] user_input_w, target_duration_w, prime_count_w;
    wire        is_prime_result_w;
    wire [2:0]  last_mode_w;
    wire        test_pass_w, test_fail_w;
    wire [31:0] test_checked_w, test_our_val_w, test_sd_val_w;
    wire [639:0] last_20_primes_flat_w;
    wire [15:0]  mode_led_w;
    wire [31:0]  cycle_count_lo_w, cycle_count_hi_w;

    wire        mode_d_ddr_rd_req;
    wire [26:0] mode_d_ddr_rd_addr;
    wire [31:0] mode_d_ddr_rd_data;
    wire        mode_d_ddr_rd_valid;
    wire [31:0] ui_data_from_manager;
    wire        ui_val_from_manager;

    wire [3:0]  key_val_w;
    wire        key_valid_w, key_pressed_pulse_w, key_pressed_state_w;
    wire [9:0]  jstk_x_w, jstk_y_w;
    wire [2:0]  jstk_buttons_w;
    wire        jstk_done_w;

    wire        select_pulse_w;
    wire [3:0]  selected_mode_w;

    // -------------------------------------------------------------------------
    // CDC  100 MHz → 81.25 MHz
    // -------------------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) reg [2:0] req_sync = 3'd0;
    always @(posedge ui_clk or posedge ui_clk_sync_rst)
        if (ui_clk_sync_rst) req_sync <= 3'd0;
        else                 req_sync <= {req_sync[1:0], mode_d_ddr_rd_req};
    wire ui_req_safe = req_sync[2];

    reg start_toggle = 1'b0, start_z = 1'b0;
    always @(posedge clk or posedge BTNC)
        if (BTNC) begin start_toggle <= 0; start_z <= 0; end
        else begin
            start_z <= sieve_start_w;
            if (sieve_start_w && !start_z) start_toggle <= ~start_toggle;
        end

    (* ASYNC_REG = "TRUE" *) reg [2:0] st_sync = 3'd0;
    always @(posedge ui_clk or posedge ui_clk_sync_rst)
        if (ui_clk_sync_rst) st_sync <= 3'd0;
        else                 st_sync <= {st_sync[1:0], start_toggle};
    wire ui_start_safe = st_sync[2] ^ st_sync[1];

    // -------------------------------------------------------------------------
    // CDC  81.25 MHz → 100 MHz
    // -------------------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) reg [2:0] val_sync = 3'd0;
    always @(posedge clk or posedge BTNC)
        if (BTNC) val_sync <= 3'd0;
        else      val_sync <= {val_sync[1:0], ui_val_from_manager};

    reg [31:0] data_100mhz_reg = 32'd0;
    always @(posedge clk or posedge BTNC)
        if (BTNC) data_100mhz_reg <= 32'd0;
        else if (val_sync[1] && !val_sync[0])
            data_100mhz_reg <= ui_data_from_manager;

    assign mode_d_ddr_rd_valid = val_sync[2];
    assign mode_d_ddr_rd_data  = data_100mhz_reg;

    // -------------------------------------------------------------------------
    // CDC: select_pulse  25 MHz (sprite/vga) → 100 MHz (mode_controller)
    // select_pulse is held for 8× 25MHz cycles (~320ns) by sprite.v,
    // so a 2-FF synchronizer reliably captures the level transition.
    // -------------------------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) reg sel_sync1, sel_sync2, sel_sync3;
    reg sel_prev;
    always @(posedge clk or posedge BTNC) begin
        if (BTNC) begin
            sel_sync1 <= 0; sel_sync2 <= 0; sel_sync3 <= 0; sel_prev <= 0;
        end else begin
            sel_sync1 <= select_pulse_w;
            sel_sync2 <= sel_sync1;
            sel_sync3 <= sel_sync2;
            sel_prev  <= sel_sync3;
        end
    end
    // Rising edge of synchronized pulse → single 100MHz pulse to mode_controller
    wire select_pulse_sync = sel_sync3 && !sel_prev;

    // selected_mode is stable long before select_pulse rises (set same vs_pulse)
    // so no synchronizer needed on the data - it's quasi-static during the pulse.
    ip_top ip_wrapper_inst (
        .sys_clk_i(clk), .sys_rst_i(BTNC),
        .ui_clk(ui_clk), .ui_clk_sync_rst(ui_clk_sync_rst),
        .clk_25MHz(clk_25MHz), .mmcm_locked(mmcm_locked),
        .init_calib_complete(init_calib_complete),
        .fifo_wr_en(prime_valid_pulse_w), .fifo_din(prime_value_w),
        .fifo_full(fifo_full_w), .fifo_rd_en(fifo_rd_en_w),
        .fifo_dout(fifo_to_ddr_data), .fifo_empty(fifo_empty_w),
        .app_addr(app_addr), .app_cmd(app_cmd), .app_en(app_en),
        .app_wdf_data(app_wdf_data), .app_wdf_end(app_wdf_end),
        .app_wdf_mask(app_wdf_mask), .app_wdf_wren(app_wdf_wren),
        .app_rd_data(app_rd_data), .app_rd_data_valid(app_rd_data_valid),
        .app_rdy(app_rdy), .app_wdf_rdy(app_wdf_rdy),
        .ddr2_dq(ddr2_dq), .ddr2_dqs_n(ddr2_dqs_n), .ddr2_dqs_p(ddr2_dqs_p),
        .ddr2_addr(ddr2_addr), .ddr2_ba(ddr2_ba), .ddr2_ras_n(ddr2_ras_n),
        .ddr2_cas_n(ddr2_cas_n), .ddr2_we_n(ddr2_we_n),
        .ddr2_ck_p(ddr2_ck_p), .ddr2_ck_n(ddr2_ck_n),
        .ddr2_cke(ddr2_cke), .ddr2_dm(ddr2_dm), .ddr2_odt(ddr2_odt)
    );

    ddr_manager ddr_inst (
        .clk_ui(ui_clk), .rst_ui(ui_clk_sync_rst),
        .calib_done(init_calib_complete),
        .start(ui_start_safe),
        .fifo_empty(fifo_empty_w), .fifo_dout(fifo_to_ddr_data),
        .fifo_rd_en(fifo_rd_en_w),
        .md_rd_req(ui_req_safe), .md_rd_addr(mode_d_ddr_rd_addr),
        .md_rd_data(ui_data_from_manager), .md_rd_valid(ui_val_from_manager),
        .app_addr(app_addr), .app_cmd(app_cmd), .app_en(app_en),
        .app_wdf_data(app_wdf_data), .app_wdf_wren(app_wdf_wren),
        .app_wdf_end(app_wdf_end), .app_wdf_mask(app_wdf_mask),
        .app_rdy(app_rdy), .app_wdf_rdy(app_wdf_rdy),
        .app_rd_data(app_rd_data), .app_rd_data_valid(app_rd_data_valid)
    );

    mode_controller mode_inst (
        .clk(clk), .rst_n(~BTNC),
        .key_val(key_val_w), .key_pressed_pulse(key_pressed_pulse_w),
        .key_pressed_state(key_pressed_state_w),
        .select_pulse(select_pulse_sync), .selected_mode(selected_mode_w),
        .sieve_start(sieve_start_w), .sieve_target(sieve_target_w),
        .prime_valid(prime_valid_pulse_w), .prime_value(prime_value_w),
        .prime_done(prime_done_w), .fifo_full(fifo_full_w),
        .LED(mode_led_w), .elapsed_time_ms(elapsed_time_w),
        .range_min(range_min_w),
        .sys_state_out(sys_state_w), .sys_state_idle(sys_state_idle_w),
        .user_input_out(user_input_w), .target_duration_out(target_duration_w),
        .is_prime_result_out(is_prime_result_w),
        .prime_count(prime_count_w), .last_mode(last_mode_w),
        .last_20_primes_flat(last_20_primes_flat_w),
        .cycle_count_lo(cycle_count_lo_w),
        .cycle_count_hi(cycle_count_hi_w),
        .ddr_rd_req(mode_d_ddr_rd_req), .ddr_rd_addr(mode_d_ddr_rd_addr),
        .ddr_rd_data(mode_d_ddr_rd_data), .ddr_rd_valid(mode_d_ddr_rd_valid),
        .sd_sclk(SD_SCK), .sd_cmd(SD_CMD), .sd_dat0(SD_DAT[0]),
        .test_pass(test_pass_w), .test_fail(test_fail_w),
        .test_checked(test_checked_w), .test_our_val(test_our_val_w),
        .test_sd_val(test_sd_val_w)
    );

    input_top input_inst (
        .clk(clk), .BTNC(BTNC), .JA(JA), .JB(JB),
        .key_val(key_val_w), .key_valid(key_valid_w),
        .key_pressed_pulse(key_pressed_pulse_w),
        .key_pressed_state(key_pressed_state_w),
        .jstk_x(jstk_x_w), .jstk_y(jstk_y_w),
        .jstk_buttons(jstk_buttons_w), .jstk_done(jstk_done_w)
    );

    prime_top sieve_inst (
        .clk(clk), .rst_n(~BTNC), .start(sieve_start_w),
        .target_max(sieve_target_w), .prime_valid(prime_valid_pulse_w),
        .prime_value(prime_value_w), .done(prime_done_w)
    );

    vga_controller vga_inst (
        .clk_25MHz(clk_25MHz), .rst_n(~BTNC),
        .sys_state(sys_state_w), .sys_state_idle(sys_state_idle_w),
        .user_input(user_input_w), .range_min(range_min_w),
        .sieve_target(sieve_target_w), .target_duration(target_duration_w),
        .prime_count(prime_count_w), .elapsed_time_ms(elapsed_time_w),
        .is_prime_result(is_prime_result_w), .last_mode(last_mode_w),
        .cycle_count_lo(cycle_count_lo_w),
        .cycle_count_hi(cycle_count_hi_w),
        .test_pass(test_pass_w), .test_fail(test_fail_w),
        .test_checked(test_checked_w), .test_our_val(test_our_val_w),
        .test_sd_val(test_sd_val_w),
        .last_20_primes_flat(last_20_primes_flat_w),
        .jstk_x(jstk_x_w), .jstk_y(jstk_y_w), .jstk_btn(jstk_buttons_w[0]),
        .select_pulse(select_pulse_w), .selected_mode(selected_mode_w),
        .vga_r(VGA_R), .vga_g(VGA_G), .vga_b(VGA_B),
        .vga_hs(VGA_HS), .vga_vs(VGA_VS)
    );

    ssd ssd_inst (
        .clk(clk), .reset(BTNC),
        .shift_en(key_pressed_pulse_w), .hex_in(key_val_w),
        .seg(seg), .an(an)
    );

    assign SD_DAT[3:1] = 3'b111;
    assign SD_RESET    = 1'b0;

    assign LED[15:13] = mode_led_w[15:13];
    assign LED[12]    = init_calib_complete;
    assign LED[11:0]  = mode_led_w[11:0];

endmodule