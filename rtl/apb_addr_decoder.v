//==============================================================================
// Module      : apb_addr_decoder
// Project     : Modular 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Parameterized APB peripheral address decoder mapping upper
//               peripheral aperture slices HADDR[13:12] to one-hot PSEL lines
//               and muxing the selected peripheral's PRDATA, PREADY, PSLVERR.
//==============================================================================

`timescale 1ns/1ps

module apb_addr_decoder #(
    parameter NUM_SLAVES = 4
) (
    input  wire [SLV_BITS-1:0]         slv_sel,
    input  wire                        psel_en,
    input  wire [NUM_SLAVES*32-1:0]    PRDATA_BUS,
    input  wire [NUM_SLAVES-1:0]       PREADY_BUS,
    input  wire [NUM_SLAVES-1:0]       PSLVERR_BUS,

    output reg  [NUM_SLAVES-1:0]       PSEL,
    output reg  [31:0]                 mux_prdata,
    output reg                         mux_pready,
    output reg                         mux_pslverr
);
    localparam SLV_BITS = (NUM_SLAVES <= 1) ? 1 : $clog2(NUM_SLAVES);

    integer i;
    always @(*) begin
        PSEL        = {NUM_SLAVES{1'b0}};
        mux_prdata  = 32'h0000_0000;
        mux_pready  = 1'b1;
        mux_pslverr = 1'b0;

        if (psel_en) begin
            for (i = 0; i < NUM_SLAVES; i = i + 1) begin
                if (slv_sel == i[SLV_BITS-1:0]) begin
                    PSEL[i]     = 1'b1;
                    mux_prdata  = PRDATA_BUS[i*32 +: 32];
                    mux_pready  = PREADY_BUS[i];
                    mux_pslverr = PSLVERR_BUS[i];
                end
            end
        end
    end

endmodule
