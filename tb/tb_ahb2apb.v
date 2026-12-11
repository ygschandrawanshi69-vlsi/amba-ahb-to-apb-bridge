//==============================================================================
// Testbench   : tb_ahb2apb
// Project     : Modular 32-bit AMBA AHB-to-APB Bridge
// Author      : Yogesh Chandrawanshi (ygschandrawanshi69@gmail.com)
// Description : Self-checking SystemVerilog verification environment validating
//               4 APB slaves (with wait-state Slave 2), single R/W, burst R/W,
//               write-followed-by-read hazard handling, PSLVERR propagation,
//               and 60 randomized mixed R/W transactions against a scoreboard.
//==============================================================================

`timescale 1ns/1ps

module tb_ahb2apb;
    localparam NUM_SLAVES = 4;
    localparam CLK_PERIOD = 10; // 100 MHz

    reg                        HCLK;
    reg                        HRESETn;
    reg                        HSELAPB;
    reg  [1:0]                 HTRANS;
    reg                        HWRITE;
    reg  [31:0]                HADDR;
    reg  [31:0]                HWDATA;
    wire                       HREADY;
    wire                       HRESP;
    wire [31:0]                HRDATA;

    wire [NUM_SLAVES-1:0]      PSEL;
    wire                       PENABLE;
    wire                       PWRITE;
    wire [31:0]                PADDR;
    wire [31:0]                PWDATA;
    wire [NUM_SLAVES*32-1:0]   PRDATA_BUS;
    wire [NUM_SLAVES-1:0]      PREADY_BUS;
    wire [NUM_SLAVES-1:0]      PSLVERR_BUS;
    wire [2:0]                 FSM_STATE;

    // Scoreboard reference shadow memory: 4 slaves x 64 words
    reg [31:0] ref_mem [0:NUM_SLAVES-1][0:63];
    int        pass_cnt = 0;
    int        fail_cnt = 0;
    int        seed     = 32'h2025_0701;

    // Clock generation
    initial HCLK = 1'b0;
    always #(CLK_PERIOD/2) HCLK = ~HCLK;

    // DUT Instance
    ahb2apb #(
        .NUM_SLAVES(NUM_SLAVES)
    ) DUT (
        .HCLK        (HCLK),
        .HRESETn     (HRESETn),
        .HSELAPB     (HSELAPB),
        .HREADY_IN   (HREADY),
        .HTRANS      (HTRANS),
        .HWRITE      (HWRITE),
        .HADDR       (HADDR),
        .HWDATA      (HWDATA),
        .HREADY      (HREADY),
        .HRESP       (HRESP),
        .HRDATA      (HRDATA),
        .PSEL        (PSEL),
        .PENABLE     (PENABLE),
        .PWRITE      (PWRITE),
        .PADDR       (PADDR),
        .PWDATA      (PWDATA),
        .PRDATA_BUS  (PRDATA_BUS),
        .PREADY_BUS  (PREADY_BUS),
        .PSLVERR_BUS (PSLVERR_BUS),
        .FSM_STATE   (FSM_STATE)
    );

    // 4 APB Slaves (Slave 2 injects 2 wait states via PREADY=0)
    genvar s;
    generate
        for (s = 0; s < NUM_SLAVES; s = s + 1) begin : gen_slaves
            localparam int WS = (s == 2) ? 2 : 0;
            apb_slave_bfm #(
                .SLAVE_ID    (s),
                .WAIT_STATES (WS)
            ) u_slv (
                .PCLK    (HCLK),
                .PRESETn (HRESETn),
                .PSEL    (PSEL[s]),
                .PENABLE (PENABLE),
                .PWRITE  (PWRITE),
                .PADDR   (PADDR),
                .PWDATA  (PWDATA),
                .PRDATA  (PRDATA_BUS[s*32 +: 32]),
                .PREADY  (PREADY_BUS[s]),
                .PSLVERR (PSLVERR_BUS[s])
            );
        end
    endgenerate

    // Task: Reset DUT and Golden Model
    task automatic apply_reset();
        integer i, j;
        begin
            HRESETn = 1'b0;
            HSELAPB = 1'b0;
            HTRANS  = 2'b00;
            HWRITE  = 1'b0;
            HADDR   = 32'h0;
            HWDATA  = 32'h0;
            for (i = 0; i < NUM_SLAVES; i = i + 1)
                for (j = 0; j < 64; j = j + 1)
                    ref_mem[i][j] = (i << 16) | j;
            repeat (4) @(posedge HCLK);
            #1 HRESETn = 1'b1;
            repeat (2) @(posedge HCLK);
        end
    endtask

    // Task: Wait until HREADY == 1 on posedge
    task automatic wait_hready();
        begin
            @(posedge HCLK);
            while (!HREADY) @(posedge HCLK);
        end
    endtask

    // Task: Single AHB Write followed by idle cycle
    task automatic ahb_write(input [31:0] addr, input [31:0] data, input bit expect_err);
        integer slv;
        integer idx;
        begin
            // Address Phase
            HSELAPB = 1'b1;
            HTRANS  = 2'b10; // NONSEQ
            HWRITE  = 1'b1;
            HADDR   = addr;
            wait_hready();

            // Data Phase + End burst
            #1;
            HTRANS  = 2'b00; // IDLE
            HSELAPB = 1'b0;
            HWRITE  = 1'b0;
            HWDATA  = data;

            // Wait for ST_WWAIT -> ST_WRITE (1 cycle), then wait for APB WENABLE completion (HREADY=1)
            @(posedge HCLK);
            wait_hready();
            slv = addr[13:12];
            idx = addr[7:2];
            if (!expect_err)
                ref_mem[slv][idx] = data;

            if (HRESP !== expect_err) begin
                fail_cnt++;
                $display("[FAIL] WRITE addr=0x%08h exp_err=%0b got HRESP=%0b", addr, expect_err, HRESP);
            end
            else begin
                pass_cnt++;
            end
            #1;
        end
    endtask

    // Task: Single AHB Read with scoreboard compare
    task automatic ahb_read(input [31:0] addr, input bit expect_err);
        integer    slv;
        integer    idx;
        reg [31:0] exp_data;
        begin
            // Address Phase
            HSELAPB = 1'b1;
            HTRANS  = 2'b10; // NONSEQ
            HWRITE  = 1'b0;
            HADDR   = addr;
            wait_hready();

            // End address phase, capture read data at end of data phase
            #1;
            HTRANS  = 2'b00;
            HSELAPB = 1'b0;
            wait_hready();

            slv      = addr[13:12];
            idx      = addr[7:2];
            exp_data = ref_mem[slv][idx];

            if (HRESP !== expect_err) begin
                fail_cnt++;
                $display("[FAIL] READ  addr=0x%08h exp_err=%0b got HRESP=%0b", addr, expect_err, HRESP);
            end
            else if (!expect_err && (HRDATA !== exp_data)) begin
                fail_cnt++;
                $display("[FAIL] READ  addr=0x%08h exp=0x%08h got=0x%08h", addr, exp_data, HRDATA);
            end
            else begin
                pass_cnt++;
            end
            #1;
        end
    endtask

    // Task: 4-beat Pipelined Burst Write (NONSEQ + 3x SEQ)
    task automatic ahb_burst_write4(input [31:0] base_addr, input [31:0] d0, input [31:0] d1, input [31:0] d2, input [31:0] d3);
        reg [31:0] d_arr [0:3];
        integer    b;
        integer    slv, idx;
        begin
            d_arr[0] = d0; d_arr[1] = d1; d_arr[2] = d2; d_arr[3] = d3;

            // Beat 0 Address Phase
            HSELAPB = 1'b1;
            HTRANS  = 2'b10; // NONSEQ
            HWRITE  = 1'b1;
            HADDR   = base_addr;
            wait_hready();

            // Beats 1..3 Address Phase + previous Data Phase
            for (b = 0; b < 3; b = b + 1) begin
                #1;
                HTRANS  = 2'b11; // SEQ
                HADDR   = base_addr + ((b + 1) * 4);
                HWDATA  = d_arr[b];
                wait_hready();
                slv = (base_addr + (b * 4)) >> 12;
                idx = ((base_addr + (b * 4)) >> 2) & 6'h3F;
                ref_mem[slv & 3][idx] = d_arr[b];
                if (HRESP !== 1'b0) fail_cnt++; else pass_cnt++;
            end

            // Final Data Phase + IDLE
            #1;
            HTRANS  = 2'b00;
            HSELAPB = 1'b0;
            HWRITE  = 1'b0;
            HWDATA  = d3;
            wait_hready();
            slv = (base_addr + 12) >> 12;
            idx = ((base_addr + 12) >> 2) & 6'h3F;
            ref_mem[slv & 3][idx] = d3;
            if (HRESP !== 1'b0) fail_cnt++; else pass_cnt++;
        end
    endtask

    // Task: Write immediately followed by Read (Back-to-Back W->R Hazard)
    task automatic test_write_then_read(input [31:0] waddr, input [31:0] wdata, input [31:0] raddr);
        integer slv, idx;
        begin
            // Write Address Phase
            HSELAPB = 1'b1; HTRANS = 2'b10; HWRITE = 1'b1; HADDR = waddr;
            wait_hready();

            // Write Data Phase + Pipelined Read Address Phase
            #1;
            HWDATA  = wdata;
            HTRANS  = 2'b10;
            HWRITE  = 1'b0;
            HADDR   = raddr;
            wait_hready();
            slv = waddr[13:12]; idx = waddr[7:2];
            ref_mem[slv][idx] = wdata;
            if (HRESP !== 1'b0) fail_cnt++; else pass_cnt++;

            // Finish Read Data Phase
            #1;
            HTRANS  = 2'b00; HSELAPB = 1'b0;
            wait_hready();
            slv = raddr[13:12]; idx = raddr[7:2];
            if (HRDATA !== ref_mem[slv][idx] || HRESP !== 1'b0) begin
                fail_cnt++;
                $display("[FAIL] W->R Hazard raddr=0x%08h exp=0x%08h got=0x%08h", raddr, ref_mem[slv][idx], HRDATA);
            end
            else begin
                pass_cnt++;
            end
            #1;
        end
    endtask

    initial begin
        integer t;
        reg [31:0] r_addr, r_data;

        $dumpfile("ahb2apb.vcd");
        $dumpvars(0, tb_ahb2apb);

        apply_reset();
        $display("=================================================================");
        $display(" AMBA3 AHB-to-APB Multi-Slave Bridge Self-Checking Verification");
        $display("=================================================================");

        // 1. Multi-Slave Directed Read / Write (Slaves 0, 1, 2 [2 wait states], 3)
        ahb_write(32'h0000_0010, 32'hA5A5_0001, 1'b0);
        ahb_read (32'h0000_0010, 1'b0);
        ahb_write(32'h0000_1024, 32'hCAFE_BABE, 1'b0);
        ahb_read (32'h0000_1024, 1'b0);
        ahb_write(32'h0000_2038, 32'h1234_5678, 1'b0); // Slave 2 (PREADY wait states)
        ahb_read (32'h0000_2038, 1'b0);
        ahb_write(32'h0000_3040, 32'hBEEF_F00D, 1'b0);
        ahb_read (32'h0000_3040, 1'b0);
        $display("[INFO] Directed Multi-Slave & PREADY Wait-State tests complete (PASS=%0d, FAIL=%0d)", pass_cnt, fail_cnt);

        // 2. Pipelined 4-Beat Burst Write + Readback Verify
        ahb_burst_write4(32'h0000_1080, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333, 32'h4444_4444);
        ahb_read(32'h0000_1080, 1'b0);
        ahb_read(32'h0000_1084, 1'b0);
        ahb_read(32'h0000_1088, 1'b0);
        ahb_read(32'h0000_108C, 1'b0);
        $display("[INFO] 4-Beat Pipelined Burst Write + Verify complete (PASS=%0d, FAIL=%0d)", pass_cnt, fail_cnt);

        // 3. Back-to-Back Write-to-Read Hazard Check
        test_write_then_read(32'h0000_0050, 32'h55AA_FF00, 32'h0000_0050);
        test_write_then_read(32'h0000_3060, 32'h0F1E_2D3C, 32'h0000_2038);
        $display("[INFO] Write-to-Read Hazard checks complete (PASS=%0d, FAIL=%0d)", pass_cnt, fail_cnt);

        // 4. Out-of-Range Slave Offset Error Response (PSLVERR -> HRESP)
        ahb_write(32'h0000_0500, 32'hBAD0_0000, 1'b1);
        ahb_read (32'h0000_1600, 1'b1);
        $display("[INFO] PSLVERR -> HRESP Error Propagation checks complete (PASS=%0d, FAIL=%0d)", pass_cnt, fail_cnt);

        // 5. Randomized 60-Transaction Mixed R/W Regression across 4 Slaves
        for (t = 0; t < 60; t = t + 1) begin
            r_addr = (($urandom(seed) & 32'h3) << 12) | (($urandom(seed) & 32'h3F) << 2);
            r_data = $urandom(seed);
            if ($urandom(seed) & 1'b1)
                ahb_write(r_addr, r_data, 1'b0);
            else
                ahb_read(r_addr, 1'b0);
        end

        $display("=================================================================");
        $display(" Verification Summary: PASS=%0d, FAIL=%0d", pass_cnt, fail_cnt);
        $display("=================================================================");
        if (fail_cnt != 0) $fatal(1, "AHB2APB verification failed!");
        $finish;
    end

endmodule
