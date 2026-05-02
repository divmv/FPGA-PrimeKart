`timescale 1ns / 1ps
//
// sprite.v  -  Joystick-driven car constrained to the perspective road.
//
// The road half-width at row y is:  hw(y) = ROAD_BASE + (y - HORIZON)
// The car's centre column must satisfy:
//   320 - hw(sp_y) + CAR_HALF  <=  sp_x  <=  320 + hw(sp_y) - CAR_HALF
//
module sprite (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        vga_vs,
    input  wire [9:0]  jstk_x,
    input  wire [9:0]  jstk_y,
    input  wire [9:0]  h_count,
    input  wire [9:0]  v_count,
    input  wire [2:0]  mode,
    input  wire        test_fail,
    output reg         sprite_on,
    output reg  [11:0] sprite_rgb
);
    localparam HORIZON   = 10'd280;
    localparam ROAD_BASE = 10'd10;
    localparam CAR_HALF  = 10'd16;   // half-width of the 32-px car sprite

    reg [9:0] sp_x, sp_y;
    reg vs_prev;
    always @(posedge clk) vs_prev <= vga_vs;
    wire vs_pulse = vs_prev && !vga_vs;

    // Road boundaries at the car's current y position
    wire [9:0] car_depth  = (sp_y >= HORIZON) ? (sp_y - HORIZON) : 10'd0;
    wire [9:0] car_hw     = ROAD_BASE + car_depth;
    wire [9:0] road_left  = 10'd320 - car_hw + CAR_HALF;  // leftmost  valid sp_x
    wire [9:0] road_right = 10'd320 + car_hw - CAR_HALF;  // rightmost valid sp_x

    always @(posedge clk) begin
        if (!rst_n) begin
            sp_x <= 320;
            sp_y <= 400;
        end else if (vs_pulse && !test_fail) begin

            // ── Horizontal (steering) ────────────────────────────────────────
            if (jstk_x < 300) begin
                // Steer left - clamp to left road edge
                if (sp_x > road_left + 4)  sp_x <= sp_x - 4;
                else                        sp_x <= road_left;
            end
            if (jstk_x > 700) begin
                // Steer right - clamp to right road edge
                if (sp_x + 4 < road_right) sp_x <= sp_x + 4;
                else                        sp_x <= road_right;
            end

            // ── Vertical (accelerate / reverse) ─────────────────────────────
            if (jstk_y < 300 && sp_y > HORIZON + 20) sp_y <= sp_y - 2;
            if (jstk_y > 700 && sp_y < 460)          sp_y <= sp_y + 2;
        end
    end

    // ── Pixel rendering ──────────────────────────────────────────────────────
    // 32×32 procedural car, top-view perspective.
    // sp_x / sp_y is the car centre.
    wire signed [10:0] dx_s = {1'b0, h_count} - {1'b0, sp_x} + 11'd16;
    wire signed [10:0] dy_s = {1'b0, v_count} - {1'b0, sp_y} + 11'd16;
    wire [9:0] dx = dx_s[9:0];
    wire [9:0] dy = dy_s[9:0];

    wire in_bbox = (h_count >= (sp_x - CAR_HALF)) && (h_count < (sp_x + CAR_HALF)) &&
                   (v_count >= (sp_y - CAR_HALF)) && (v_count < (sp_y + CAR_HALF));

    always @(*) begin
        sprite_on  = 0;
        sprite_rgb = 12'h000;

        if (in_bbox) begin
            // ── Body ────────────────────────────────────────────────────────
            if (dx > 4 && dx < 28 && dy > 6 && dy < 30) begin
                sprite_on  = 1;
                sprite_rgb = 12'hF22;   // Red paint
            end
            // ── Roof / cabin top ────────────────────────────────────────────
            if (dx > 7 && dx < 25 && dy > 10 && dy < 20) begin
                sprite_on  = 1;
                sprite_rgb = 12'hC00;   // Darker red roof
            end
            // ── Windshield ───────────────────────────────────────────────────
            if (dx > 8 && dx < 24 && dy > 11 && dy < 16) begin
                sprite_on  = 1;
                sprite_rgb = 12'h0DF;   // Cyan glass
            end
            // ── Rear window ─────────────────────────────────────────────────
            if (dx > 8 && dx < 24 && dy > 17 && dy < 20) begin
                sprite_on  = 1;
                sprite_rgb = 12'h0DF;
            end
            // ── Bonnet highlight (lighter strip) ─────────────────────────────
            if (dx > 9 && dx < 23 && dy > 6 && dy < 9) begin
                sprite_on  = 1;
                sprite_rgb = 12'hF88;
            end
            // ── Boot highlight ───────────────────────────────────────────────
            if (dx > 9 && dx < 23 && dy > 26 && dy < 29) begin
                sprite_on  = 1;
                sprite_rgb = 12'hF88;
            end
            // ── Wheels (4 corners) ────────────────────────────────────────────
            if ((dx >= 2 && dx <= 6) || (dx >= 26 && dx <= 30)) begin
                if ((dy >= 8 && dy <= 13) || (dy >= 22 && dy <= 27)) begin
                    sprite_on  = 1;
                    sprite_rgb = 12'h111;   // Tyre
                end
            end
            // ── Wheel hubs ────────────────────────────────────────────────────
            if ((dx >= 3 && dx <= 5) || (dx >= 27 && dx <= 29)) begin
                if ((dy >= 9 && dy <= 12) || (dy >= 23 && dy <= 26)) begin
                    sprite_on  = 1;
                    sprite_rgb = 12'hAAA;   // Hub
                end
            end
            // ── Headlights (auto-on at night / Mode B) ───────────────────────
            if (mode == 3'd2) begin
                if ((dx >= 6 && dx <= 9) || (dx >= 23 && dx <= 26)) begin
                    if (dy >= 6 && dy <= 8) begin
                        sprite_on  = 1;
                        sprite_rgb = 12'hFF8;   // Yellow beams
                    end
                end
            end
            // ── Tail lights ──────────────────────────────────────────────────
            if ((dx >= 6 && dx <= 9) || (dx >= 23 && dx <= 26)) begin
                if (dy >= 27 && dy <= 29) begin
                    sprite_on  = 1;
                    sprite_rgb = 12'hF00;
                end
            end
        end
    end

endmodule