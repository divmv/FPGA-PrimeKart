module joystick (
    input wire clk,          // 100MHz Nexys A7 Clock
    input wire rst_n,        // Active Low Reset
    input wire miso,         // Master In Slave Out
    output reg sck,          // SPI Clock (~1MHz)
    output reg mosi,         // Master Out Slave In
    output reg cs,           // Chip Select
    output reg [9:0] jstk_x, // 10-bit X-axis
    output reg [9:0] jstk_y, // 10-bit Y-axis
    output reg [2:0] buttons,// 3 Buttons
    output reg done          // Pulse when data is ready
);

    localparam IDLE     = 2'b00;
    localparam TRANSFER = 2'b01;
    localparam DONE     = 2'b10;
    localparam WAIT     = 2'b11;

    reg [1:0] state;
    reg [7:0] clk_cnt;
    reg [5:0] bit_cnt;
    reg [39:0] shift_reg_in;
    reg [39:0] shift_reg_out;
    reg [19:0] wait_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            {sck, cs, mosi, done} <= 4'b0100;
            bit_cnt <= 0; clk_cnt <= 0; wait_cnt <= 0;
            {jstk_x, jstk_y, buttons} <= 0;
        end else begin
            case (state)
                IDLE: begin
                    done <= 0;
                    cs <= 0; 
                    clk_cnt <= 0;
                    bit_cnt <= 0;
                    sck <= 0;
                    shift_reg_out <= 40'h0000000080; 
                    state <= TRANSFER;
                end

                TRANSFER: begin
                    if (clk_cnt == 49) begin
                        clk_cnt <= 0;
                        sck <= ~sck;
                        if (sck == 0) begin // Rising Edge
                            shift_reg_in <= {miso, shift_reg_in[39:1]};
                        end else begin // Falling Edge
                            if (bit_cnt == 39) begin
                                // Update data registers ONE CYCLE BEFORE done pulse
                                jstk_x  <= {shift_reg_in[9:8],   shift_reg_in[7:0]};
                                jstk_y  <= {shift_reg_in[25:24],  shift_reg_in[23:16]};
                                buttons <= shift_reg_in[34:32];
                                state   <= DONE;
                            end else begin
                                bit_cnt <= bit_cnt + 1;
                                shift_reg_out <= {1'b0, shift_reg_out[39:1]};
                                mosi <= shift_reg_out[0];
                            end
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1;
                    end
                end

                DONE: begin
                    cs <= 1;
                    done <= 1; // Now when done is high, jstk_x is already updated
                    state <= WAIT;
                end

                WAIT: begin
                    done <= 0;
                    if (wait_cnt == 20'h000FF) begin // Shorter for simulation
                        wait_cnt <= 0;
                        state <= IDLE;
                    end else begin
                        wait_cnt <= wait_cnt + 1;
                    end
                end
            endcase
        end
    end
endmodule