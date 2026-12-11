//==============================================================================
// Module      : apb_slave_bfm
// Project     : Modular 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Synthesizable-style AMBA 3 APB peripheral Bus Functional Model
//               with 64-word internal register array, programmable PREADY
//               wait states, and PSLVERR injection on out-of-range offsets.
//==============================================================================

`timescale 1ns/1ps

module apb_slave_bfm #(
    parameter SLAVE_ID    = 0,
    parameter WAIT_STATES = 0
) (
    input  wire        PCLK,
    input  wire        PRESETn,
    input  wire        PSEL,
    input  wire        PENABLE,
    input  wire        PWRITE,
    input  wire [31:0] PADDR,
    input  wire [31:0] PWDATA,

    output wire [31:0] PRDATA,
    output reg         PREADY,
    output wire        PSLVERR
);
    // 64 x 32-bit peripheral register bank (offsets 0x000..0x0FC; >=0x400 injects PSLVERR)
    reg [31:0] mem [0:63];
    reg [3:0]  wait_cnt;
    integer    k;

    wire [5:0] word_addr  = PADDR[7:2];
    wire       addr_error = (PADDR[11:8] != 4'h0);

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            PREADY   <= 1'b1;
            wait_cnt <= 4'd0;
            for (k = 0; k < 64; k = k + 1)
                mem[k] <= (SLAVE_ID << 16) | k;
        end
        else begin
            if (PSEL && !PENABLE) begin
                // Setup phase: arm wait counter
                wait_cnt <= 4'd0;
                PREADY   <= (WAIT_STATES == 0);
            end
            else if (PSEL && PENABLE) begin
                if (wait_cnt < WAIT_STATES) begin
                    wait_cnt <= wait_cnt + 4'd1;
                    PREADY   <= ((wait_cnt + 1) >= WAIT_STATES);
                end
                else begin
                    PREADY <= 1'b1;
                    if (PWRITE && !addr_error)
                        mem[word_addr] <= PWDATA;
                end
            end
            else begin
                PREADY   <= 1'b1;
                wait_cnt <= 4'd0;
            end
        end
    end

    assign PRDATA  = (PSEL && PENABLE && !PWRITE && !addr_error) ? mem[word_addr] : 32'h0000_0000;
    assign PSLVERR = (PSEL && PENABLE && PREADY) ? addr_error : 1'b0;

endmodule
