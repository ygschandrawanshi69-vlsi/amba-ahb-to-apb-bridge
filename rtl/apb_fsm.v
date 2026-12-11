//==============================================================================
// Module      : apb_fsm
// Project     : Modular 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Latch-free two-process 8-state AMBA 3 APB transfer controller
//               supporting single and pipelined burst transfers, AHB backpressure
//               via HREADY, and APB slave wait-states via PREADY.
//==============================================================================

`timescale 1ns/1ps

module apb_fsm (
    input  wire        HCLK,
    input  wire        HRESETn,
    input  wire        valid_xfer,
    input  wire        HWRITE,
    input  wire [31:0] HADDR,
    input  wire [31:0] HWDATA,
    input  wire [31:0] haddr_reg,
    input  wire        hwrite_reg,
    input  wire        mux_pready,
    input  wire        mux_pslverr,

    output reg  [2:0]  state_dbg,
    output reg         latch_addr_en,
    output reg         psel_en,
    output reg         PENABLE,
    output reg         PWRITE,
    output reg  [31:0] PADDR,
    output reg  [31:0] PWDATA,
    output reg         fsm_hreadyout,
    output reg         err_resp
);
    localparam [2:0]
        ST_IDLE     = 3'b000,
        ST_READ     = 3'b001,
        ST_WWAIT    = 3'b010,
        ST_WRITE    = 3'b011,
        ST_WRITEP   = 3'b100,
        ST_WENABLE  = 3'b101,
        ST_WENABLEP = 3'b110,
        ST_RENABLE  = 3'b111;

    reg [2:0] ps, ns;

    // Sequential State Register
    always @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn)
            ps <= ST_IDLE;
        else
            ps <= ns;
    end

    // Registered APB Control/Data Outputs (Glitch-free APB bus)
    always @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            psel_en       <= 1'b0;
            PENABLE       <= 1'b0;
            PWRITE        <= 1'b0;
            PADDR         <= 32'h0000_0000;
            PWDATA        <= 32'h0000_0000;
            fsm_hreadyout <= 1'b1;
            err_resp      <= 1'b0;
        end
        else begin
            case (ns)
                ST_IDLE: begin
                    psel_en       <= 1'b0;
                    PENABLE       <= 1'b0;
                    fsm_hreadyout <= 1'b1;
                    err_resp      <= 1'b0;
                end

                ST_WWAIT: begin
                    psel_en       <= 1'b0;
                    PENABLE       <= 1'b0;
                    fsm_hreadyout <= 1'b1;
                    err_resp      <= 1'b0;
                end

                ST_READ: begin
                    psel_en       <= 1'b1;
                    PENABLE       <= 1'b0;
                    PWRITE        <= 1'b0;
                    PADDR         <= (ps == ST_WENABLEP) ? haddr_reg : HADDR;
                    fsm_hreadyout <= 1'b0;
                    err_resp      <= 1'b0;
                end

                ST_RENABLE: begin
                    psel_en       <= 1'b1;
                    PENABLE       <= 1'b1;
                    PWRITE        <= 1'b0;
                    if (ps == ST_RENABLE && mux_pready && !fsm_hreadyout) begin
                        fsm_hreadyout <= 1'b1;
                        err_resp      <= mux_pslverr;
                    end
                    else begin
                        fsm_hreadyout <= 1'b0;
                        err_resp      <= 1'b0;
                    end
                end

                ST_WRITE: begin
                    psel_en       <= 1'b1;
                    PENABLE       <= 1'b0;
                    PWRITE        <= 1'b1;
                    PADDR         <= haddr_reg;
                    PWDATA        <= HWDATA;
                    fsm_hreadyout <= 1'b0;
                    err_resp      <= 1'b0;
                end

                ST_WRITEP: begin
                    psel_en       <= 1'b1;
                    PENABLE       <= 1'b0;
                    PWRITE        <= 1'b1;
                    PADDR         <= haddr_reg;
                    PWDATA        <= HWDATA;
                    fsm_hreadyout <= 1'b0;
                    err_resp      <= 1'b0;
                end

                ST_WENABLE: begin
                    psel_en       <= 1'b1;
                    PENABLE       <= 1'b1;
                    PWRITE        <= 1'b1;
                    if (ps == ST_WENABLE && mux_pready && !fsm_hreadyout) begin
                        fsm_hreadyout <= 1'b1;
                        err_resp      <= mux_pslverr;
                    end
                    else begin
                        fsm_hreadyout <= 1'b0;
                        err_resp      <= 1'b0;
                    end
                end

                ST_WENABLEP: begin
                    psel_en       <= 1'b1;
                    PENABLE       <= 1'b1;
                    PWRITE        <= 1'b1;
                    if (ps == ST_WENABLEP && mux_pready && !fsm_hreadyout) begin
                        fsm_hreadyout <= hwrite_reg;
                        err_resp      <= mux_pslverr;
                    end
                    else begin
                        fsm_hreadyout <= 1'b0;
                        err_resp      <= 1'b0;
                    end
                end

                default: begin
                    psel_en       <= 1'b0;
                    PENABLE       <= 1'b0;
                    fsm_hreadyout <= 1'b1;
                    err_resp      <= 1'b0;
                end
            endcase
        end
    end

    // Combinational Next-State & Latch-Enable Logic
    always @(*) begin
        ns            = ps;
        latch_addr_en = 1'b0;
        state_dbg     = ps;

        case (ps)
            ST_IDLE: begin
                if (valid_xfer) begin
                    if (HWRITE) begin
                        latch_addr_en = 1'b1;
                        ns            = ST_WWAIT;
                    end
                    else begin
                        ns = ST_READ;
                    end
                end
                else begin
                    ns = ST_IDLE;
                end
            end

            ST_WWAIT: begin
                if (valid_xfer) begin
                    latch_addr_en = 1'b1;
                    ns            = ST_WRITEP;
                end
                else begin
                    ns = ST_WRITE;
                end
            end

            ST_READ: begin
                ns = ST_RENABLE;
            end

            ST_RENABLE: begin
                if (!mux_pready || !fsm_hreadyout) begin
                    ns = ST_RENABLE; // Hold APB enable until PREADY & HREADY complete
                end
                else if (valid_xfer) begin
                    if (HWRITE) begin
                        latch_addr_en = 1'b1;
                        ns            = ST_WWAIT;
                    end
                    else begin
                        ns = ST_READ;
                    end
                end
                else begin
                    ns = ST_IDLE;
                end
            end

            ST_WRITE: begin
                if (valid_xfer) begin
                    latch_addr_en = 1'b1;
                    ns            = ST_WENABLEP;
                end
                else begin
                    ns = ST_WENABLE;
                end
            end

            ST_WRITEP: begin
                ns = ST_WENABLEP;
            end

            ST_WENABLE: begin
                if (!mux_pready || !fsm_hreadyout) begin
                    ns = ST_WENABLE;
                end
                else if (valid_xfer) begin
                    if (HWRITE) begin
                        latch_addr_en = 1'b1;
                        ns            = ST_WWAIT;
                    end
                    else begin
                        ns = ST_READ;
                    end
                end
                else begin
                    ns = ST_IDLE;
                end
            end

            ST_WENABLEP: begin
                if (!mux_pready) begin
                    ns = ST_WENABLEP;
                end
                else if (hwrite_reg) begin
                    if (!fsm_hreadyout) begin
                        ns = ST_WENABLEP;
                    end
                    else if (valid_xfer) begin
                        latch_addr_en = 1'b1;
                        ns            = ST_WRITEP;
                    end
                    else begin
                        ns = ST_WRITE;
                    end
                end
                else begin
                    ns = ST_READ;
                end
            end

            default: ns = ST_IDLE;
        endcase
    end

endmodule
