`timescale 1ns / 1ps

/**
 * Module: font_rom
 * Provides pixel data for a VGA UI character generator.
 * Supports A-Z, 0-9, and various symbols.
 */
module font_rom (
    // Converted to ANSI
    input  logic [7:0] char_code,
    input  logic [2:0] row,
    output logic [7:0] pixels
);

    // Combinational block for ROM look-up logic
    always_comb begin
        case (char_code)
            // ---- Numbers 0-9 ----
            8'h30: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h4A; 3:pixels=8'h52; 4:pixels=8'h62; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h31: case(row) 0:pixels=8'h18; 1:pixels=8'h28; 2:pixels=8'h08; 3:pixels=8'h08; 4:pixels=8'h08; 5:pixels=8'h08; 6:pixels=8'h3E; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h32: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h02; 3:pixels=8'h0C; 4:pixels=8'h30; 5:pixels=8'h40; 6:pixels=8'h7E; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h33: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h02; 3:pixels=8'h1C; 4:pixels=8'h02; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h34: case(row) 0:pixels=8'h0C; 1:pixels=8'h14; 2:pixels=8'h24; 3:pixels=8'h44; 4:pixels=8'h7E; 5:pixels=8'h04; 6:pixels=8'h04; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h35: case(row) 0:pixels=8'h7E; 1:pixels=8'h40; 2:pixels=8'h7C; 3:pixels=8'h02; 4:pixels=8'h02; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h36: case(row) 0:pixels=8'h3C; 1:pixels=8'h40; 2:pixels=8'h7C; 3:pixels=8'h42; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h37: case(row) 0:pixels=8'h7E; 1:pixels=8'h02; 2:pixels=8'h04; 3:pixels=8'h08; 4:pixels=8'h10; 5:pixels=8'h20; 6:pixels=8'h20; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h38: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h3C; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase
            8'h39: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h3E; 4:pixels=8'h02; 5:pixels=8'h02; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase

            // ---- Letters A-Z ----
            8'h41: case(row) 0:pixels=8'h18; 1:pixels=8'h24; 2:pixels=8'h42; 3:pixels=8'h42; 4:pixels=8'h7E; 5:pixels=8'h42; 6:pixels=8'h42; 7:pixels=8'h00; default:pixels=8'h00; endcase // A
            8'h42: case(row) 0:pixels=8'h7C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h7C; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h7C; 7:pixels=8'h00; default:pixels=8'h00; endcase // B
            8'h43: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h40; 3:pixels=8'h40; 4:pixels=8'h40; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase // C
            8'h44: case(row) 0:pixels=8'h78; 1:pixels=8'h44; 2:pixels=8'h42; 3:pixels=8'h42; 4:pixels=8'h42; 5:pixels=8'h44; 6:pixels=8'h78; 7:pixels=8'h00; default:pixels=8'h00; endcase // D
            8'h45: case(row) 0:pixels=8'h7E; 1:pixels=8'h40; 2:pixels=8'h40; 3:pixels=8'h7C; 4:pixels=8'h40; 5:pixels=8'h40; 6:pixels=8'h7E; 7:pixels=8'h00; default:pixels=8'h00; endcase // E
            8'h46: case(row) 0:pixels=8'h7E; 1:pixels=8'h40; 2:pixels=8'h40; 3:pixels=8'h7C; 4:pixels=8'h40; 5:pixels=8'h40; 6:pixels=8'h40; 7:pixels=8'h00; default:pixels=8'h00; endcase // F
            8'h47: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h40; 3:pixels=8'h4E; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h3E; 7:pixels=8'h00; default:pixels=8'h00; endcase // G
            8'h48: case(row) 0:pixels=8'h42; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h7E; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h42; 7:pixels=8'h00; default:pixels=8'h00; endcase // H
            8'h49: case(row) 0:pixels=8'h7E; 1:pixels=8'h18; 2:pixels=8'h18; 3:pixels=8'h18; 4:pixels=8'h18; 5:pixels=8'h18; 6:pixels=8'h7E; 7:pixels=8'h00; default:pixels=8'h00; endcase // I
            8'h4A: case(row) 0:pixels=8'h0E; 1:pixels=8'h04; 2:pixels=8'h04; 3:pixels=8'h04; 4:pixels=8'h44; 5:pixels=8'h44; 6:pixels=8'h38; 7:pixels=8'h00; default:pixels=8'h00; endcase // J
            8'h4B: case(row) 0:pixels=8'h44; 1:pixels=8'h48; 2:pixels=8'h50; 3:pixels=8'h60; 4:pixels=8'h50; 5:pixels=8'h48; 6:pixels=8'h44; 7:pixels=8'h00; default:pixels=8'h00; endcase // K
            8'h4C: case(row) 0:pixels=8'h40; 1:pixels=8'h40; 2:pixels=8'h40; 3:pixels=8'h40; 4:pixels=8'h40; 5:pixels=8'h40; 6:pixels=8'h7E; 7:pixels=8'h00; default:pixels=8'h00; endcase // L
            8'h4D: case(row) 0:pixels=8'h42; 1:pixels=8'h66; 2:pixels=8'h5A; 3:pixels=8'h42; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h42; 7:pixels=8'h00; default:pixels=8'h00; endcase // M
            8'h4E: case(row) 0:pixels=8'h42; 1:pixels=8'h62; 2:pixels=8'h52; 3:pixels=8'h4A; 4:pixels=8'h46; 5:pixels=8'h42; 6:pixels=8'h42; 7:pixels=8'h00; default:pixels=8'h00; endcase // N
            8'h4F: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h42; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase // O
            8'h50: case(row) 0:pixels=8'h7C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h7C; 4:pixels=8'h40; 5:pixels=8'h40; 6:pixels=8'h40; 7:pixels=8'h00; default:pixels=8'h00; endcase // P
            8'h51: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h42; 4:pixels=8'h4A; 5:pixels=8'h44; 6:pixels=8'h3A; 7:pixels=8'h00; default:pixels=8'h00; endcase // Q
            8'h52: case(row) 0:pixels=8'h7C; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h7C; 4:pixels=8'h48; 5:pixels=8'h44; 6:pixels=8'h42; 7:pixels=8'h00; default:pixels=8'h00; endcase // R
            8'h53: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h40; 3:pixels=8'h3C; 4:pixels=8'h02; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase // S
            8'h54: case(row) 0:pixels=8'h7E; 1:pixels=8'h18; 2:pixels=8'h18; 3:pixels=8'h18; 4:pixels=8'h18; 5:pixels=8'h18; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // T
            8'h55: case(row) 0:pixels=8'h42; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h42; 4:pixels=8'h42; 5:pixels=8'h42; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase // U
            8'h56: case(row) 0:pixels=8'h42; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h42; 4:pixels=8'h42; 5:pixels=8'h24; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // V
            8'h57: case(row) 0:pixels=8'h42; 1:pixels=8'h42; 2:pixels=8'h42; 3:pixels=8'h5A; 4:pixels=8'h5A; 5:pixels=8'h66; 6:pixels=8'h42; 7:pixels=8'h00; default:pixels=8'h00; endcase // W
            8'h58: case(row) 0:pixels=8'hC6; 1:pixels=8'h6C; 2:pixels=8'h38; 3:pixels=8'h10; 4:pixels=8'h38; 5:pixels=8'h6C; 6:pixels=8'hC6; 7:pixels=8'h00; default:pixels=8'h00; endcase // X
            8'h59: case(row) 0:pixels=8'h42; 1:pixels=8'h42; 2:pixels=8'h24; 3:pixels=8'h18; 4:pixels=8'h18; 5:pixels=8'h18; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // Y
            8'h5A: case(row) 0:pixels=8'h7E; 1:pixels=8'h02; 2:pixels=8'h04; 3:pixels=8'h18; 4:pixels=8'h20; 5:pixels=8'h40; 6:pixels=8'h7E; 7:pixels=8'h00; default:pixels=8'h00; endcase // Z

            // ---- Symbols ----
            8'h20: pixels = 8'h00; // Space
            8'h21: case(row) 0:pixels=8'h18; 1:pixels=8'h18; 2:pixels=8'h18; 3:pixels=8'h18; 4:pixels=8'h18; 5:pixels=8'h00; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // !
            8'h23: case(row) 0:pixels=8'h24; 1:pixels=8'h24; 2:pixels=8'h7E; 3:pixels=8'h24; 4:pixels=8'h7E; 5:pixels=8'h24; 6:pixels=8'h24; 7:pixels=8'h00; default:pixels=8'h00; endcase // #
            8'h2D: case(row) 0:pixels=8'h00; 1:pixels=8'h00; 2:pixels=8'h00; 3:pixels=8'h7E; 4:pixels=8'h00; 5:pixels=8'h00; 6:pixels=8'h00; 7:pixels=8'h00; default:pixels=8'h00; endcase // -
            8'h2E: case(row) 0:pixels=8'h00; 1:pixels=8'h00; 2:pixels=8'h00; 3:pixels=8'h00; 4:pixels=8'h00; 5:pixels=8'h18; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // .
            8'h2F: case(row) 0:pixels=8'h02; 1:pixels=8'h04; 2:pixels=8'h08; 3:pixels=8'h10; 4:pixels=8'h20; 5:pixels=8'h40; 6:pixels=8'h80; 7:pixels=8'h00; default:pixels=8'h00; endcase // /
            8'h3A: case(row) 0:pixels=8'h00; 1:pixels=8'h18; 2:pixels=8'h18; 3:pixels=8'h00; 4:pixels=8'h00; 5:pixels=8'h18; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // :
            8'h3C: case(row) 0:pixels=8'h06; 1:pixels=8'h0C; 2:pixels=8'h18; 3:pixels=8'h30; 4:pixels=8'h18; 5:pixels=8'h0C; 6:pixels=8'h06; 7:pixels=8'h00; default:pixels=8'h00; endcase // <
            8'h3D: case(row) 0:pixels=8'h00; 1:pixels=8'h00; 2:pixels=8'h7E; 3:pixels=8'h00; 4:pixels=8'h7E; 5:pixels=8'h00; 6:pixels=8'h00; 7:pixels=8'h00; default:pixels=8'h00; endcase // =
            8'h3E: case(row) 0:pixels=8'h60; 1:pixels=8'h30; 2:pixels=8'h18; 3:pixels=8'h0C; 4:pixels=8'h18; 5:pixels=8'h30; 6:pixels=8'h60; 7:pixels=8'h00; default:pixels=8'h00; endcase // >
            8'h5F: case(row) 0:pixels=8'h00; 1:pixels=8'h00; 2:pixels=8'h00; 3:pixels=8'h00; 4:pixels=8'h00; 5:pixels=8'h00; 6:pixels=8'hFF; 7:pixels=8'h00; default:pixels=8'h00; endcase // _
            8'h7C: case(row) 0:pixels=8'h18; 1:pixels=8'h18; 2:pixels=8'h18; 3:pixels=8'h18; 4:pixels=8'h18; 5:pixels=8'h18; 6:pixels=8'h18; 7:pixels=8'h00; default:pixels=8'h00; endcase // |
            8'h28: case(row) 0:pixels=8'h0C; 1:pixels=8'h18; 2:pixels=8'h30; 3:pixels=8'h30; 4:pixels=8'h30; 5:pixels=8'h18; 6:pixels=8'h0C; 7:pixels=8'h00; default:pixels=8'h00; endcase // (
            8'h29: case(row) 0:pixels=8'h30; 1:pixels=8'h18; 2:pixels=8'h0C; 3:pixels=8'h0C; 4:pixels=8'h0C; 5:pixels=8'h18; 6:pixels=8'h30; 7:pixels=8'h00; default:pixels=8'h00; endcase // )
            8'h2C: case(row) 0:pixels=8'h00; 1:pixels=8'h00; 2:pixels=8'h00; 3:pixels=8'h00; 4:pixels=8'h00; 5:pixels=8'h18; 6:pixels=8'h18; 7:pixels=8'h10; default:pixels=8'h00; endcase // ,
            8'h3F: case(row) 0:pixels=8'h3C; 1:pixels=8'h42; 2:pixels=8'h02; 3:pixels=8'h0C; 4:pixels=8'h10; 5:pixels=8'h00; 6:pixels=8'h10; 7:pixels=8'h00; default:pixels=8'h00; endcase // ?
            8'h5B: case(row) 0:pixels=8'h3C; 1:pixels=8'h20; 2:pixels=8'h20; 3:pixels=8'h20; 4:pixels=8'h20; 5:pixels=8'h20; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase // [
            8'h5D: case(row) 0:pixels=8'h3C; 1:pixels=8'h04; 2:pixels=8'h04; 3:pixels=8'h04; 4:pixels=8'h04; 5:pixels=8'h04; 6:pixels=8'h3C; 7:pixels=8'h00; default:pixels=8'h00; endcase // ]

            // Default for case statements
            default: pixels = 8'h00;
        endcase
    end
endmodule
