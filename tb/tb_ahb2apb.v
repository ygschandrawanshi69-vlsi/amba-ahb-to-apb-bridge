//==============================================================================
// Testbench   : tb
// Project     : 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Directed verification testbench selectable via compile-time
//               defines (-D Single_Read, -D Single_Write, -D Burst_Read,
//               -D Burst_Write) with runtime pass monitoring.
//==============================================================================

`timescale 1ns/1ps

module tb;
    //---------------------- AHB Slave Interface ---------------------
    reg         HCLK, HRESETn, HSELAPB, HWRITE;
    reg  [1:0]  HTRANS;
    reg  [31:0] HADDR, HWDATA;
    wire        HRESP;
    wire [31:0] HRDATA;

    //----------------------- APB Interface --------------------------
    reg  [31:0] PRDATA;
    wire        PSEL, PENABLE, PWRITE, HREADY;
    wire [31:0] PADDR, PWDATA;

    always #1 HCLK = ~HCLK;

`ifdef Single_Read
    initial begin
        $dumpfile("Single_Read.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        //-------------------- Single Read Transfer --------------------
        HCLK    = 1'b1;
        HRESETn = 1'b0;
        PRDATA  = 32'h0;
        #2 HRESETn = 1'b1;
        HWRITE  = 1'b0;
        HSELAPB = 1'b1;
        HTRANS  = 2'b10;
        HADDR   = 32;
        #2.1 HWRITE = 1'bx;
        HSELAPB = 1'b0;
        HTRANS  = 2'bxx;
        HADDR   = 32'hxxxx_xxxx;
        #1.9 PRDATA = 16;
        #1;
        if (PSEL === 1'b1 && PENABLE === 1'b1 && PWRITE === 1'b0 && PADDR === 32'd32 && HRDATA === 32'd16)
            $display("[PASS] Single_Read: PADDR=0x%08h HRDATA=0x%08h HRESP=%b", PADDR, HRDATA, HRESP);
        else
            $display("[FAIL] Single_Read mismatch: PSEL=%b PENABLE=%b PWRITE=%b PADDR=%h HRDATA=%h", PSEL, PENABLE, PWRITE, PADDR, HRDATA);
        #1 $finish;
    end
`endif

`ifdef Single_Write
    initial begin
        $dumpfile("Single_Write.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        //-------------------- Single Write Transfer -------------------
        HCLK    = 1'b1;
        HRESETn = 1'b0;
        PRDATA  = 32'h0;
        #2 HRESETn = 1'b1;
        HWRITE  = 1'b1;
        HSELAPB = 1'b1;
        HTRANS  = 2'b10;
        HADDR   = 32'h0000_0000;
        #2 HWDATA = 32'h0000_00ff;
        HSELAPB = 1'b0;
        #0.1 HWRITE = 1'bx;
        HTRANS  = 2'bxx;
        HADDR   = 32'hxxxx_xxxx;
        #5;
        if (PSEL === 1'b1 && PENABLE === 1'b1 && PWRITE === 1'b1 && PADDR === 32'h0000_0000 && PWDATA === 32'h0000_00ff)
            $display("[PASS] Single_Write: PADDR=0x%08h PWDATA=0x%08h HRESP=%b", PADDR, PWDATA, HRESP);
        else
            $display("[FAIL] Single_Write mismatch: PSEL=%b PENABLE=%b PWRITE=%b PADDR=%h PWDATA=%h", PSEL, PENABLE, PWRITE, PADDR, PWDATA);
        #1 $finish;
    end
`endif

`ifdef Burst_Read
    initial begin
        $dumpfile("Burst_Read.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        //-------------------- Burst Read Transfer ---------------------
        HCLK    = 1'b1;
        HRESETn = 1'b0;
        PRDATA  = 32'h0;
        #2                          // IDLE -> READ
        HRESETn = 1'b1;
        HWRITE  = 1'b0;
        HSELAPB = 1'b1;
        HTRANS  = 2'b10;
        HADDR   = 32'h0000_0000;
        #2.1                        // READ State
        HTRANS  = 2'b11;
        HADDR   = 32'h0000_0100;
        #1.9                        // RENABLE State 1
        PRDATA  = 32'hFFFF_FFFF;
        #2.1
        HADDR   = 32'h0000_1000;
        #1.9                        // RENABLE State 2
        PRDATA  = 32'hFFFF_FFFB;
        #2.1
        HADDR   = 32'h0000_1100;
        #1.9                        // RENABLE State 3
        PRDATA  = 32'hFFFF_FFF8;
        #2.1
        HWRITE  = 1'bx;
        HADDR   = 32'hxxxx_xxxx;
        HTRANS  = 2'bxx;
        HSELAPB = 1'bx;
        #1.9                        // RENABLE State 4
        PRDATA  = 32'hFFFF_FFF4;
        #1;
        if (HRDATA === 32'hFFFF_FFF4 && PADDR === 32'h0000_1100)
            $display("[PASS] Burst_Read: Final Beat PADDR=0x%08h HRDATA=0x%08h", PADDR, HRDATA);
        else
            $display("[FAIL] Burst_Read mismatch: PADDR=%h HRDATA=%h", PADDR, HRDATA);
        #5 $finish;
    end
`endif

`ifdef Burst_Write
    initial begin
        $dumpfile("Burst_Write.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        //-------------------- Burst Write Transfer --------------------
        HCLK    = 1'b1;
        HRESETn = 1'b0;
        PRDATA  = 32'h0;
        #2                          // IDLE -> WWAIT
        HRESETn = 1'b1;
        HWRITE  = 1'b1;
        HSELAPB = 1'b1;
        HTRANS  = 2'b10;
        HADDR   = 32'h0000_0000;
        #2.1                        // WWAIT State
        HWDATA  = 32'h0000_000F;
        HADDR   = 32'h0000_0100;
        HTRANS  = 2'b11;
        #2                          // WRITEP State
        HWDATA  = 32'h0000_00F0;
        HADDR   = 32'h0000_1000;
        #4;                         // WENABLEP State
        HWDATA  = 32'h0000_0F00;
        HADDR   = 32'h0000_1100;
        #4
        HWDATA  = 32'h0000_F000;
        HADDR   = 32'hxxxx_xxxx;
        HWRITE  = 1'bx;
        HSELAPB = 1'bx;
        HTRANS  = 2'bxx;
        #4
        HWDATA  = 32'hxxxx_xxxx;
        if (PADDR === 32'h0000_1100 && PWDATA === 32'h0000_F000 && PWRITE === 1'b1)
            $display("[PASS] Burst_Write: Final Beat PADDR=0x%08h PWDATA=0x%08h", PADDR, PWDATA);
        else
            $display("[FAIL] Burst_Write mismatch: PADDR=%h PWDATA=%h PWRITE=%b", PADDR, PWDATA, PWRITE);
        #8 $finish;
    end
`endif

    ahb2apb DUT (
        HCLK, HRESETn, HSELAPB, HADDR, HWRITE, HTRANS, HWDATA,
        HRESP, HRDATA, HREADY, PRDATA, PSEL, PENABLE, PADDR, PWRITE, PWDATA
    );

endmodule
