`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04.04.2026 16:16:45
// Design Name: 
// Module Name: prime_segmented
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


module prime_segmented (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire [31:0] target_max,
    input  wire        boot_done,
    input  wire [31:0] lut_count_in_wire,
    
    output reg         bram_we,
    output reg  [31:0] bram_addr,
    output reg  [31:0] bram_din,
    input  wire [31:0] bram_dout,
    
    output reg  [31:0] lut_raddr,
    input  wire [31:0] lut_dout,
    
    output reg         offset_we,
    output reg  [31:0] offset_addr, 
    output reg  [31:0] offset_din,
    output reg  [31:0] offset_raddr,
    input  wire [31:0] offset_dout,
    
    output reg         prime_valid,
    output reg  [31:0] prime_value,
    output reg         done
);

    localparam WINDOW_SIZE = 8192; 

    localparam IDLE               = 5'd0,
               WAIT_BOOT          = 5'd1,
               OUTPUT_LUT_REQ     = 5'd2,
               OUTPUT_LUT_WAIT    = 5'd3,
               OUTPUT_LUT_PROCESS = 5'd4,
               SEG_INIT           = 5'd5,
               LOAD_PRIME         = 5'd6,
               LOAD_PRIME_WAIT    = 5'd7,
               LOAD_PRIME_SAVE    = 5'd8,
               ALIGN_OFFSET       = 5'd9,
               MARK_READ          = 5'd10,
               MARK_WAIT          = 5'd11,
               MARK_WRITE         = 5'd12,
               SAVE_OFFSET        = 5'd13,
               SEG_EXTRACT_REQ    = 5'd14,
               SEG_EXTRACT_WAIT   = 5'd15,
               SEG_EXTRACT_PROCESS= 5'd16,
               DONE_STATE         = 5'd17;

    reg [4:0]  state_ff, state_in;
    reg [31:0] i_ff, i_in;
    reg [31:0] lut_pointer_ff, lut_pointer_in;
    reg [31:0] current_prime_ff, current_prime_in;
    reg [31:0] current_target_ff, current_target_in;
    reg [31:0] current_idx_ff, current_idx_in;
    reg [31:0] current_window_base_ff, current_window_base_in;

    always @(posedge clk) begin
        if (!rst_n) begin
            state_ff               <= IDLE;
            i_ff                   <= 32'd0;
            lut_pointer_ff         <= 32'd0;
            current_prime_ff       <= 32'd0;
            current_target_ff      <= 32'd0;
            current_idx_ff         <= 32'd0;
            current_window_base_ff <= 32'd1000;
        end else begin
            state_ff               <= state_in;
            i_ff                   <= i_in;
            lut_pointer_ff         <= lut_pointer_in;
            current_prime_ff       <= current_prime_in;
            current_target_ff      <= current_target_in;
            current_idx_ff         <= current_idx_in;
            current_window_base_ff <= current_window_base_in;
        end
    end

    always @(*) begin
        state_in               = state_ff;
        i_in                   = i_ff;
        lut_pointer_in         = lut_pointer_ff;
        current_prime_in       = current_prime_ff;
        current_target_in      = current_target_ff;
        current_idx_in         = current_idx_ff;
        current_window_base_in = current_window_base_ff;

        bram_we      = 1'b0;
        bram_addr    = 32'd0;
        bram_din     = 32'd0;
        lut_raddr    = 32'd0;
        offset_we    = 1'b0;
        offset_addr  = 32'd0;
        offset_din   = 32'd0;
        offset_raddr = 32'd0;
        prime_valid  = 1'b0;
        prime_value  = 32'd0;
        done         = 1'b0;

        if (!start && state_ff != IDLE && state_ff != DONE_STATE) begin
            state_in = IDLE;
        end else begin
            case (state_ff)
                IDLE: begin
                    if (boot_done && start) state_in = WAIT_BOOT;
                end

                WAIT_BOOT: begin
                    current_window_base_in = 32'd1000;
                    lut_pointer_in         = 32'd0;
                    state_in = OUTPUT_LUT_REQ;
                end

                OUTPUT_LUT_REQ: begin
                    if (lut_pointer_ff < lut_count_in_wire) begin
                        lut_raddr = lut_pointer_ff;
                        state_in  = OUTPUT_LUT_WAIT;
                    end else begin
                        if (target_max > 1000) begin
                            i_in     = 32'd0;
                            state_in = SEG_INIT;
                        end else begin
                            state_in = DONE_STATE;
                        end
                    end
                end

                OUTPUT_LUT_WAIT: begin
                    lut_raddr = lut_pointer_ff;
                    state_in  = OUTPUT_LUT_PROCESS;
                end

                OUTPUT_LUT_PROCESS: begin
                    lut_raddr = lut_pointer_ff;
                    if (lut_dout <= target_max) begin
                        prime_valid    = 1'b1;
                        prime_value    = lut_dout;
                        lut_pointer_in = lut_pointer_ff + 1;
                        state_in       = OUTPUT_LUT_REQ;
                    end else begin
                        state_in = DONE_STATE;
                    end
                end

                SEG_INIT: begin
                    if (current_window_base_ff >= target_max) begin
                        state_in = DONE_STATE;
                    end else begin
                        bram_we   = 1'b1;
                        bram_addr = i_ff; 
                        bram_din  = 32'd0;
                        
                        if (i_ff < (WINDOW_SIZE / 32) - 1) begin
                            i_in = i_ff + 1;
                        end else begin
                            i_in           = 32'd0;
                            lut_pointer_in = 32'd0;
                            state_in       = LOAD_PRIME;
                        end
                    end
                end

                LOAD_PRIME: begin
                    if (lut_pointer_ff < lut_count_in_wire) begin
                        lut_raddr    = lut_pointer_ff;
                        offset_raddr = lut_pointer_ff;
                        state_in     = LOAD_PRIME_WAIT;
                    end else begin
                        i_in     = 32'd0;
                        state_in = SEG_EXTRACT_REQ;
                    end
                end

                LOAD_PRIME_WAIT: begin
                    lut_raddr    = lut_pointer_ff; 
                    offset_raddr = lut_pointer_ff; 
                    state_in     = LOAD_PRIME_SAVE; 
                end

                LOAD_PRIME_SAVE: begin
                    // THE FIX: Skip the even prime '2' so it doesn't corrupt our odd-only array!
                    if (lut_dout == 32'd2) begin
                        lut_pointer_in = lut_pointer_ff + 1;
                        state_in       = LOAD_PRIME;
                    end else begin
                        lut_raddr         = lut_pointer_ff; 
                        offset_raddr      = lut_pointer_ff; 
                        current_prime_in  = lut_dout;
                        
                        if (current_window_base_ff == 1000) begin
                            current_target_in = lut_dout * lut_dout; 
                        end else begin
                            current_target_in = offset_dout;
                        end
                        
                        state_in = ALIGN_OFFSET;
                    end
                end

                ALIGN_OFFSET: begin
                    if (current_target_ff < current_window_base_ff + 1) begin
                        current_target_in = current_target_ff + (current_prime_ff << 1);
                    end else begin
                        current_idx_in = (current_target_ff - current_window_base_ff - 1) >> 1;
                        state_in       = MARK_READ;
                    end
                end

                MARK_READ: begin
                    if (current_idx_ff < WINDOW_SIZE) begin
                        bram_we   = 1'b0;
                        bram_addr = current_idx_ff >> 5; 
                        state_in  = MARK_WAIT;
                    end else begin
                        state_in = SAVE_OFFSET;
                    end
                end

                MARK_WAIT: begin
                    bram_addr = current_idx_ff >> 5; 
                    state_in  = MARK_WRITE;
                end

                MARK_WRITE: begin
                    bram_we   = 1'b1;
                    bram_addr = current_idx_ff >> 5; 
                    bram_din  = bram_dout | (32'd1 << current_idx_ff[4:0]); 
                    
                    current_idx_in = current_idx_ff + current_prime_ff;
                    state_in       = MARK_READ;
                end

                SAVE_OFFSET: begin
                    offset_we   = 1'b1;
                    offset_addr = lut_pointer_ff;
                    offset_din  = current_window_base_ff + 1 + (current_idx_ff << 1);
                    
                    lut_pointer_in = lut_pointer_ff + 1;
                    state_in       = LOAD_PRIME;
                end

                SEG_EXTRACT_REQ: begin
                    if (i_ff < WINDOW_SIZE) begin
                        bram_addr = i_ff >> 5;
                        state_in  = SEG_EXTRACT_WAIT;
                    end else begin
                        current_window_base_in = current_window_base_ff + (WINDOW_SIZE << 1);
                        i_in                   = 32'd0;
                        state_in               = SEG_INIT;
                    end
                end

                SEG_EXTRACT_WAIT: begin
                    bram_addr = i_ff >> 5; 
                    state_in  = SEG_EXTRACT_PROCESS;
                end

                SEG_EXTRACT_PROCESS: begin
                    bram_addr = i_ff >> 5; 
                    
                    if (bram_dout == 32'hFFFF_FFFF) begin
                        i_in     = i_ff + 32;
                        state_in = SEG_EXTRACT_REQ;
                    end else begin
                        if ((bram_dout & (32'd1 << i_ff[4:0])) == 32'd0) begin
                            if ((current_window_base_ff + 1 + (i_ff << 1)) <= target_max) begin
                                prime_valid = 1'b1;
                                prime_value = current_window_base_ff + 1 + (i_ff << 1);
                            end
                        end
                        
                        if (i_ff[4:0] == 5'd31) begin
                            i_in     = i_ff + 1;
                            state_in = SEG_EXTRACT_REQ;
                        end else begin
                            i_in     = i_ff + 1;
                            state_in = SEG_EXTRACT_PROCESS;
                        end
                    end
                end

                DONE_STATE: begin
                    done = 1'b1;
                    if (!start) state_in = IDLE;
                end

                default: state_in = IDLE;
            endcase
        end
    end
endmodule