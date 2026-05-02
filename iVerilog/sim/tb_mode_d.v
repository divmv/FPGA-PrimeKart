`timescale 1ns / 1ps

module tb_mode_d();

    reg clk;
    reg rst_n;
    reg start;
    
    wire done;
    wire test_pass;
    wire test_fail;
    wire [31:0] test_checked;
    wire [31:0] test_our_val;
    wire [31:0] test_sd_val;
    
    wire ddr_rd_req;
    wire [26:0] ddr_rd_addr;
    reg  [31:0] ddr_rd_data;
    reg         ddr_rd_valid;

    wire sd_sclk, sd_cmd, sd_dat0;
    wire [3:0] sd_card_stat;
    wire sd_file_found;

    initial clk = 0;
    always #5 clk = ~clk;

    mode_d uut (
        .clk(clk), .rst_n(rst_n), .start(start), .done(done),
        .test_pass(test_pass), .test_fail(test_fail), .test_checked(test_checked),
        .test_our_val(test_our_val), .test_sd_val(test_sd_val),
        .ddr_rd_req(ddr_rd_req), .ddr_rd_addr(ddr_rd_addr), .ddr_rd_data(ddr_rd_data),
        .ddr_rd_valid(ddr_rd_valid), .sd_sclk(sd_sclk), .sd_cmd(sd_cmd), .sd_dat0(sd_dat0),
        .sd_card_stat(sd_card_stat), .sd_file_found(sd_file_found)
    );

    // --- DATA GENERATION CONFIG ---
    parameter NUM_TEST_VALS = 1000; 
    reg [31:0] mock_ddr [0:2000];
    reg [7:0]  mock_sd_file [0:20000];
    integer    total_sd_bytes;
    
    integer i, ddr_idx, file_idx;
    reg [31:0] current_val;
    reg [31:0] val_copy;
    reg [7:0]  digit_chars [0:9];
    integer    num_digits;

    initial begin
        for (i=0; i<=2000; i=i+1) mock_ddr[i] = 0;
        for (i=0; i<=20000; i=i+1) mock_sd_file[i] = 0;

        mock_ddr[0] = 32'd0; // Latency dummy
        ddr_idx = 1;
        file_idx = 0;
        current_val = 2; 

        for (i = 0; i < NUM_TEST_VALS; i = i + 1) begin
            current_val = current_val + ($unsigned($random) % 20000) + 1;
            mock_ddr[ddr_idx] = current_val;
            ddr_idx = ddr_idx + 1;

            val_copy = current_val;
            num_digits = 0;
            if (val_copy == 0) begin
                digit_chars[0] = 8'h30;
                num_digits = 1;
            end else begin
                while (val_copy > 0) begin
                    digit_chars[num_digits] = (val_copy % 10) + 8'h30;
                    val_copy = val_copy / 10;
                    num_digits = num_digits + 1;
                end
            end

            while (num_digits > 0) begin
                num_digits = num_digits - 1;
                mock_sd_file[file_idx] = digit_chars[num_digits];
                file_idx = file_idx + 1;
            end
            mock_sd_file[file_idx] = 8'h0A; // Newline
            file_idx = file_idx + 1;
        end
        mock_sd_file[file_idx] = 8'h41; // 'A'
        total_sd_bytes = file_idx + 1;
    end

    // --- MOCK DDR HANDSHAKE ---
    always @(posedge clk) begin
        if (!rst_n) ddr_rd_valid <= 0;
        else if (ddr_rd_req && !ddr_rd_valid) begin
            #1; // simulation delta
            ddr_rd_valid <= 1;
            ddr_rd_data <= mock_ddr[ddr_rd_addr / 8]; 
        end else if (!ddr_rd_req) ddr_rd_valid <= 0;
    end

    // --- ENHANCED LOGGING & MONITOR ---
    always @(posedge clk) begin
        // Print the first 10 matches and the last 10 matches
        if (uut.state == 4'd6 && (test_our_val == test_sd_val) && test_our_val != 0) begin
            if (test_checked < 10 || test_checked > (NUM_TEST_VALS - 5)) begin
                $display("[MATCH %0d] SD-Card(ASCII): %0d  <==>  DDR2(Binary): %0d  (Addr:%0d)", 
                          test_checked + 1, test_sd_val, test_our_val, ddr_rd_addr);
            end
            
            // Print large jumps to show the state machine handles different string lengths
            if (test_sd_val > 50000 && test_checked % 150 == 0) begin
                 $display("... State Machine successfully parsed large random jump to: %0d ...", test_sd_val);
            end

            wait(uut.state != 4'd6); 
        end
    end

    initial begin
        $dumpfile("mode_d_tb.vcd");
        $dumpvars(0, tb_mode_d);

        rst_n = 0; start = 0;
        #50; rst_n = 1; #50;
        
        $display("=================================================");
        $display("   STARTING EXTENSIVE MODE D SELF-CHECK");
        $display("   Testing %0d Numbers with Random Gaps", NUM_TEST_VALS);
        $display("=================================================");
        
        start = 1;
        wait(done == 1'b1);
        
        #50;
        $display("=================================================");
        $display(" FINAL REPORT");
        $display(" Checked: %0d / %0d", test_checked, NUM_TEST_VALS);
        if (test_pass && !test_fail && test_checked == NUM_TEST_VALS)
            $display(" RESULT: PASSED! SD-String and DDR-Binary were identical.");
        else
            $display(" RESULT: FAILED! Check waveforms for mismatch.");
        $display("=================================================");
        $finish;
    end

endmodule

// (Keep the same mock sd_file_reader module from the previous response)