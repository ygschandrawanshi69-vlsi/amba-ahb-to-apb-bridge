//==============================================================================
// Module      : ahb2apb
// Project     : Modular 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Top-level synthesizable AMBA AHB-to-APB Bridge integrating
//               ahb_slave_if, apb_fsm, and parameterized apb_addr_decoder
//               supporting multiple APB peripherals, PREADY wait states, and
//               PSLVERR -> HRESP error propagation.
//==============================================================================

`timescale 1ns/1ps

module ahb2apb #(
    parameter NUM_SLAVES = 4
) (
    // AHB Slave Interface
    input  wire                        HCLK,
    input  wire                        HRESETn,
    input  wire                        HSELAPB,
    input  wire                        HREADY_IN,
    input  wire [1:0]                  HTRANS,
    input  wire                        HWRITE,
    input  wire [31:0]                 HADDR,
    input  wire [31:0]                 HWDATA,
    output wire                        HREADY,
    output wire                        HRESP,
    output wire [31:0]                 HRDATA,

    // APB Master Interface
    output wire [NUM_SLAVES-1:0]       PSEL,
    output wire                        PENABLE,
    output wire                        PWRITE,
    output wire [31:0]                 PADDR,
    output wire [31:0]                 PWDATA,
    input  wire [NUM_SLAVES*32-1:0]    PRDATA_BUS,
    input  wire [NUM_SLAVES-1:0]       PREADY_BUS,
    input  wire [NUM_SLAVES-1:0]       PSLVERR_BUS,
    output wire [2:0]                  FSM_STATE
);
    localparam SLV_BITS = (NUM_SLAVES <= 1) ? 1 : $clog2(NUM_SLAVES);

    wire        valid_xfer;
    wire        latch_addr_en;
    wire [31:0] haddr_reg;
    wire        hwrite_reg;
    wire        psel_en;
    wire [31:0] mux_prdata;
    wire        mux_pready;
    wire        mux_pslverr;
    wire        fsm_hreadyout;
    wire        err_resp;

    ahb_slave_if u_ahb_slave (
        .HCLK          (HCLK),
        .HRESETn       (HRESETn),
        .HSELAPB       (HSELAPB),
        .HREADY_IN     (HREADY_IN),
        .HTRANS        (HTRANS),
        .HWRITE        (HWRITE),
        .HADDR         (HADDR),
        .fsm_hreadyout (fsm_hreadyout),
        .latch_addr_en (latch_addr_en),
        .apb_prdata    (mux_prdata),
        .apb_pslverr   (err_resp),
        .valid_xfer    (valid_xfer),
        .haddr_reg     (haddr_reg),
        .hwrite_reg    (hwrite_reg),
        .HREADY        (HREADY),
        .HRESP         (HRESP),
        .HRDATA        (HRDATA)
    );

    apb_fsm u_apb_fsm (
        .HCLK          (HCLK),
        .HRESETn       (HRESETn),
        .valid_xfer    (valid_xfer),
        .HWRITE        (HWRITE),
        .HADDR         (HADDR),
        .HWDATA        (HWDATA),
        .haddr_reg     (haddr_reg),
        .hwrite_reg    (hwrite_reg),
        .mux_pready    (mux_pready),
        .mux_pslverr   (mux_pslverr),
        .state_dbg     (FSM_STATE),
        .latch_addr_en (latch_addr_en),
        .psel_en       (psel_en),
        .PENABLE       (PENABLE),
        .PWRITE        (PWRITE),
        .PADDR         (PADDR),
        .PWDATA        (PWDATA),
        .fsm_hreadyout (fsm_hreadyout),
        .err_resp      (err_resp)
    );

    apb_addr_decoder #(
        .NUM_SLAVES(NUM_SLAVES)
    ) u_apb_dec (
        .slv_sel     (PADDR[12 +: SLV_BITS]),
        .psel_en     (psel_en),
        .PRDATA_BUS  (PRDATA_BUS),
        .PREADY_BUS  (PREADY_BUS),
        .PSLVERR_BUS (PSLVERR_BUS),
        .PSEL        (PSEL),
        .mux_prdata  (mux_prdata),
        .mux_pready  (mux_pready),
        .mux_pslverr (mux_pslverr)
    );

endmodule
