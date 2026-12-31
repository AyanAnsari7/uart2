// Compact register-bus Sky130A wrapper for the UART core.
// The uart module in src/uart.v is intentionally instantiated without changes.
module uart_chip_compact (
    inout wire       clk_pad,
    inout wire       rst_n_pad,
    inout wire       txd_pad,
    inout wire       rxd_pad,
    inout wire [7:0] data_pad,
    inout wire [2:0] addr_pad,
    inout wire       wr_en_pad,
    inout wire       rd_en_pad
);
    wire clk;
    wire rst_n_in;
    wire rst_n;
    wire rxd;
    wire [7:0] bus_wdata;
    wire [2:0] addr;
    wire wr_en;
    wire rd_en;
    wire txd;
    wire txd_input_unused;
    wire txd_input_h_unused;
    wire txd_tie_hi_unused;
    wire txd_tie_lo_unused;

    reg [15:0] cfg_div;
    reg cfg_parity_en;
    reg cfg_parity_odd;
    reg cfg_stop2;

    wire [7:0] tx_data;
    wire tx_valid;
    wire tx_ready;
    wire tx_busy;
    wire [7:0] rx_data;
    wire rx_valid;
    wire rx_ready;
    wire rx_frame_err;
    wire rx_parity_err;
    wire rx_overrun;
    wire err_clear;

    // The bus and reset pins are asynchronous to clk: synchronise them and act
    // once per access. Host rule: hold addr/data stable from before wr_en/rd_en
    // rises until at least 4 clocks after it falls; pulses >= 2 clocks, and
    // >= 2 clocks apart.
    reg [1:0] rst_s;
    reg [2:0] wr_s, rd_s;
    reg       rd_had_data;           // RX byte present when this read began
    assign rst_n = rst_s[1];
    wire bus_write = wr_s[1] && !wr_s[2] && !rd_s[1];   // one clock per write
    wire rd_start  = rd_s[1] && !rd_s[2];
    wire rd_done   = !rd_s[1] && rd_s[2];               // one clock after read ends
    wire data_oe   = rd_en && !wr_en;                   // pad direction, unclocked

    always @(posedge clk) begin
        rst_s <= {rst_s[0], rst_n_in};
        if (!rst_n) begin
            wr_s        <= 3'b000;
            rd_s        <= 3'b000;
            rd_had_data <= 1'b0;
        end else begin
            wr_s <= {wr_s[1:0], wr_en};
            rd_s <= {rd_s[1:0], rd_en};
            if (rd_start) rd_had_data <= rx_valid;
        end
    end
    reg [7:0] bus_rdata;

    assign tx_data  = bus_wdata;
    assign tx_valid = bus_write && (addr == 3'b000) && tx_ready;
    assign rx_ready = rd_done && rd_had_data && (addr == 3'b000);
    assign err_clear = bus_write && (addr == 3'b101);

    // Register map:
    //   0: write TX byte / read RX byte (read pops one byte when rx_valid)
    //   1: read status
    //   2: cfg_div[7:0]
    //   3: cfg_div[15:8]
    //   4: write/read {reserved, stop2, parity_odd, parity_en}
    //   5: write (any value) clears the sticky RX overrun flag
    // Writes to TXDATA while tx_ready is low are ignored; poll STATUS first.
    always @* begin
        bus_rdata = 8'h00;
        case (addr)
            3'b000: bus_rdata = rx_valid ? rx_data : 8'h00;
            3'b001: bus_rdata = {
                2'b00, rx_overrun, rx_parity_err, rx_frame_err,
                rx_valid, tx_busy, tx_ready
            };
            3'b010: bus_rdata = cfg_div[7:0];
            3'b011: bus_rdata = cfg_div[15:8];
            3'b100: bus_rdata = {
                5'b00000, cfg_stop2, cfg_parity_odd, cfg_parity_en
            };
            default: bus_rdata = 8'h00;
        endcase
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            // The compact flow uses a 100 MHz clock; 868 cycles/bit is
            // the nearest integer divisor for approximately 115200 baud.
            cfg_div       <= 16'd868;
            cfg_parity_en <= 1'b0;
            cfg_parity_odd<= 1'b0;
            cfg_stop2     <= 1'b0;
        end else if (bus_write) begin
            case (addr)
                3'b010: cfg_div[7:0]  <= bus_wdata;
                3'b011: cfg_div[15:8] <= bus_wdata;
                3'b100: begin
                    cfg_parity_en  <= bus_wdata[0];
                    cfg_parity_odd <= bus_wdata[1];
                    cfg_stop2      <= bus_wdata[2];
                end
                default: begin
                end
            endcase
        end
    end

    uart u_uart (
        .clk            (clk),
        .rst_n          (rst_n),
        .cfg_div        (cfg_div),
        .cfg_parity_en  (cfg_parity_en),
        .cfg_parity_odd (cfg_parity_odd),
        .cfg_stop2      (cfg_stop2),
        .tx_data        (tx_data),
        .tx_valid       (tx_valid),
        .tx_ready       (tx_ready),
        .txd            (txd),
        .tx_busy        (tx_busy),
        .rxd            (rxd),
        .rx_data        (rx_data),
        .rx_valid       (rx_valid),
        .rx_ready       (rx_ready),
        .rx_frame_err   (rx_frame_err),
        .rx_parity_err  (rx_parity_err),
        .rx_overrun     (rx_overrun),
        .err_clear      (err_clear)
    );

    // Eight power/ground pads, matching the full-chip variant.
    (* keep *) sky130_ef_io__vccd_lvc_clamped_pad  u_pad_vccd_w  ();
    (* keep *) sky130_ef_io__vssd_lvc_clamped_pad  u_pad_vssd_w  ();
    (* keep *) sky130_ef_io__vccd_lvc_clamped_pad  u_pad_vccd_e  ();
    (* keep *) sky130_ef_io__vssd_lvc_clamped_pad  u_pad_vssd_e  ();
    (* keep *) sky130_ef_io__vddio_hvc_clamped_pad u_pad_vddio_n ();
    (* keep *) sky130_ef_io__vssio_hvc_clamped_pad u_pad_vssio_n ();
    (* keep *) sky130_ef_io__vddio_hvc_clamped_pad u_pad_vddio_s ();
    (* keep *) sky130_ef_io__vssio_hvc_clamped_pad u_pad_vssio_s ();

    `define COMPACT_PAD_IN(INSTNAME, PADNET, CORENET) \
        sky130_ef_io__gpiov2_pad INSTNAME ( \
            .PAD(PADNET), .IN(CORENET), .OUT(1'b0), .OE_N(1'b1), .INP_DIS(1'b0), \
            .DM(3'b001), .HLD_H_N(1'b1), .ENABLE_H(1'b1), \
            .ENABLE_INP_H(1'b0), .ENABLE_VDDA_H(1'b0), \
            .ENABLE_VSWITCH_H(1'b0), .ENABLE_VDDIO(1'b1), \
            .IB_MODE_SEL(1'b0), .VTRIP_SEL(1'b0), .SLOW(1'b0), \
            .HLD_OVR(1'b0), .ANALOG_EN(1'b0), .ANALOG_SEL(1'b0), \
            .ANALOG_POL(1'b0) \
        )

    `define COMPACT_PAD_OUT(INSTNAME, PADNET, CORENET) \
        sky130_ef_io__gpiov2_pad INSTNAME ( \
            .PAD(PADNET), .IN(txd_input_unused), .IN_H(txd_input_h_unused), \
            .TIE_HI_ESD(txd_tie_hi_unused), .TIE_LO_ESD(txd_tie_lo_unused), \
            .OUT(CORENET), .OE_N(1'b0), .INP_DIS(1'b1), \
            .DM(3'b110), .HLD_H_N(1'b1), .ENABLE_H(1'b1), \
            .ENABLE_INP_H(1'b0), .ENABLE_VDDA_H(1'b0), \
            .ENABLE_VSWITCH_H(1'b0), .ENABLE_VDDIO(1'b1), \
            .IB_MODE_SEL(1'b0), .VTRIP_SEL(1'b0), .SLOW(1'b0), \
            .HLD_OVR(1'b0), .ANALOG_EN(1'b0), .ANALOG_SEL(1'b0), \
            .ANALOG_POL(1'b0) \
        )

    `define COMPACT_PAD_IN_BIT(INSTNAME, PADVEC, BITIDX, CORE_VEC) \
        sky130_ef_io__gpiov2_pad INSTNAME ( \
            .PAD(PADVEC[BITIDX]), .IN(CORE_VEC[BITIDX]), .OUT(1'b0), \
            .OE_N(1'b1), .INP_DIS(1'b0), .DM(3'b001), \
            .HLD_H_N(1'b1), .ENABLE_H(1'b1), \
            .ENABLE_INP_H(1'b0), .ENABLE_VDDA_H(1'b0), \
            .ENABLE_VSWITCH_H(1'b0), .ENABLE_VDDIO(1'b1), \
            .IB_MODE_SEL(1'b0), .VTRIP_SEL(1'b0), .SLOW(1'b0), \
            .HLD_OVR(1'b0), .ANALOG_EN(1'b0), .ANALOG_SEL(1'b0), \
            .ANALOG_POL(1'b0) \
        )

    `define COMPACT_PAD_BI_BIT(INSTNAME, PADVEC, BITIDX, IN_VEC, OUT_VEC, DRIVEEN) \
        sky130_ef_io__gpiov2_pad INSTNAME ( \
            .PAD(PADVEC[BITIDX]), .IN(IN_VEC[BITIDX]), .OUT(OUT_VEC[BITIDX]), \
            .OE_N(!(DRIVEEN)), .INP_DIS(DRIVEEN), \
            .DM((DRIVEEN) ? 3'b110 : 3'b001), \
            .HLD_H_N(1'b1), .ENABLE_H(1'b1), \
            .ENABLE_INP_H(1'b0), .ENABLE_VDDA_H(1'b0), \
            .ENABLE_VSWITCH_H(1'b0), .ENABLE_VDDIO(1'b1), \
            .IB_MODE_SEL(1'b0), .VTRIP_SEL(1'b0), .SLOW(1'b0), \
            .HLD_OVR(1'b0), .ANALOG_EN(1'b0), .ANALOG_SEL(1'b0), \
            .ANALOG_POL(1'b0) \
        )

    `define COMPACT_PAD_BI(INSTNAME, PADNET, INNET, OUTNET, DRIVEEN) \
        sky130_ef_io__gpiov2_pad INSTNAME ( \
            .PAD(PADNET), .IN(INNET), .OUT(OUTNET), .OE_N(!(DRIVEEN)), \
            .INP_DIS(DRIVEEN), .DM((DRIVEEN) ? 3'b110 : 3'b001), \
            .HLD_H_N(1'b1), .ENABLE_H(1'b1), \
            .ENABLE_INP_H(1'b0), .ENABLE_VDDA_H(1'b0), \
            .ENABLE_VSWITCH_H(1'b0), .ENABLE_VDDIO(1'b1), \
            .IB_MODE_SEL(1'b0), .VTRIP_SEL(1'b0), .SLOW(1'b0), \
            .HLD_OVR(1'b0), .ANALOG_EN(1'b0), .ANALOG_SEL(1'b0), \
            .ANALOG_POL(1'b0) \
        )

    `COMPACT_PAD_IN(u_pad_clk,    clk_pad,    clk);
    `COMPACT_PAD_IN(u_pad_rst_n,  rst_n_pad,  rst_n_in);
    `COMPACT_PAD_OUT(u_pad_txd,   txd_pad,    txd);
    `COMPACT_PAD_IN(u_pad_rxd,    rxd_pad,    rxd);
    `COMPACT_PAD_IN_BIT(u_pad_addr_0, addr_pad, 0, addr);
    `COMPACT_PAD_IN_BIT(u_pad_addr_1, addr_pad, 1, addr);
    `COMPACT_PAD_IN_BIT(u_pad_addr_2, addr_pad, 2, addr);
    `COMPACT_PAD_IN(u_pad_wr_en,  wr_en_pad,  wr_en);
    `COMPACT_PAD_IN(u_pad_rd_en,  rd_en_pad,  rd_en);

    `COMPACT_PAD_BI_BIT(u_pad_data_0, data_pad, 0, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_1, data_pad, 1, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_2, data_pad, 2, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_3, data_pad, 3, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_4, data_pad, 4, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_5, data_pad, 5, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_6, data_pad, 6, bus_wdata, bus_rdata, data_oe);
    `COMPACT_PAD_BI_BIT(u_pad_data_7, data_pad, 7, bus_wdata, bus_rdata, data_oe);

    `undef COMPACT_PAD_IN
    `undef COMPACT_PAD_OUT
    `undef COMPACT_PAD_BI
    `undef COMPACT_PAD_IN_BIT
    `undef COMPACT_PAD_BI_BIT
endmodule
