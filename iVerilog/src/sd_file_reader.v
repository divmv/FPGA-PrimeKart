`timescale 1ns / 1ps

module sd_file_reader #(
    parameter FILE_NAME_LEN = 18,
    parameter FILE_NAME = "CSEE4280Primes.txt",
    parameter CLK_DIV = 3'd3
)(
    input rstn, input clk, output sdclk, inout sdcmd, input sddat0,
    output [3:0] card_stat, output card_type, output filesystem_type,
    output reg file_found, output reg outen, output reg [7:0] outbyte
);
    // These wires are just to satisfy the port list
    assign sdclk = 1'b0;
    assign card_stat = 4'b0111; // "Ready" state
    assign card_type = 1'b0;
    assign filesystem_type = 1'b0;

    reg [15:0] char_index;
    reg [7:0] delay_timer;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            file_found <= 0; outen <= 0; outbyte <= 0; char_index <= 0; delay_timer <= 0;
        end else begin
            delay_timer <= delay_timer + 1;
            outen <= 0;
            
            // Wake up after reset
            if (delay_timer == 20) file_found <= 1; 
            
            // Send one ASCII byte every 4 clock cycles 
            // We reference the array sitting in the testbench (tb_mode_d)
            if (file_found && char_index < tb_mode_d.total_sd_bytes && delay_timer % 4 == 0) begin
                outen <= 1;
                outbyte <= tb_mode_d.mock_sd_file[char_index];
                char_index <= char_index + 1;
            end
        end
    end
endmodule