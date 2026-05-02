`timescale 1ns / 1ps

module primes (
    input  wire        clk,
    input  wire        rst_n,  
    input  wire        start,
    input  wire [31:0] target_max, 
    
    output reg         scratch_we,
    output reg  [31:0] scratch_addr,
    output reg         scratch_din,
    input  wire        scratch_dout,
    
    output reg         lut_we,
    output reg  [31:0] lut_addr,
    output reg  [31:0] lut_din,
    
    output reg         offset_we,
    output reg  [31:0] offset_addr,
    output reg  [31:0] offset_din,
    
    output reg         prime_valid,
    output reg  [31:0] prime_value,
    output reg  [31:0] final_lut_count,
    output reg         boot_done
);

    localparam BOOT_MAX = 1000;

    localparam IDLE         = 4'd0,
               CLEAR        = 4'd1,
               FIND_NEXT    = 4'd2,
               CHECK_PRIME  = 4'd3,
               MARK_MULT    = 4'd4,
               COLLECT_REQ  = 4'd5,
               COLLECT_SAVE = 4'd6,
               DONE         = 4'd7;

    reg [3:0]  state_ff, state_in;
    reg [31:0] p_ff, p_in;              
    reg [31:0] mult_ff, mult_in;           
    reg [31:0] clear_idx_ff, clear_idx_in;
    reg [31:0] NumberChecked_ff, NumberChecked_in;
    reg [31:0] NumberofPrimesFound_ff, NumberofPrimesFound_in;

    always @(posedge clk) begin
        if (!rst_n) begin
            state_ff               <= IDLE;
            p_ff                   <= 32'd2;
            mult_ff                <= 32'd0;
            clear_idx_ff           <= 32'd0;
            NumberChecked_ff       <= 32'd2;
            NumberofPrimesFound_ff <= 32'd0;
        end else begin
            state_ff               <= state_in;
            p_ff                   <= p_in;
            mult_ff                <= mult_in;
            clear_idx_ff           <= clear_idx_in;
            NumberChecked_ff       <= NumberChecked_in;
            NumberofPrimesFound_ff <= NumberofPrimesFound_in;
        end
    end

    // Early combinational memory address mapping prevents delta-cycle simulation races
    always @(*) begin
        if (state_ff == CLEAR)
            scratch_addr = clear_idx_ff;
        else if (state_ff == FIND_NEXT || state_ff == CHECK_PRIME)
            scratch_addr = p_ff;
        else if (state_ff == MARK_MULT)
            scratch_addr = mult_ff;
        else if (state_ff == COLLECT_REQ || state_ff == COLLECT_SAVE)
            scratch_addr = NumberChecked_ff;
        else
            scratch_addr = 32'd0;
    end

    always @(*) begin
        state_in               = state_ff;
        p_in                   = p_ff;
        mult_in                = mult_ff;
        clear_idx_in           = clear_idx_ff;
        NumberChecked_in       = NumberChecked_ff;
        NumberofPrimesFound_in = NumberofPrimesFound_ff;

        scratch_we      = 1'b0;
        scratch_din     = 1'b0;
        lut_we          = 1'b0;
        lut_addr        = 32'd0;
        lut_din         = 32'd0;
        offset_we       = 1'b0;
        offset_addr     = 32'd0;
        offset_din      = 32'd0;
        prime_valid     = 1'b0;
        prime_value     = 32'd0;
        boot_done       = 1'b0;
        final_lut_count = NumberofPrimesFound_ff;

        case (state_ff)
            IDLE: begin
                boot_done = 1'b0;
                if (start) begin
                    clear_idx_in = 32'd0;
                    state_in     = CLEAR;
                end else begin
                    state_in = state_ff;
                end
            end

            CLEAR: begin
                scratch_we   = 1'b1;
                scratch_din  = 1'b0; 
                
                if (clear_idx_ff >= BOOT_MAX) begin
                    p_in     = 32'd2;
                    state_in = FIND_NEXT;
                end else begin
                    clear_idx_in = clear_idx_ff + 1'b1;
                    state_in     = state_ff; 
                end
            end

            FIND_NEXT: begin
                state_in     = CHECK_PRIME;
            end

            CHECK_PRIME: begin
                if ((p_ff * p_ff) > BOOT_MAX) begin
                    NumberChecked_in       = 32'd2;
                    NumberofPrimesFound_in = 32'd0;
                    state_in               = COLLECT_REQ;
                end else if (scratch_dout == 1'b0) begin
                    mult_in  = p_ff * p_ff;
                    state_in = MARK_MULT;
                end else begin
                    p_in     = p_ff + 1'b1;
                    state_in = FIND_NEXT;
                end
            end

            MARK_MULT: begin
                scratch_we   = 1'b1;
                scratch_din  = 1'b1; 
                
                if ((mult_ff + p_ff) <= BOOT_MAX) begin
                    mult_in  = mult_ff + p_ff;
                    state_in = state_ff; 
                end else begin
                    p_in     = p_ff + 1'b1;
                    state_in = FIND_NEXT;
                end
            end

            COLLECT_REQ: begin
                state_in     = COLLECT_SAVE;
            end

            COLLECT_SAVE: begin
                if (scratch_dout == 1'b0) begin
                    lut_we                 = 1'b1;
                    lut_addr               = NumberofPrimesFound_ff;
                    lut_din                = NumberChecked_ff;
                    offset_we              = 1'b1;
                    offset_addr            = NumberofPrimesFound_ff;
                    offset_din             = NumberChecked_ff * NumberChecked_ff;

                    // FIX: Only assert prime_valid if it's <= our target!
                    if (NumberChecked_ff <= target_max) begin
                        prime_valid = 1'b1;
                    end else begin
                        prime_valid = 1'b0;
                    end
                    
                    prime_value            = NumberChecked_ff;
                    NumberofPrimesFound_in = NumberofPrimesFound_ff + 1'b1;
                end else begin
                    NumberofPrimesFound_in = NumberofPrimesFound_ff;
                end
                
                if (NumberChecked_ff >= BOOT_MAX) begin
                    state_in = DONE;
                end else begin
                    NumberChecked_in = NumberChecked_ff + 1'b1;
                    state_in         = COLLECT_REQ;
                end
            end

            DONE: begin
                boot_done = 1'b1;
                if (!start) begin
                    state_in = IDLE;
                end else begin
                    state_in = state_ff; 
                end
            end
            
            default: begin
                state_in               = IDLE;
                p_in                   = 32'd2;
                mult_in                = 32'd0;
                clear_idx_in           = 32'd0;
                NumberChecked_in       = 32'd2;
                NumberofPrimesFound_in = 32'd0;
            end
        endcase
    end
endmodule