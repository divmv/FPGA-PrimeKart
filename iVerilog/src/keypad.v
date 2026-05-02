`timescale 1ns / 1ps

module keypad (
    input  wire clk,
    input  wire rst_n,
    input  wire [3:0] col,
    output reg  [3:0] row,
    output reg  [3:0] key_val,
    output reg  key_valid
);

    reg [19:0] scan_timer;
    wire scan_tick = (scan_timer == 20'd0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) scan_timer <= 20'd100_000;
        else if (scan_tick) scan_timer <= 20'd100_000;
        else scan_timer <= scan_timer - 1;
        // SIMULATION MODE ONLYYYYYYYYY
//        if (scan_timer >= 20'd10);
//        else if (scan_tick) scan_timer <= 20'd10;
//        else scan_timer <= scan_timer - 1;
    end

    reg [1:0] scan_state;
    reg       key_found_this_cycle;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_state <= 2'b00;
            row <= 4'b1110;
            key_val <= 4'h0;
            key_valid <= 1'b0;
            key_found_this_cycle <= 1'b0;
        end else if (scan_tick) begin
            scan_state <= scan_state + 1;
            case (scan_state + 2'd1)
                2'b00: row <= 4'b1110; // Row 0
                2'b01: row <= 4'b1101; // Row 1
                2'b10: row <= 4'b1011; // Row 2
                2'b11: row <= 4'b0111; // Row 3
            endcase

            if (scan_state == 2'b11) begin
                key_valid <= key_found_this_cycle;
                key_found_this_cycle <= 1'b0;
            end
        end else if (col != 4'b1111) begin
            key_found_this_cycle <= 1'b1;
            // Decode intersection
            case (row)
                4'b1110: begin // Row 0
                    if (col[0] == 0) key_val <= 4'h1;
                    if (col[1] == 0) key_val <= 4'h2;
                    if (col[2] == 0) key_val <= 4'h3;
                    if (col[3] == 0) key_val <= 4'hA;
                end
                4'b1101: begin // Row 1
                    if (col[0] == 0) key_val <= 4'h4;
                    if (col[1] == 0) key_val <= 4'h5;
                    if (col[2] == 0) key_val <= 4'h6;
                    if (col[3] == 0) key_val <= 4'hB;
                end
                4'b1011: begin // Row 2
                    if (col[0] == 0) key_val <= 4'h7;
                    if (col[1] == 0) key_val <= 4'h8;
                    if (col[2] == 0) key_val <= 4'h9;
                    if (col[3] == 0) key_val <= 4'hC;
                end
                4'b0111: begin // Row 3
                    if (col[0] == 0) key_val <= 4'h0;
                    if (col[1] == 0) key_val <= 4'hF;
                    if (col[2] == 0) key_val <= 4'hE;
                    if (col[3] == 0) key_val <= 4'hD;
                end
            endcase
        end
    end
endmodule