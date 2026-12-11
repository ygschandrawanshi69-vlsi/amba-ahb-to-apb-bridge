//==============================================================================
// Module      : ahb_slave_if
// Project     : Modular 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : AHB-Lite slave interface qualifying valid NONSEQ/SEQ transfers,
//               latching pipelined address/direction fields for write phases,
//               and driving HREADYOUT, HRDATA, and HRESP.
//==============================================================================

`timescale 1ns/1ps

module ahb_slave_if (
    input  wire        HCLK,
    input  wire        HRESETn,
    input  wire        HSELAPB,
    input  wire        HREADY_IN,
    input  wire [1:0]  HTRANS,
    input  wire        HWRITE,
    input  wire [31:0] HADDR,

    // Internal handshake with APB FSM & Master IF
    input  wire        fsm_hreadyout,
    input  wire        latch_addr_en,
    input  wire [31:0] apb_prdata,
    input  wire        apb_pslverr,

    output wire        valid_xfer,
    output reg  [31:0] haddr_reg,
    output reg         hwrite_reg,
    output wire        HREADY,
    output wire        HRESP,
    output wire [31:0] HRDATA
);
    // AMBA HTRANS encodings (NONSEQ = 2'b10, SEQ = 2'b11)
    localparam [1:0] HTRANS_NONSEQ = 2'b10;
    localparam [1:0] HTRANS_SEQ    = 2'b11;

    // AHB transfer is valid only when slave selected, bus ready, and NONSEQ/SEQ
    assign valid_xfer = HSELAPB && HREADY_IN &&
                        ((HTRANS == HTRANS_NONSEQ) || (HTRANS == HTRANS_SEQ));

    // Pipeline AHB address & write direction for APB setup in next data phase
    always @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            haddr_reg  <= 32'h0000_0000;
            hwrite_reg <= 1'b0;
        end
        else if (latch_addr_en) begin
            haddr_reg  <= HADDR;
            hwrite_reg <= HWRITE;
        end
    end

    assign HREADY = fsm_hreadyout;
    assign HRDATA = apb_prdata;
    assign HRESP  = apb_pslverr; // 1'b0 = OKAY, 1'b1 = ERROR

endmodule
