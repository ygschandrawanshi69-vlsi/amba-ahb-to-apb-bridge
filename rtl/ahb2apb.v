//==============================================================================
// Module      : ahb2apb
// Project     : 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Synthesizable AMBA 2.0 AHB-slave to APB-master bridge with an
//               8-state FSM handling pipelined AHB transfers, wait-state insertion
//               via HREADY, OKAY HRESP generation, and single/burst read/write.
//==============================================================================

`timescale 1ns/1ps

`define IDLE     3'b000
`define READ     3'b001
`define WWAIT    3'b010
`define WRITE    3'b011
`define WRITEP   3'b100
`define WENABLE  3'b101
`define WENABLEP 3'b110
`define RENABLE  3'b111

module ahb2apb (
    HCLK, HRESETn, HSELAPB, HADDR, HWRITE, HTRANS, HWDATA,
    HRESP, HRDATA, HREADY, PRDATA, PSEL, PENABLE, PADDR, PWRITE, PWDATA
);
    //---------------------- AHB Slave Interface ---------------------
    input  wire        HCLK;
    input  wire        HRESETn;
    input  wire        HSELAPB;
    input  wire        HWRITE;
    input  wire [1:0]  HTRANS;
    input  wire [31:0] HADDR;
    input  wire [31:0] HWDATA;
    output reg         HRESP;
    output reg         HREADY;
    output reg  [31:0] HRDATA;

    //----------------------- APB Master Interface -------------------
    input  wire [31:0] PRDATA;
    output reg         PSEL;
    output reg         PENABLE;
    output reg         PWRITE;
    output reg  [31:0] PADDR;
    output reg  [31:0] PWDATA;

    //--------------------- Internal Signals -------------------------
    reg [31:0] TMP_HADDR;
    reg [2:0]  ps, ns;
    reg        valid;
    reg        HWrite;

    always @(*) begin
        // Valid peripheral transfer when bridge selected and HTRANS is NONSEQ (2'b10) or SEQ (2'b11)
        if (HSELAPB == 1'b1 && (HTRANS == 2'b10 || HTRANS == 2'b11))
            valid = 1'b1;
        else
            valid = 1'b0;

        if (HRESETn == 1'b0)
            ns = `IDLE;

        HRESP = 1'b0; // OKAY response
    end

    always @(posedge HCLK) begin
        ps <= ns;
    end

    always @(ps) begin
        case (ps)
            `IDLE: begin
                PSEL    = 1'b0;
                PENABLE = 1'b0;
                HREADY  = 1'b1;
                if (valid == 1'b0)
                    ns = `IDLE;
                else if (valid == 1'b1 && HWRITE == 1'b0)
                    ns = `READ;
                else if (valid == 1'b1 && HWRITE == 1'b1)
                    ns = `WWAIT;
            end

            `READ: begin
                PSEL    = 1'b1;
                PADDR   = HADDR;
                PWRITE  = 1'b0;
                PENABLE = 1'b0;
                HREADY  = 1'b0;
                ns      = `RENABLE;
            end

            `WWAIT: begin
                PENABLE   = 1'b0;
                TMP_HADDR = HADDR;
                HWrite    = HWRITE;
                if (valid == 1'b0)
                    ns = `WRITE;
                else if (valid == 1'b1)
                    ns = `WRITEP;
            end

            `WRITE: begin
                PSEL    = 1'b1;
                PADDR   = TMP_HADDR;
                PWDATA  = HWDATA;
                PWRITE  = 1'b1;
                PENABLE = 1'b0;
                HREADY  = 1'b0;
                if (valid == 1'b0)
                    ns = `WENABLE;
                else if (valid == 1'b1)
                    ns = `WENABLEP;
            end

            `WRITEP: begin
                PSEL      = 1'b1;
                PADDR     = TMP_HADDR;
                PWDATA    = HWDATA;
                PWRITE    = 1'b1;
                PENABLE   = 1'b0;
                HREADY    = 1'b0;
                TMP_HADDR = HADDR;
                HWrite    = HWRITE;
                ns        = `WENABLEP;
            end

            `WENABLE: begin
                PENABLE = 1'b1;
                HREADY  = 1'b1;
                if (valid == 1'b1 && HWRITE == 1'b0)
                    ns = `READ;
                else if (valid == 1'b1 && HWRITE == 1'b1)
                    ns = `WWAIT;
                else if (valid == 1'b0)
                    ns = `IDLE;
            end

            `WENABLEP: begin
                PENABLE = 1'b1;
                HREADY  = 1'b1;
                if (valid == 1'b0 && HWrite == 1'b1)
                    ns = `WRITE;
                else if (valid == 1'b1 && HWrite == 1'b1)
                    ns = `WRITEP;
                else if (HWrite == 1'b0)
                    ns = `READ;
            end

            `RENABLE: begin
                PENABLE = 1'b1;
                HRDATA  = PRDATA;
                HREADY  = 1'b1;
                if (valid == 1'b1 && HWRITE == 1'b0)
                    ns = `READ;
                else if (valid == 1'b1 && HWRITE == 1'b1)
                    ns = `WWAIT;
                else if (valid == 1'b0)
                    ns = `IDLE;
            end
        endcase
    end

endmodule
