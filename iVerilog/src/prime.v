`timescale 1ns / 1ps

// SIEVE OF ERATOSTHENES METHOD
// INITIAL RUN CLOCK COUNT: 2472 (yay beautiful)

module prime (
    input wire [9:0]        NumMax,
    input wire              reset,
    input wire              clk,
    output reg              Prime,
    output reg [9:0]        NumberChecked,
    output reg [9:0]        NumberofPrimesFound
);

    // States
    localparam START     = 3'd0,
               CLEAR     = 3'd1,
               FIND_NEXT = 3'd2,
               MARK_MULT = 3'd3,
               COLLECT   = 3'd4,
               DONE      = 3'd6;

    reg [2:0]  state;
    reg [1023:0] sieve; // Memory: 0 = Prime, 1 = Composite
    reg [9:0]  p;       // Current prime factor
    reg [19:0] mult;    // Current multiple being marked (20-bit to prevent overflow during calc)

    always @(posedge clk) begin
        if (reset) begin
            state <= START;
            NumberofPrimesFound <= 0;
            NumberChecked <= 0;
            Prime <= 0;
            sieve <= 0;
            p <= 2;
        end else begin
            case (state)
                START: begin
                    sieve[0] <= 1'b1; // 0 is not prime
                    sieve[1] <= 1'b1; // 1 is not prime
                    state <= FIND_NEXT;
                end

                FIND_NEXT: begin
                    // Square root optimization: if p*p > NumMax, we are done marking
                    if ((p * p) > NumMax) begin
                        NumberChecked <= 0; // Prepare for collection
                        state <= COLLECT;
                    end else if (sieve[p] == 1'b0) begin
                        // Found a prime! Start marking its multiples at p*p
                        mult <= p * p;
                        state <= MARK_MULT;
                    end else begin
                        p <= p + 1;
                    end
                end

                MARK_MULT: begin
                    if (mult <= NumMax) begin
                        sieve[mult] <= 1'b1;
                        mult <= mult + p; // Jump to next multiple
                    end else begin
                        p <= p + 1;
                        state <= FIND_NEXT;
                    end
                end

                COLLECT: begin
                    if (NumberChecked <= NumMax) begin
                        if (sieve[NumberChecked] == 1'b0) begin
                            NumberofPrimesFound <= NumberofPrimesFound + 1;
                            Prime <= 1'b1;
                        end else begin
                            Prime <= 1'b0;
                        end
                        NumberChecked <= NumberChecked + 1;
                    end else begin
                        Prime <= 1'b0;
                        state <= DONE;
                    end
                end

                DONE: state <= DONE;
            endcase
        end
    end
endmodule
