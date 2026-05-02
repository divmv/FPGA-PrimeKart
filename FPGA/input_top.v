`timescale 1ns / 1ps

/**
 * Module: input_top
 * Structural wrapper for keypad and joystick inputs.
 * Maps physical PMOD pins to internal logic and instantiates sub-modules.
 */
module input_top (
    input  wire        clk,
    input  wire        BTNC,              // Active-High Reset button
    
    // Physical PMOD Ports
    inout  wire [10:1] JA,                // PMOD Keypad
    inout  wire [10:1] JB,                // PMOD Joystick
    
    // Cleaned Keypad/Debouncer Outputs
    output wire [3:0]  key_val,
    output wire        key_valid,
    output wire        key_pressed_pulse,
    output wire        key_pressed_state,
    
    // Cleaned Joystick Outputs
    output wire [9:0]  jstk_x,
    output wire [9:0]  jstk_y,
    output wire [2:0]  jstk_buttons,
    output wire        jstk_done
);

    // Internal wiring
    wire [3:0] col;
    wire [3:0] row;
    wire       jstk_sck, jstk_mosi, jstk_miso, jstk_cs;
    wire       rst_n; // Dedicated wire for inverted reset

    // Logic separated from instantiation ports
    assign rst_n = ~BTNC;

    // Keypad Hardware Mapping
    PULLUP pu_col0 (.O(JA[1])); 
    PULLUP pu_col1 (.O(JA[2])); 
    PULLUP pu_col2 (.O(JA[3])); 
    PULLUP pu_col3 (.O(JA[4])); 

    assign col[3] = JA[1]; 
    assign col[2] = JA[2]; 
    assign col[1] = JA[3]; 
    assign col[0] = JA[4]; 

    assign JA[7]  = row[2]; 
    assign JA[8]  = row[1]; 
    assign JA[9]  = row[0]; 
    assign JA[10] = row[3];
    
    // Joystick Hardware Mapping
    assign JB[1] = jstk_cs;   
    assign JB[2] = jstk_mosi; 
    assign jstk_miso = JB[3]; 
    assign JB[4] = jstk_sck;  

    // Sub-Module Instantiations

    // Keypad Instantiation
    keypad keypad_inst (
        .clk(clk),                        
        .rst_n(rst_n),                    
        .col(col),
        .row(row),
        .key_val(key_val),
        .key_valid(key_valid)
    );

    // Debouncer Instantiation
    debouncer debounce_inst (
        .clk(clk),                        
        .reset(BTNC),                     
        .signal_in(key_valid),
        .pulse_out(key_pressed_pulse),
        .state_out(key_pressed_state)
    );

    // Joystick Instantiation
    joystick jstk_inst (
        .clk(clk),              
        .rst_n(rst_n),          
        .miso(jstk_miso),
        .sclk(jstk_sck),
        .mosi(jstk_mosi),
        .cs(jstk_cs),
        .jstk_x(jstk_x),
        .jstk_y(jstk_y),
        .buttons(jstk_buttons),
        .done(jstk_done)
    );

endmodule
