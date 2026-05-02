`timescale 1ns/1ps

module tb_joystick;
    reg clk, rst_n, miso;
    wire sck, mosi, cs, done;
    wire [9:0] jstk_x, jstk_y;
    wire [2:0] buttons;

    reg [39:0] test_data;
    reg [9:0] exp_x, exp_y;
    reg [2:0] exp_btns;
    integer i;

    joystick uut (.*);

    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("joy_run.vcd");
        $dumpvars(0, tb_joystick);
        
        rst_n = 0; miso = 0;
        #100 rst_n = 1;

        repeat (5) begin
            exp_x = $urandom % 1024;
            exp_y = $urandom % 1024;
            exp_btns = $urandom % 8;

            test_data[7:0]   = exp_x[7:0];
            test_data[15:8]  = {6'b0, exp_x[9:8]};
            test_data[23:16] = exp_y[7:0];
            test_data[31:24] = {6'b0, exp_y[9:8]};
            test_data[39:32] = {5'b0, exp_btns};

            wait(cs == 0);
            
            // First bit must be ready for first rising edge
            miso = test_data[0]; 

            for (i = 1; i < 40; i = i + 1) begin
                @(negedge sck);
                miso = test_data[i];
            end

            // THE CRITICAL FIX: Wait for done, THEN wait for clk edge
            wait(done == 1);
            @(posedge clk); 
            
            if (jstk_x === exp_x && jstk_y === exp_y && buttons === exp_btns)
                $display("[PASS] X:%d Y:%d BTN:%b", jstk_x, jstk_y, buttons);
            else
                $display("[FAIL] Exp X:%d Y:%d BTN:%b | Got X:%d Y:%d BTN:%b", 
                          exp_x, exp_y, exp_btns, jstk_x, jstk_y, buttons);
            
            wait(done == 0);
        end
        $finish;
    end
endmodule