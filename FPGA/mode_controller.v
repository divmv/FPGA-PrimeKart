`timescale 1ns / 1ps

module mode_controller (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [3:0]  key_val,
    input  wire        key_pressed_pulse,
    input  wire        key_pressed_state,

    output reg         sieve_start,
    output reg  [31:0] sieve_target,
    input  wire        prime_valid,
    input  wire [31:0] prime_value,
    input  wire        prime_done,
    input  wire        fifo_full,

    output reg  [15:0] LED,
    output reg  [31:0] elapsed_time_ms,
    output reg  [31:0] range_min,

    output wire [3:0]  sys_state_out,
    output wire        sys_state_idle,
    output wire [31:0] user_input_out,
    output wire [31:0] target_duration_out,
    output wire        is_prime_result_out,
    output reg  [31:0] prime_count,
    output wire [2:0]  last_mode,
    output wire [639:0] last_20_primes_flat,
    // Cycle counter - counts 100 MHz clocks from RUN start to DONE
    output reg  [31:0] cycle_count_lo,   // bits 31:0
    output reg  [31:0] cycle_count_hi,   // bits 63:32

    // Joystick mode selection
    input  wire        select_pulse,
    input  wire [3:0]  selected_mode,

    output wire        ddr_rd_req,
    output wire [26:0] ddr_rd_addr,
    input  wire [31:0] ddr_rd_data,
    input  wire        ddr_rd_valid,
    output wire        sd_sclk,
    inout  wire        sd_cmd,
    input  wire        sd_dat0,
    output reg         test_pass,
    output reg         test_fail,
    output reg  [31:0] test_checked,
    output reg  [31:0] test_our_val,
    output reg  [31:0] test_sd_val
);

    localparam STATE_IDLE              = 4'd0,
               STATE_MODE_A_INPUT_MIN  = 4'd1,
               STATE_MODE_A_INPUT_MAX  = 4'd2,
               STATE_MODE_B_INPUT_TIME = 4'd3,
               STATE_MODE_C_INPUT_NUM  = 4'd4,
               STATE_RUN_A             = 4'd5,
               STATE_RUN_B             = 4'd6,
               STATE_RUN_C             = 4'd7,
               STATE_RUN_D             = 4'd8,
               STATE_DONE              = 4'd9;

    reg [3:0]  sys_state;
    reg [31:0] user_input;
    reg [31:0] target_duration;
    reg        is_prime_result;
    reg [2:0]  last_mode_reg;

    assign sys_state_out       = sys_state;
    assign sys_state_idle      = (sys_state == STATE_IDLE);
    assign user_input_out      = user_input;
    assign target_duration_out = target_duration;
    assign is_prime_result_out = is_prime_result;
    assign last_mode           = last_mode_reg;

    wire stop_requested = key_pressed_pulse && (key_val == 4'hF);

    reg [31:0] last_primes [19:0];
    genvar g;
    generate
        for (g = 0; g < 20; g = g + 1) begin : gen_flat
            assign last_20_primes_flat[(g*32)+:32] = last_primes[g];
        end
    endgenerate

    integer i;
    always @(posedge clk) begin
        if (!rst_n || stop_requested) begin
            for (i = 0; i < 20; i = i + 1) last_primes[i] <= 32'd0;
        end else if (prime_valid) begin
            if ((sys_state == STATE_RUN_A && prime_value >= range_min && prime_value <= sieve_target) ||
                 sys_state == STATE_RUN_B ||
                (sys_state == STATE_RUN_C && prime_value == sieve_target) ||
                 sys_state == STATE_RUN_D) begin
                for (i = 19; i > 0; i = i - 1) last_primes[i] <= last_primes[i-1];
                last_primes[0] <= prime_value;
            end
        end
    end

    // Timer - counts milliseconds
    reg [16:0] ms_timer;
    wire ms_tick = (ms_timer == 17'd99_999);

    always @(posedge clk) begin
        if (!rst_n || stop_requested) begin
            ms_timer        <= 17'd0;
            elapsed_time_ms <= 32'd0;
        end else if (sys_state >= STATE_RUN_A && sys_state <= STATE_RUN_D) begin
            if (ms_tick) begin
                ms_timer        <= 17'd0;
                elapsed_time_ms <= elapsed_time_ms + 32'd1;
            end else
                ms_timer <= ms_timer + 17'd1;
        end else begin
            ms_timer        <= 17'd0;
            elapsed_time_ms <= 32'd0;
        end
    end

    // -------------------------------------------------------------------------
    // 64-bit cycle counter - counts 100 MHz clocks from first RUN cycle to DONE
    // Freezes in STATE_DONE so value is readable on VGA.
    // Resets when returning to STATE_IDLE.
    // -------------------------------------------------------------------------
    reg [63:0] cycle_count;
    wire counting = (sys_state >= STATE_RUN_A && sys_state <= STATE_RUN_D);

    always @(posedge clk) begin
        if (!rst_n || stop_requested) begin
            cycle_count    <= 64'd0;
            cycle_count_lo <= 32'd0;
            cycle_count_hi <= 32'd0;
        end else if (sys_state == STATE_IDLE) begin
            cycle_count    <= 64'd0;
            cycle_count_lo <= 32'd0;
            cycle_count_hi <= 32'd0;
        end else if (counting) begin
            cycle_count    <= cycle_count + 64'd1;
            cycle_count_lo <= cycle_count[31:0];
            cycle_count_hi <= cycle_count[63:32];
        end
        // STATE_DONE: hold frozen - outputs keep their last value
    end
    reg  mode_d_start;
    wire mode_d_done;
    wire md_test_pass, md_test_fail;
    wire [31:0] md_test_checked, md_test_our_val, md_test_sd_val;

    mode_d mode_d_inst (
        .clk          (clk),
        .rst_n        (rst_n),
        .start        (mode_d_start),
        .stop_request (stop_requested),
        .done         (mode_d_done),
        .test_pass    (md_test_pass),
        .test_fail    (md_test_fail),
        .test_checked (md_test_checked),
        .test_our_val (md_test_our_val),
        .test_sd_val  (md_test_sd_val),
        .ddr_rd_req   (ddr_rd_req),
        .ddr_rd_addr  (ddr_rd_addr),
        .ddr_rd_data  (ddr_rd_data),
        .ddr_rd_valid (ddr_rd_valid),
        .sd_sclk      (sd_sclk),
        .sd_cmd       (sd_cmd),
        .sd_dat0      (sd_dat0)
    );

    always @(posedge clk) begin
        if (!rst_n || stop_requested) begin
            test_pass    <= 1'b0; test_fail    <= 1'b0;
            test_checked <= 32'd0; test_our_val <= 32'd0; test_sd_val  <= 32'd0;
        end else if (mode_d_done) begin
            test_pass    <= md_test_pass;    test_fail    <= md_test_fail;
            test_checked <= md_test_checked; test_our_val <= md_test_our_val;
            test_sd_val  <= md_test_sd_val;
        end
    end

    reg sieve_done_latch;

    always @(posedge clk) begin
        if (!rst_n || stop_requested) begin
            sys_state <= STATE_IDLE; user_input <= 0; range_min <= 0;
            sieve_target <= 0; target_duration <= 0; prime_count <= 0;
            sieve_start <= 0; is_prime_result <= 0; mode_d_start <= 0;
            sieve_done_latch <= 0; last_mode_reg <= 0;
        end else begin
            case (sys_state)

                STATE_IDLE: begin
                    user_input<=0; prime_count<=0; is_prime_result<=0;
                    mode_d_start<=0; sieve_start<=0; range_min<=0;
                    sieve_target<=0; target_duration<=0; sieve_done_latch<=0;

                    if (key_pressed_pulse) begin
                        case (key_val)
                            4'hA: begin sys_state<=STATE_MODE_A_INPUT_MIN;  last_mode_reg<=3'd1; end
                            4'hB: begin sys_state<=STATE_MODE_B_INPUT_TIME; last_mode_reg<=3'd2; end
                            4'hC: begin sys_state<=STATE_MODE_C_INPUT_NUM;  last_mode_reg<=3'd3; end
                            4'hD: begin sys_state<=STATE_RUN_D;             last_mode_reg<=3'd4; end
                            default: ;
                        endcase
                    end

                    if (select_pulse) begin
                        case (selected_mode)
                            4'hA: begin sys_state<=STATE_MODE_A_INPUT_MIN;  last_mode_reg<=3'd1; end
                            4'hB: begin sys_state<=STATE_MODE_B_INPUT_TIME; last_mode_reg<=3'd2; end
                            4'hC: begin sys_state<=STATE_MODE_C_INPUT_NUM;  last_mode_reg<=3'd3; end
                            4'hD: begin sys_state<=STATE_RUN_D;             last_mode_reg<=3'd4; end
                            default: ;
                        endcase
                    end
                end

                STATE_MODE_A_INPUT_MIN: begin
                    if (key_pressed_pulse) begin
                        if      (key_val==4'hF) sys_state<=STATE_IDLE;
                        else if (key_val<=4'd9) user_input<=(user_input*32'd10)+{28'd0,key_val};
                        else if (key_val==4'hE) begin range_min<=user_input; user_input<=0; sys_state<=STATE_MODE_A_INPUT_MAX; end
                    end
                end

                STATE_MODE_A_INPUT_MAX: begin
                    if (key_pressed_pulse) begin
                        if      (key_val==4'hF) sys_state<=STATE_IDLE;
                        else if (key_val<=4'd9) user_input<=(user_input*32'd10)+{28'd0,key_val};
                        else if (key_val==4'hE) begin sieve_target<=user_input; sys_state<=STATE_RUN_A; end
                    end
                end

                STATE_MODE_B_INPUT_TIME: begin
                    if (key_pressed_pulse) begin
                        if      (key_val==4'hF) sys_state<=STATE_IDLE;
                        else if (key_val<=4'd9) user_input<=(user_input*32'd10)+{28'd0,key_val};
                        else if (key_val==4'hE) begin
                            target_duration<=user_input*32'd1000;
                            sieve_target<=32'hFFFFFFFF; sys_state<=STATE_RUN_B;
                        end
                    end
                end

                STATE_MODE_C_INPUT_NUM: begin
                    if (key_pressed_pulse) begin
                        if      (key_val==4'hF) sys_state<=STATE_IDLE;
                        else if (key_val<=4'd9) user_input<=(user_input*32'd10)+{28'd0,key_val};
                        else if (key_val==4'hE) begin sieve_target<=user_input; sys_state<=STATE_RUN_C; end
                    end
                end

                STATE_RUN_A: begin
                    sieve_start<=1;
                    if (prime_valid && prime_value>=range_min && prime_value<=sieve_target)
                        prime_count<=prime_count+1;
                    if (prime_done) begin sieve_start<=0; sys_state<=STATE_DONE; end
                end

                STATE_RUN_B: begin
                    sieve_start<=1;
                    if (prime_valid) prime_count<=prime_count+1;
                    if (elapsed_time_ms>=target_duration || (prime_done && target_duration!=0)) begin
                        sieve_start<=0; sys_state<=STATE_DONE;
                    end
                end

                STATE_RUN_C: begin
                    sieve_start<=1;
                    if (prime_valid && prime_value==sieve_target) is_prime_result<=1;
                    if (prime_done) begin sieve_start<=0; sys_state<=STATE_DONE; end
                end

                STATE_RUN_D: begin
                    if (!sieve_done_latch) begin
                        sieve_start  <= 1'b1;
                        sieve_target <= 32'd99_991; // matches SD card file (9592 primes)
                        if (prime_done) begin
                            sieve_start      <= 1'b0;
                            sieve_done_latch <= 1'b1;
                        end
                    end else begin
                        mode_d_start <= 1'b1;
                        if (mode_d_done) begin
                            mode_d_start <= 1'b0;
                            prime_count  <= 32'd9592;  // hardcoded: primes up to 99991
                            sys_state    <= STATE_DONE;
                        end
                    end
                end

                STATE_DONE: begin
                    sieve_done_latch <= 0;
                    if (key_pressed_pulse) sys_state <= STATE_IDLE;
                end

                default: sys_state <= STATE_IDLE;
            endcase
        end
    end

    always @(*) begin
        LED = 16'd0; LED[3:0] = sys_state;
        if (sys_state == STATE_DONE) begin
            LED[15] = is_prime_result | test_pass;
            LED[14] = test_fail;
            LED[13] = 1'b1;
        end
    end

endmodule