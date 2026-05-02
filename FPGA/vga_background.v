`timescale 1ns / 1ps
//
// vga_background.v  -  Road scene with perspective road, 3-D obstacles, no clouds.
//
// Perspective model (road width grows linearly from horizon down):
//   hw(y) = ROAD_BASE + (y - HORIZON)        (pixels from centre to road edge)
//
// 3-D obstacle model
//   Each obstacle repeats every OBS_PERIOD scroll rows.
//   We draw a box that has:
//     - TOP  face  : lighter shade, seen above the front face
//     - FRONT face : full colour (red / dark-grey at night)
//     - SIDE face  : darker shade (right side, for left-light assumption)
//   The box is placed at a fixed lateral fraction of the road width so it
//   shrinks naturally with perspective.  Box height is proportional to hw too.
//
module vga_background (
    input wire        clk,
    input wire [9:0]  x,
    input wire [9:0]  y,
    input wire        frame_sync,
    input wire [2:0]  mode,
    input wire        test_pass,
    input wire        test_fail,
    input wire [31:0] prime_count,
    output reg [11:0] rgb
);

    localparam HORIZON    = 10'd280;
    localparam ROAD_BASE  = 10'd10;   // half-width at the horizon
    localparam OBS_PERIOD = 10'd180;  // scroll rows between obstacles
    localparam OBS_HEIGHT = 10'd28;   // front-face height of obstacle (at bottom of screen)
    localparam OBS_DEPTH  = 10'd10;   // top-face depth (pixels)

    // --------------------------------------------------------------------------
    // Scroll counter - advances every frame, speed modulated by prime_count
    // --------------------------------------------------------------------------
    reg [31:0] scroll;
    reg        fs_prev;
    always @(posedge clk) begin
        fs_prev <= frame_sync;
        if (frame_sync && !fs_prev)
            scroll <= scroll + 2 + prime_count[2:0];
    end

    // --------------------------------------------------------------------------
    // Perspective road half-width at pixel row y
    //   hw = ROAD_BASE + (y - HORIZON)   for y >= HORIZON
    // --------------------------------------------------------------------------
    wire [9:0] depth  = (y >= HORIZON) ? (y - HORIZON) : 10'd0;
    wire [9:0] hw     = ROAD_BASE + depth;             // half road width

    wire [9:0] road_l = 10'd320 - hw;   // left  road edge x
    wire [9:0] road_r = 10'd320 + hw;   // right road edge x

    // Road edge stripe (white kerb line)
    wire on_left_kerb  = (x >= road_l) && (x < road_l + 2);
    wire on_right_kerb = (x <= road_r) && (x > road_r - 2);

    // Centre dashed line (perspective-correct: dashes every 40 scroll units)
    wire on_centre = (x >= 319) && (x <= 320) && (((y + scroll) % 40) < 20);

    // --------------------------------------------------------------------------
    // Obstacle position in the scroll dimension.
    //
    // scrolled_y = (y + scroll) mod OBS_PERIOD gives position within one period.
    // The obstacle's front face occupies scrolled_y in [0, obs_h).
    // The top face occupies scrolled_y in [-OBS_DEPTH, 0) i.e. just above.
    //
    // Lateral position: centre of obstacle = left quarter of road (fixed fraction).
    //   obs_cx = 320 - hw/2   (scales with perspective automatically)
    //   obs half-width = hw/4
    //
    // We compute everything in the "scroll-space" of each row.
    // --------------------------------------------------------------------------

    // At each row y, compute the perspective-scaled obstacle dimensions
    wire [9:0] obs_hw   = hw >> 2;           // half-width of obstacle = hw/4
    wire [9:0] obs_cx   = 10'd320 - (hw >> 1); // centre x of obstacle (left side of road)

    wire [9:0] scroll_y = (y + scroll[9:0]) % OBS_PERIOD;  // position within period

    // Front face height at this row: scale OBS_HEIGHT by depth/max_depth
    // max_depth at y=479 is 199. We scale: obs_h = (depth * OBS_HEIGHT) / 199
    // Approximation with shifts: /199 ≈ /256 * (256/199) ≈ /128 slightly easier.
    // Use: obs_h = (depth * 28) >> 7  (divide by ~4.57, similar enough for visual)
    wire [9:0] obs_fh   = (depth * 10'd28) >> 7;  // front face pixel height at this row
    wire [9:0] obs_th   = (depth * 10'd10) >> 7;  // top face depth at this row

    // Is this pixel on the obstacle front face?
    wire obs_front = (scroll_y < obs_fh) &&
                     (x > obs_cx - obs_hw) && (x < obs_cx + obs_hw);

    // Is this pixel on the obstacle top face?
    // Top face: scroll_y in [OBS_PERIOD - obs_th, OBS_PERIOD)  (the row just ABOVE the front)
    wire obs_top   = (scroll_y >= (OBS_PERIOD - obs_th)) &&
                     (x > obs_cx - obs_hw) && (x < obs_cx + obs_hw);

    // Is this pixel on the obstacle right (dark) side face?
    // Side face: same scroll_y range as front, but x in [obs_cx+obs_hw, obs_cx+obs_hw+obs_hw/2)
    wire [9:0] side_w = obs_hw >> 1;
    wire obs_side  = (scroll_y < obs_fh) &&
                     (x >= obs_cx + obs_hw) && (x < obs_cx + obs_hw + side_w);

    // --------------------------------------------------------------------------
    // Obstacle colours (mode-dependent)
    // --------------------------------------------------------------------------
    wire [11:0] obs_front_col = (mode == 3'd2) ? 12'h800 : 12'hF22;  // red / dark-red night
    wire [11:0] obs_top_col   = (mode == 3'd2) ? 12'hF44 : 12'hFAA;  // lighter top
    wire [11:0] obs_side_col  = (mode == 3'd2) ? 12'h400 : 12'h811;  // darker side

    // --------------------------------------------------------------------------
    // Road colour
    // --------------------------------------------------------------------------
    wire [11:0] road_col = (mode == 3'd2) ? 12'h111 : 12'h666;

    // --------------------------------------------------------------------------
    // Sky colours (no clouds)
    // --------------------------------------------------------------------------
    // Gradient sky: lighter near horizon, deeper blue at top
    // y=0 → 12'h26F, y=279 → 12'h8DF  (gradient in 4-bit steps every 16 rows)
    wire [3:0] sky_b = 4'hF;
    wire [3:0] sky_g = 4'h4 + y[7:4];    // 4..17 → clamp to 4..15
    wire [3:0] sky_r = (y[7:4] > 4'd8) ? (y[7:4] - 4'd8) : 4'd0;
    wire [11:0] sky_day   = {sky_r, sky_g > 4'hF ? 4'hF : sky_g, sky_b};
    wire [11:0] sky_night = 12'h001 + {8'd0, y[7:6]};   // very dark, hint of stars

    // --------------------------------------------------------------------------
    // Grass colour
    // --------------------------------------------------------------------------
    wire [11:0] grass_col = (mode == 3'd2) ? 12'h020 : 12'h3C3;

    // --------------------------------------------------------------------------
    // Compositor
    // --------------------------------------------------------------------------
    always @(*) begin
        if (y < HORIZON) begin
            // ── SKY ──────────────────────────────────────────────────────────
            if (mode == 3'd2)
                rgb = sky_night;
            else if (mode == 3'd4 && test_pass)
                rgb = (((x / 32) + (y / 32)) % 2) ? 12'hFFF : 12'h000;
            else if (mode == 3'd4 && test_fail)
                rgb = 12'hF00;
            else
                rgb = sky_day;

        end else begin
            // ── GROUND ───────────────────────────────────────────────────────
            if (x >= road_l && x <= road_r) begin
                // ── ON ROAD ──
                if (mode == 3'd3) begin
                    // Split road (Mode C)
                    rgb = (x < 320) ? 12'h040 : 12'h400;
                end else begin
                    rgb = road_col;

                    // Kerb lines
                    if (on_left_kerb || on_right_kerb) rgb = 12'hFFF;

                    // Centre dashes
                    if (on_centre) rgb = 12'hFF0;

                    // 3-D obstacle - draw in priority: side < front < top
                    if (obs_side)  rgb = obs_side_col;
                    if (obs_front) rgb = obs_front_col;
                    if (obs_top)   rgb = obs_top_col;
                end
            end else begin
                // ── GRASS ──
                rgb = grass_col;
            end
        end
    end

endmodule