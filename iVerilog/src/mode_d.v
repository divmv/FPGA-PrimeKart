`timescale 1ns / 1ps

module mode_d (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        start,
    output reg         done,
    output reg         test_pass,
    output reg         test_fail,
    output reg  [31:0] test_checked,
    output reg  [31:0] test_our_val,   
    output reg  [31:0] test_sd_val,    

    output reg         ddr_rd_req,
    output reg  [26:0] ddr_rd_addr,
    input  wire [31:0] ddr_rd_data,
    input  wire        ddr_rd_valid,

    output wire        sd_sclk,
    inout  wire        sd_cmd,
    input  wire        sd_dat0,
    
    output wire [3:0]  sd_card_stat,
    output wire        sd_file_found
);

    reg reader_rstn;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) reader_rstn <= 1'b0;
        else if (!start) reader_rstn <= 1'b0;
        else reader_rstn <= 1'b1;
    end

    wire file_found, outen; wire [7:0] outbyte;
    assign sd_file_found = file_found;

    sd_file_reader #(.FILE_NAME_LEN(18), .FILE_NAME("CSEE4280Primes.txt"), .CLK_DIV(3'd3)) fat32_reader (
        .rstn(reader_rstn), .clk(clk), .sdclk(sd_sclk), .sdcmd(sd_cmd), .sddat0(sd_dat0),
        .card_stat(sd_card_stat), .card_type(), .filesystem_type(),
        .file_found(file_found), .outen(outen), .outbyte(outbyte)
    );

    localparam ST_IDLE = 4'd0, ST_WAIT_FILE = 4'd1, ST_READING = 4'd2, 
               ST_DDR_REQ = 4'd3, ST_DDR_WAIT = 4'd4, ST_DDR_ACK = 4'd5, 
               ST_COMPARE = 4'd6, ST_PASS = 4'd7, ST_FAIL = 4'd8;

    reg [3:0]  state;
    reg [28:0] wait_timeout; 

    reg [7:0] fifo [0:1023];
    reg [9:0] wr_ptr, rd_ptr;
    wire fifo_empty = (wr_ptr == rd_ptr);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) wr_ptr <= 0;
        else if (state == ST_IDLE && start) wr_ptr <= 0;
        else if (outen) begin fifo[wr_ptr] <= outbyte; wr_ptr <= wr_ptr + 1; end
    end

    reg [31:0] parse_acc;
    reg [26:0] ddr_search_ptr;
    reg [7:0] char;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE; done <= 0; test_pass <= 0; test_fail <= 0;
            test_checked <= 0; test_our_val <= 0; test_sd_val <= 0;
            ddr_rd_req <= 0; ddr_rd_addr <= 0; rd_ptr <= 0; parse_acc <= 0;
            ddr_search_ptr <= 0; wait_timeout <= 0;
        end else begin
            case (state)
                ST_IDLE: begin
                    done <= 0; rd_ptr <= 0; parse_acc <= 0; ddr_search_ptr <= 0;
                    ddr_rd_req <= 0; wait_timeout <= 0;
                    if (start) begin 
                        state <= ST_WAIT_FILE;
                        test_pass <= 0; test_fail <= 0;
                        test_checked <= 0; test_our_val <= 0; test_sd_val <= 0;
                    end
                end

                ST_WAIT_FILE: begin
                    if (file_found) state <= ST_READING;
                    else begin
                        wait_timeout <= wait_timeout + 1;
                        if (wait_timeout > 29'd300_000_000) state <= ST_FAIL; 
                    end
                end

                ST_READING: begin
                    if (!fifo_empty) begin
                        char = fifo[rd_ptr];
                        rd_ptr <= rd_ptr + 1;

                        if (char == 8'h41) begin
                            // 'A' sentinel - SD card test complete
                            state <= ST_PASS;
                        end else if (char >= 8'h30 && char <= 8'h39) begin
                            // Digit - accumulate decimal number
                            parse_acc <= (parse_acc * 10) + (char - 8'h30);
                        end else if (char == 8'h0A || char == 8'h0D) begin
                            // Newline / carriage-return - commit number if non-zero
                            if (parse_acc > 0) begin
                                test_sd_val <= parse_acc;
                                state <= ST_DDR_REQ;
                            end
                        end
                    end
                end

                ST_DDR_REQ: begin
                    ddr_rd_addr <= ddr_search_ptr;
                    ddr_rd_req <= 1'b1;
                    state <= ST_DDR_WAIT;
                end

                ST_DDR_WAIT: begin
                    if (ddr_rd_valid) begin
                        test_our_val <= ddr_rd_data;
                        ddr_rd_req <= 1'b0;
                        state <= ST_DDR_ACK;
                    end
                end

                ST_DDR_ACK: begin
                    if (!ddr_rd_valid) state <= ST_COMPARE;
                end

                ST_COMPARE: begin
                    if (test_our_val == 0 && ddr_search_ptr == 0) begin
                        // FIX 2: Skip ONLY the very first latency zero
                        ddr_search_ptr <= ddr_search_ptr + 27'd8;
                        state          <= ST_DDR_REQ;
                    end else if (test_our_val == 0) begin
                        // FIX 2: If we see 0 anywhere else, memory is empty! Fail safely.
                        state <= ST_FAIL;
                    end else if (test_our_val == test_sd_val) begin
                        // Match - advance both pointers and read the next SD number
                        test_checked   <= test_checked + 1;
                        ddr_search_ptr <= ddr_search_ptr + 27'd8;  // advance DDR for next compare
                        parse_acc      <= 0;                        // clear accumulator for next SD line
                        state          <= ST_READING;
                    end else if (test_our_val != test_sd_val) begin
                        // Mismatch - fail immediately
                        state <= ST_FAIL;
                    end
                end

                ST_PASS: begin test_pass <= 1; done <= 1; if (!start) state <= ST_IDLE; end
                ST_FAIL: begin test_fail <= 1; done <= 1; if (!start) state <= ST_IDLE; end
            endcase
        end
    end
endmodule