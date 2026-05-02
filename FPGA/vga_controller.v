`timescale 1ns / 1ps
//
// vga_controller.v
//
// Changes from doc16:
//  1. Mode signs show letter + name: A=RANGE, B=TIME, C=PRIME, D=TEST
//  2. Sky state row shows full mode description when in INPUT/RUN/DONE states
//  3. Mode D "PASSED" no longer shown while sieve is running (removed st_q==4'd8)
//  4. dur_q and el_q divided by 1000 in registered stage (not combinational)
//     to avoid ~50-LUT timing path that was breaking Mode C
//
module vga_controller (
    input  wire        clk_25MHz,
    input  wire        rst_n,

    input  wire [3:0]  sys_state,
    input  wire        sys_state_idle,
    input  wire [31:0] user_input,
    input  wire [31:0] range_min,
    input  wire [31:0] sieve_target,
    input  wire [31:0] target_duration,
    input  wire [31:0] prime_count,
    input  wire [31:0] elapsed_time_ms,
    input  wire        is_prime_result,

    input  wire [2:0]  last_mode,
    input  wire        test_pass,
    input  wire        test_fail,
    input  wire [31:0] test_checked,
    input  wire [31:0] test_our_val,
    input  wire [31:0] test_sd_val,

    input  wire [639:0] last_20_primes_flat,

    // Cycle counter from mode_controller
    input  wire [31:0] cycle_count_lo,
    input  wire [31:0] cycle_count_hi,

    input  wire [9:0]  jstk_x,
    input  wire [9:0]  jstk_y,
    input  wire        jstk_btn,

    output wire        select_pulse,
    output wire [3:0]  selected_mode,

    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b,
    output wire        vga_hs,
    output wire        vga_vs
);

    // =========================================================================
    // Unpack history
    // =========================================================================
    wire [31:0] hp [19:0];
    genvar idx;
    generate
        for (idx=0; idx<20; idx=idx+1) begin : unpack
            assign hp[idx] = last_20_primes_flat[(idx*32)+:32];
        end
    endgenerate

    // =========================================================================
    // CDC  100 MHz → 25 MHz
    // Registered /1000 for duration and elapsed so combinational BCD mux
    // never sees a divide (avoids ~50-LUT timing path).
    // =========================================================================
    reg [3:0]  st_s,  st_q;
    reg        idle_s, idle_q;
    reg [31:0] cnt_s, cnt_q, inp_s, inp_q, mn_s, mn_q;
    reg [31:0] tgt_s, tgt_q, dur_s, dur_q, el_s, el_q;
    reg        res_s, res_q, tp_s, tp_q, tf_s, tf_q;
    reg [31:0] chk_s, chk_q;
    reg [31:0] cyc_lo_s, cyc_lo_q, cyc_hi_s, cyc_hi_q;
    reg [31:0] el_sec_q, dur_sec_q;   // pre-divided values

    always @(posedge clk_25MHz or negedge rst_n) begin
        if (!rst_n) begin
            st_s<=0;st_q<=0; idle_s<=1;idle_q<=1;
            cnt_s<=0;cnt_q<=0; inp_s<=0;inp_q<=0;
            mn_s<=0;mn_q<=0; tgt_s<=0;tgt_q<=0; dur_s<=0;dur_q<=0;
            el_s<=0;el_q<=0; res_s<=0;res_q<=0; tp_s<=0;tp_q<=0;
            tf_s<=0;tf_q<=0; chk_s<=0;chk_q<=0;
            cyc_lo_s<=0;cyc_lo_q<=0; cyc_hi_s<=0;cyc_hi_q<=0;
            el_sec_q<=0; dur_sec_q<=0;
        end else begin
            st_s   <= sys_state;       st_q   <= st_s;
            idle_s <= sys_state_idle;  idle_q <= idle_s;
            cnt_s  <= prime_count;     cnt_q  <= cnt_s;
            inp_s  <= user_input;      inp_q  <= inp_s;
            mn_s   <= range_min;       mn_q   <= mn_s;
            tgt_s  <= sieve_target;    tgt_q  <= tgt_s;
            dur_s  <= target_duration; dur_q  <= dur_s;
            el_s   <= elapsed_time_ms; el_q   <= el_s;
            res_s  <= is_prime_result; res_q  <= res_s;
            tp_s   <= test_pass;       tp_q   <= tp_s;
            tf_s   <= test_fail;       tf_q   <= tf_s;
            chk_s  <= test_checked;    chk_q  <= chk_s;
            cyc_lo_s <= cycle_count_lo; cyc_lo_q <= cyc_lo_s;
            cyc_hi_s <= cycle_count_hi; cyc_hi_q <= cyc_hi_s;
            // Registered divides - safe sequential logic
            el_sec_q  <= el_q  / 32'd1000;
            dur_sec_q <= dur_q / 32'd1000;
        end
    end

    // =========================================================================
    // VGA timing  640×480 @ 60 Hz
    // =========================================================================
    reg [9:0] h_cnt, v_cnt;
    wire video_on  = (h_cnt < 640) && (v_cnt < 480);
    assign vga_hs  = ~((h_cnt >= 656) && (h_cnt < 752));
    assign vga_vs  = ~((v_cnt >= 490) && (v_cnt < 492));
    wire frame_sync = (v_cnt == 490) && (h_cnt == 0);

    always @(posedge clk_25MHz or negedge rst_n) begin
        if (!rst_n) begin h_cnt<=0; v_cnt<=0; end
        else if (h_cnt==799) begin h_cnt<=0; v_cnt<=(v_cnt==524)?0:v_cnt+1; end
        else h_cnt<=h_cnt+1;
    end

    wire [5:0] row = v_cnt[9:3];
    wire [6:0] col = h_cnt[9:3];
    localparam HORIZON = 10'd280;
    wire in_sky     = (v_cnt < HORIZON);
    wire in_ground  = (v_cnt >= HORIZON);
    wire [9:0] road_hw    = 10'd10 + (v_cnt - HORIZON);
    wire [9:0] road_left  = 10'd320 - road_hw;
    wire [9:0] road_right = 10'd320 + road_hw;
    wire on_road        = in_ground && (h_cnt > road_left)  && (h_cnt < road_right);
    wire on_left_grass  = in_ground && (h_cnt < road_left);
    wire on_right_grass = in_ground && (h_cnt > road_right);

    // =========================================================================
    // Background + Sprite
    // =========================================================================
    wire [11:0] bg_rgb;
    reg  [2:0]  bg_mode;
    always @(*) begin
        case (st_q)
            4'd6:    bg_mode = 3'd2;
            4'd7:    bg_mode = 3'd3;
            default: bg_mode = 3'd0;
        endcase
    end

    vga_background bg_inst (
        .clk(clk_25MHz), .x(h_cnt), .y(v_cnt), .frame_sync(frame_sync),
        .mode(bg_mode), .test_pass(tp_q), .test_fail(tf_q),
        .prime_count(cnt_q), .rgb(bg_rgb)
    );

    wire sprite_on;
    wire [11:0] sprite_rgb;

    sprite sprite_inst (
        .clk(clk_25MHz), .rst_n(rst_n), .vga_vs(vga_vs),
        .jstk_x(jstk_x), .jstk_y(jstk_y), .jstk_btn(jstk_btn),
        .h_count(h_cnt), .v_count(v_cnt),
        .mode(bg_mode), .in_idle(idle_q),
        .sprite_on(sprite_on), .sprite_rgb(sprite_rgb),
        .select_pulse(select_pulse), .selected_mode(selected_mode)
    );

    // =========================================================================
    // Mode signs - zigzag: A & C left, B & D right
    //
    // Each sign shows a 2× scaled letter on the left and a 1× name on the right:
    //   A = "A" + "RANGE"   (Primes in Range)
    //   B = "B" + "TIME"    (Prime Time)
    //   C = "C" + "PRIME"   (Is It Prime?)
    //   D = "D" + "TEST"    (Testing)
    // =========================================================================
    wire sign_a_y = (v_cnt >= 418) && (v_cnt <= 442);
    wire sign_b_y = (v_cnt >= 380) && (v_cnt <= 404);
    wire sign_c_y = (v_cnt >= 344) && (v_cnt <= 365);
    wire sign_d_y = (v_cnt >= 312) && (v_cnt <= 328);

    wire sign_a_x = (h_cnt >= 190) && (h_cnt <= 270);
    wire sign_b_x = (h_cnt >= 370) && (h_cnt <= 450);
    wire sign_c_x = (h_cnt >= 230) && (h_cnt <= 300);
    wire sign_d_x = (h_cnt >= 340) && (h_cnt <= 400);

    wire on_sign_a = sign_a_y && sign_a_x && in_ground;
    wire on_sign_b = sign_b_y && sign_b_x && in_ground;
    wire on_sign_c = sign_c_y && sign_c_x && in_ground;
    wire on_sign_d = sign_d_y && sign_d_x && in_ground;
    wire on_any_sign = on_sign_a || on_sign_b || on_sign_c || on_sign_d;

    // Muted colours
    wire [11:0] sign_a_col = 12'h484;
    wire [11:0] sign_b_col = 12'h964;
    wire [11:0] sign_c_col = 12'h469;
    wire [11:0] sign_d_col = 12'h647;
    wire [11:0] sign_col = on_sign_a ? sign_a_col :
                           on_sign_b ? sign_b_col :
                           on_sign_c ? sign_c_col : sign_d_col;

    // 2px border
    wire sign_a_border = on_sign_a && ((h_cnt<=191)||(h_cnt>=269)||(v_cnt<=419)||(v_cnt>=441));
    wire sign_b_border = on_sign_b && ((h_cnt<=371)||(h_cnt>=449)||(v_cnt<=381)||(v_cnt>=403));
    wire sign_c_border = on_sign_c && ((h_cnt<=231)||(h_cnt>=299)||(v_cnt<=345)||(v_cnt>=363));
    wire sign_d_border = on_sign_d && ((h_cnt<=341)||(h_cnt>=399)||(v_cnt<=313)||(v_cnt>=327));
    wire on_sign_border = sign_a_border||sign_b_border||sign_c_border||sign_d_border;

    // ── 2× scaled letter (left portion of each sign) ─────────────────────────
    // ── Sign text - centered 1× font, one line per sign ──────────────────────
    //
    // Signs display their full short name, centered horizontally and vertically.
    // Using standard 1× 8×8 font - reliable and readable.
    //
    // Sign pixel centres and text:
    //   A: centre (230,430), text "A-RANGE" (7 chars=56px), start x=202, y=426
    //   B: centre (410,392), text "B-TIME"  (6 chars=48px), start x=386, y=388
    //   C: centre (265,354), text "C-PRIME" (7 chars=56px), start x=237, y=350
    //   D: centre (370,320), text "D-TEST"  (6 chars=48px), start x=346, y=316
    //
    // Each char is 8px wide, row selected by v_cnt[2:0] within the 8px height.

    wire sign_a_txt = on_sign_a && (h_cnt>=202)&&(h_cnt<=257)&&(v_cnt>=426)&&(v_cnt<=433);
    wire sign_b_txt = on_sign_b && (h_cnt>=386)&&(h_cnt<=433)&&(v_cnt>=388)&&(v_cnt<=395);
    wire sign_c_txt = on_sign_c && (h_cnt>=237)&&(h_cnt<=292)&&(v_cnt>=350)&&(v_cnt<=357);
    wire sign_d_txt = on_sign_d && (h_cnt>=346)&&(h_cnt<=393)&&(v_cnt>=316)&&(v_cnt<=323);

    wire sign_txt_active = sign_a_txt || sign_b_txt || sign_c_txt || sign_d_txt;

    // Character index within each sign's text
    wire [2:0] sign_char_idx =
        sign_a_txt ? (h_cnt - 10'd202) >> 3 :
        sign_b_txt ? (h_cnt - 10'd386) >> 3 :
        sign_c_txt ? (h_cnt - 10'd237) >> 3 :
                     (h_cnt - 10'd346) >> 3;

    reg [7:0] sign_char_out;
    always @(*) begin
        sign_char_out = 8'h20;
        if (sign_a_txt) case (sign_char_idx)
            0:sign_char_out="A"; 1:sign_char_out="-"; 2:sign_char_out="R";
            3:sign_char_out="A"; 4:sign_char_out="N"; 5:sign_char_out="G"; 6:sign_char_out="E";
            default: sign_char_out=8'h20;
        endcase
        else if (sign_b_txt) case (sign_char_idx)
            0:sign_char_out="B"; 1:sign_char_out="-"; 2:sign_char_out="T";
            3:sign_char_out="I"; 4:sign_char_out="M"; 5:sign_char_out="E";
            default: sign_char_out=8'h20;
        endcase
        else if (sign_c_txt) case (sign_char_idx)
            0:sign_char_out="C"; 1:sign_char_out="-"; 2:sign_char_out="P";
            3:sign_char_out="R"; 4:sign_char_out="I"; 5:sign_char_out="M"; 6:sign_char_out="E";
            default: sign_char_out=8'h20;
        endcase
        else if (sign_d_txt) case (sign_char_idx)
            0:sign_char_out="D"; 1:sign_char_out="-"; 2:sign_char_out="T";
            3:sign_char_out="E"; 4:sign_char_out="S"; 5:sign_char_out="T";
            default: sign_char_out=8'h20;
        endcase
    end

    // Font row and column - standard 1× (no scaling)
    wire [2:0] sign_font_row_out = v_cnt[2:0];
    wire [2:0] sign_col_px_out   = h_cnt[2:0];

    // =========================================================================
    // BCD double-dabble - primary
    // =========================================================================
    reg [31:0] bcd_in, bcd_in_r;
    reg [39:0] bcd_out;
    integer bi;
    always @(posedge clk_25MHz) bcd_in_r <= bcd_in;
    always @(*) begin : BCD1
        bcd_out=0;
        for(bi=31;bi>=0;bi=bi-1)begin
            if(bcd_out[ 3: 0]>=5)bcd_out[ 3: 0]=bcd_out[ 3: 0]+3;
            if(bcd_out[ 7: 4]>=5)bcd_out[ 7: 4]=bcd_out[ 7: 4]+3;
            if(bcd_out[11: 8]>=5)bcd_out[11: 8]=bcd_out[11: 8]+3;
            if(bcd_out[15:12]>=5)bcd_out[15:12]=bcd_out[15:12]+3;
            if(bcd_out[19:16]>=5)bcd_out[19:16]=bcd_out[19:16]+3;
            if(bcd_out[23:20]>=5)bcd_out[23:20]=bcd_out[23:20]+3;
            if(bcd_out[27:24]>=5)bcd_out[27:24]=bcd_out[27:24]+3;
            if(bcd_out[31:28]>=5)bcd_out[31:28]=bcd_out[31:28]+3;
            if(bcd_out[35:32]>=5)bcd_out[35:32]=bcd_out[35:32]+3;
            if(bcd_out[39:36]>=5)bcd_out[39:36]=bcd_out[39:36]+3;
            bcd_out={bcd_out[38:0],bcd_in_r[bi]};
        end
    end
    function [7:0] dig; input [3:0] o;
        case(o) 0:dig=8'h30+bcd_out[39:36]; 1:dig=8'h30+bcd_out[35:32];
                2:dig=8'h30+bcd_out[31:28]; 3:dig=8'h30+bcd_out[27:24];
                4:dig=8'h30+bcd_out[23:20]; 5:dig=8'h30+bcd_out[19:16];
                6:dig=8'h30+bcd_out[15:12]; 7:dig=8'h30+bcd_out[11:8];
                8:dig=8'h30+bcd_out[7:4];   9:dig=8'h30+bcd_out[3:0];
                default:dig=8'h20; endcase endfunction

    // BCD #2 - right grass primes
    reg [31:0] bcd2_in, bcd2_in_r;
    reg [39:0] bcd2_out;
    integer bi2;
    always @(posedge clk_25MHz) bcd2_in_r <= bcd2_in;
    always @(*) begin : BCD2
        bcd2_out=0;
        for(bi2=31;bi2>=0;bi2=bi2-1)begin
            if(bcd2_out[ 3: 0]>=5)bcd2_out[ 3: 0]=bcd2_out[ 3: 0]+3;
            if(bcd2_out[ 7: 4]>=5)bcd2_out[ 7: 4]=bcd2_out[ 7: 4]+3;
            if(bcd2_out[11: 8]>=5)bcd2_out[11: 8]=bcd2_out[11: 8]+3;
            if(bcd2_out[15:12]>=5)bcd2_out[15:12]=bcd2_out[15:12]+3;
            if(bcd2_out[19:16]>=5)bcd2_out[19:16]=bcd2_out[19:16]+3;
            if(bcd2_out[23:20]>=5)bcd2_out[23:20]=bcd2_out[23:20]+3;
            if(bcd2_out[27:24]>=5)bcd2_out[27:24]=bcd2_out[27:24]+3;
            if(bcd2_out[31:28]>=5)bcd2_out[31:28]=bcd2_out[31:28]+3;
            if(bcd2_out[35:32]>=5)bcd2_out[35:32]=bcd2_out[35:32]+3;
            if(bcd2_out[39:36]>=5)bcd2_out[39:36]=bcd2_out[39:36]+3;
            bcd2_out={bcd2_out[38:0],bcd2_in_r[bi2]};
        end
    end
    function [7:0] dig2; input [3:0] o;
        case(o) 0:dig2=8'h30+bcd2_out[39:36]; 1:dig2=8'h30+bcd2_out[35:32];
                2:dig2=8'h30+bcd2_out[31:28]; 3:dig2=8'h30+bcd2_out[27:24];
                4:dig2=8'h30+bcd2_out[23:20]; 5:dig2=8'h30+bcd2_out[19:16];
                6:dig2=8'h30+bcd2_out[15:12]; 7:dig2=8'h30+bcd2_out[11:8];
                8:dig2=8'h30+bcd2_out[7:4];   9:dig2=8'h30+bcd2_out[3:0];
                default:dig2=8'h20; endcase endfunction

    // =========================================================================
    // BCD mux - use registered sec values, never raw divides
    // =========================================================================
    always @(*) begin
        case (row)
            6'd4:  bcd_in = inp_q;
            6'd6:  bcd_in = mn_q;
            6'd8:  bcd_in = tgt_q;
            6'd10: bcd_in = dur_sec_q;   // seconds (registered)
            6'd13: bcd_in = cnt_q;
            6'd15: bcd_in = el_sec_q;    // seconds (registered)
            6'd22: bcd_in = chk_q;
            6'd25: bcd_in = cyc_hi_q;   // cycle count high 32 bits
            6'd26: bcd_in = cyc_lo_q;   // cycle count low  32 bits
            6'd37: bcd_in=hp[0];  6'd39: bcd_in=hp[1];
            6'd41: bcd_in=hp[2];  6'd43: bcd_in=hp[3];
            6'd45: bcd_in=hp[4];  6'd47: bcd_in=hp[5];
            6'd49: bcd_in=hp[6];  6'd51: bcd_in=hp[7];
            6'd53: bcd_in=hp[8];  6'd55: bcd_in=hp[9];
            default: bcd_in=32'd0;
        endcase
    end
    always @(*) begin
        case (row)
            6'd37: bcd2_in=hp[10]; 6'd39: bcd2_in=hp[11];
            6'd41: bcd2_in=hp[12]; 6'd43: bcd2_in=hp[13];
            6'd45: bcd2_in=hp[14]; 6'd47: bcd2_in=hp[15];
            6'd49: bcd2_in=hp[16]; 6'd51: bcd2_in=hp[17];
            6'd53: bcd2_in=hp[18]; 6'd55: bcd2_in=hp[19];
            default: bcd2_in=32'd0;
        endcase
    end

    // =========================================================================
    // State name - row 2 value field
    // Shows full mode description when in that mode.
    // =========================================================================
    reg [7:0] sname;
    always @(*) begin
        sname = 8'h20;
        case (st_q)
            // IDLE
            4'd0: case(col-40)
                0:sname="I";1:sname="D";2:sname="L";3:sname="E";
                default:sname=8'h20; endcase
            // INPUT A / RUN A / DONE A → "Primes in Range" → "RANGE"
            4'd1,4'd2,4'd5: case(col-40)
                0:sname="R";1:sname="A";2:sname="N";3:sname="G";4:sname="E";
                default:sname=8'h20; endcase
            // INPUT B / RUN B → "TIME"
            4'd3,4'd6: case(col-40)
                0:sname="T";1:sname="I";2:sname="M";3:sname="E";
                default:sname=8'h20; endcase
            // INPUT C / RUN C → "PRIME?"
            4'd4,4'd7: case(col-40)
                0:sname="P";1:sname="R";2:sname="I";3:sname="M";4:sname="E";5:sname="?";
                default:sname=8'h20; endcase
            // RUN D → "TESTING"
            4'd8: case(col-40)
                0:sname="T";1:sname="E";2:sname="S";3:sname="T";4:sname="I";5:sname="N";6:sname="G";
                default:sname=8'h20; endcase
            // DONE
            4'd9: case(col-40)
                0:sname="D";1:sname="O";2:sname="N";3:sname="E";
                default:sname=8'h20; endcase
            default: sname="?";
        endcase
    end

    // =========================================================================
    // Colour palette
    // =========================================================================
    localparam [11:0]
        C_LBL = 12'hEEF,
        C_CYN = 12'h0FF,
        C_YLW = 12'hFF4,
        C_GRN = 12'h0F6,
        C_RED = 12'hF44,
        C_ORG = 12'hFB2,
        C_BLU = 12'h8DF,
        C_WHT = 12'hFFF,
        C_BUSH= 12'h181;

    // =========================================================================
    // Sky text
    // =========================================================================
    reg [7:0]  sky_char;
    reg [11:0] sky_fg;
    reg        sky_on;

    wire in_num10  = (col>=7'd40 && col<=7'd49);
    wire in_num_el = (col>=7'd41 && col<=7'd50);

    always @(*) begin
        sky_char=8'h20; sky_fg=C_WHT; sky_on=1'b0;

        if (in_sky) begin
            // Row 2: STATE / MODE NAME
            if (row==6'd2) begin sky_on=1;
                case(col)
                    33:begin sky_char="S";sky_fg=C_LBL;end 34:begin sky_char="T";sky_fg=C_LBL;end
                    35:begin sky_char="A";sky_fg=C_LBL;end 36:begin sky_char="T";sky_fg=C_LBL;end
                    37:begin sky_char="E";sky_fg=C_LBL;end 38:begin sky_char=":";sky_fg=C_LBL;end
                    default: if(col>=40&&col<=47)begin sky_char=sname;
                        if(st_q==4'd9)     sky_fg=C_GRN;
                        else if(st_q>=4'd5)sky_fg=C_YLW;
                        else               sky_fg=C_BLU;
                    end else sky_on=0;
                endcase
            end
            // Row 4: INPUT
            else if (row==6'd4) begin
                case(col)
                    33:begin sky_char="I";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="N";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="P";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="U";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char="T";sky_fg=C_LBL;sky_on=1;end 38:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_CYN;sky_on=1;end
                endcase
            end
            // Row 6: MIN
            else if (row==6'd6) begin
                case(col)
                    33:begin sky_char="M";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="I";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="N";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_CYN;sky_on=1;end
                endcase
            end
            // Row 8: MAX
            else if (row==6'd8) begin
                case(col)
                    33:begin sky_char="M";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="A";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="X";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_CYN;sky_on=1;end
                endcase
            end
            // Row 10: TIME (seconds)
            else if (row==6'd10) begin
                case(col)
                    33:begin sky_char="T";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="I";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="M";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_CYN;sky_on=1;end
                endcase
            end
            // Row 13: COUNT
            else if (row==6'd13) begin
                case(col)
                    33:begin sky_char="C";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="O";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="U";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="N";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char="T";sky_fg=C_LBL;sky_on=1;end 38:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_YLW;sky_on=1;end
                endcase
            end
            // Row 15: ELAPSED (seconds)
            else if (row==6'd15) begin
                case(col)
                    33:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="L";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="A";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="P";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char="S";sky_fg=C_LBL;sky_on=1;end 38:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end
                    39:begin sky_char="D";sky_fg=C_LBL;sky_on=1;end 40:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    52:begin sky_char="S";sky_fg=C_LBL;sky_on=1;end
                    53:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end
                    54:begin sky_char="C";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num_el)begin sky_char=dig(col-41);sky_fg=C_ORG;sky_on=1;end
                endcase
            end
            // Row 17: PRIME YES/NO
            else if (row==6'd17) begin
                case(col)
                    33:begin sky_char="P";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="R";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="I";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="M";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end 38:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(st_q==4'd9)begin
                        if(res_q)begin
                            if(col==40)begin sky_char="Y";sky_fg=C_GRN;sky_on=1;end
                            else if(col==41)begin sky_char="E";sky_fg=C_GRN;sky_on=1;end
                            else if(col==42)begin sky_char="S";sky_fg=C_GRN;sky_on=1;end
                        end else begin
                            if(col==40)begin sky_char="N";sky_fg=C_RED;sky_on=1;end
                            else if(col==41)begin sky_char="O";sky_fg=C_RED;sky_on=1;end
                        end
                    end
                endcase
            end
            // Row 20: MODE D result - ONLY after tp_q or tf_q set (not while running)
            else if (row==6'd20) begin
                case(col)
                    33:begin sky_char="M";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="O";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="D";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char=" ";sky_fg=C_LBL;sky_on=1;end 38:begin sky_char="D";sky_fg=C_LBL;sky_on=1;end
                    39:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(col>=41&&col<=46)begin sky_on=1;
                        if(tp_q)begin sky_fg=C_GRN;   // PASSED - only when tp_q set
                            case(col) 41:sky_char="P";42:sky_char="A";43:sky_char="S";
                                      44:sky_char="S";45:sky_char="E";46:sky_char="D";
                                      default:sky_char=8'h20; endcase
                        end else if(tf_q)begin sky_fg=C_RED;
                            case(col) 41:sky_char="F";42:sky_char="A";43:sky_char="I";
                                      44:sky_char="L";45:sky_char="E";46:sky_char="D";
                                      default:sky_char=8'h20; endcase
                        end else begin
                            if(col==41)begin sky_char="-";sky_fg=C_LBL;end else sky_on=0;
                        end
                    end
                endcase
            end
            // Row 22: MODE D checked count
            else if (row==6'd22) begin
                case(col)
                    33:begin sky_char="C";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="O";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="U";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char="N";sky_fg=C_LBL;sky_on=1;end
                    37:begin sky_char="T";sky_fg=C_LBL;sky_on=1;end 38:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin
                        sky_char=dig(col-40);
                        sky_fg = tp_q ? C_GRN : (tf_q ? C_RED : C_YLW);
                        sky_on=1;
                    end
                endcase
            end

            // Row 25: CYCLES (high 32 bits) - shown after DONE
            // Row 26: CYCLES (low  32 bits)
            // Format: "CYCLES HI: xxxxxxxxxx"
            //         "       LO: xxxxxxxxxx"
            else if (row==6'd25) begin
                case(col)
                    27:begin sky_char="C";sky_fg=C_LBL;sky_on=1;end 28:begin sky_char="Y";sky_fg=C_LBL;sky_on=1;end
                    29:begin sky_char="C";sky_fg=C_LBL;sky_on=1;end 30:begin sky_char="L";sky_fg=C_LBL;sky_on=1;end
                    31:begin sky_char="E";sky_fg=C_LBL;sky_on=1;end 32:begin sky_char="S";sky_fg=C_LBL;sky_on=1;end
                    33:begin sky_char=" ";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="H";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="I";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_CYN;sky_on=1;end
                endcase
            end
            else if (row==6'd26) begin
                case(col)
                    33:begin sky_char=" ";sky_fg=C_LBL;sky_on=1;end 34:begin sky_char="L";sky_fg=C_LBL;sky_on=1;end
                    35:begin sky_char="O";sky_fg=C_LBL;sky_on=1;end 36:begin sky_char=":";sky_fg=C_LBL;sky_on=1;end
                    default: if(in_num10)begin sky_char=dig(col-40);sky_fg=C_CYN;sky_on=1;end
                endcase
            end
        end
    end

    // =========================================================================
    // Grass primes - pseudo-random scatter, odd rows 37..55 only
    // =========================================================================
    wire [4:0] row_idx = (row - 6'd37) >> 1;
    wire valid_grass_row = (row >= 6'd37) && (row <= 6'd55) && (row[0] == 1'b1);

    wire [4:0] lg_prime_idx = (row_idx * 5'd13) % 5'd20;
    wire [4:0] rg_prime_idx = ((row_idx + 5'd10) * 5'd13) % 5'd20;

    wire [6:0] lg_col_off = (lg_prime_idx * 7'd5 + lg_prime_idx * lg_prime_idx) % 7'd13;
    wire [6:0] rg_col_off = (rg_prime_idx * 7'd5 + rg_prime_idx * rg_prime_idx) % 7'd13;

    wire [6:0] lg_c_start = lg_col_off;
    wire [6:0] lg_c_end   = lg_col_off + 7'd9;
    wire [6:0] rg_c_end   = 7'd79 - rg_col_off;
    wire [6:0] rg_c_start = rg_c_end - 7'd9;

    wire [9:0] grass_road_hw = 10'd10 + ({4'd0,row} * 10'd8) - 10'd280;
    wire [6:0] grass_road_lc = (10'd320 - grass_road_hw) >> 3;
    wire [6:0] grass_road_rc = (10'd320 + grass_road_hw + 10'd7) >> 3;

    wire on_lg = valid_grass_row && on_left_grass
                 && (col >= lg_c_start) && (col <= lg_c_end)
                 && (lg_c_end < grass_road_lc);

    wire on_rg = valid_grass_row && on_right_grass
                 && (col >= rg_c_start) && (col <= rg_c_end)
                 && (rg_c_start > grass_road_rc);

    // =========================================================================
    // Font ROM - one instance, muxed
    // =========================================================================
    wire [7:0] font_char_in = sign_txt_active  ? sign_char_out :
                               on_lg            ? dig(col - lg_c_start) :
                               on_rg            ? dig2(col - rg_c_start) :
                                                   sky_char;

    wire [2:0] font_row_in = sign_txt_active ? sign_font_row_out : v_cnt[2:0];

    wire [7:0] font_pix;
    font_rom font_inst (
        .char_code (font_char_in),
        .row       (font_row_in),
        .pixels    (font_pix)
    );

    wire pix_on = sign_txt_active ? font_pix[7 - sign_col_px_out] :
                                    font_pix[7 - h_cnt[2:0]];

    // =========================================================================
    // Pixel compositor
    // =========================================================================
    wire [3:0] bg_r4=bg_rgb[11:8], bg_g4=bg_rgb[7:4], bg_b4=bg_rgb[3:0];

    always @(posedge clk_25MHz or negedge rst_n) begin
        if (!rst_n) begin vga_r<=0;vga_g<=0;vga_b<=0;
        end else if (!video_on) begin vga_r<=0;vga_g<=0;vga_b<=0;
        end else if (sprite_on) begin
            vga_r<=sprite_rgb[11:8]; vga_g<=sprite_rgb[7:4]; vga_b<=sprite_rgb[3:0];
        end else if (on_sign_border) begin
            vga_r<=4'hF; vga_g<=4'hF; vga_b<=4'hF;
        end else if (sign_txt_active && pix_on) begin
            vga_r<=4'hF; vga_g<=4'hF; vga_b<=4'hF;   // white text on sign
        end else if (on_any_sign) begin
            vga_r<=sign_col[11:8]; vga_g<=sign_col[7:4]; vga_b<=sign_col[3:0];
        end else if ((on_lg||on_rg) && pix_on) begin
            vga_r<=C_BUSH[11:8]; vga_g<=C_BUSH[7:4]; vga_b<=C_BUSH[3:0];
        end else if (in_sky && sky_on && pix_on) begin
            vga_r<=sky_fg[11:8]; vga_g<=sky_fg[7:4]; vga_b<=sky_fg[3:0];
        end else begin
            vga_r<=bg_r4; vga_g<=bg_g4; vga_b<=bg_b4;
        end
    end

endmodule