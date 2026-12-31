// Full-pin Sky130A I/O padframe wrapper for uart (48 signal pads + 8 power/ground pads).
module uart_chip_full (
    inout wire        clk_pad,
    inout wire        rst_n_pad,

    inout wire [15:0] cfg_div_pad,
    inout wire        cfg_parity_en_pad,
    inout wire        cfg_parity_odd_pad,
    inout wire        cfg_stop2_pad,

    inout wire [7:0]  tx_data_pad,
    inout wire        tx_valid_pad,
    inout wire        tx_ready_pad,
    inout wire        txd_pad,
    inout wire        tx_busy_pad,

    inout wire        rxd_pad,
    inout wire [7:0]  rx_data_pad,
    inout wire        rx_valid_pad,
    inout wire        rx_ready_pad,
    inout wire        rx_frame_err_pad,
    inout wire        rx_parity_err_pad,
    inout wire        rx_overrun_pad,
    inout wire        err_clear_pad
);
    // Core-side signals
    wire        clk;
    wire        rst_n;
    wire [15:0] cfg_div;
    wire        cfg_parity_en;
    wire        cfg_parity_odd;
    wire        cfg_stop2;
    wire [7:0]  tx_data;
    wire        tx_valid;
    wire        tx_ready;
    wire        txd;
    wire        tx_busy;
    wire        rxd;
    wire [7:0]  rx_data;
    wire        rx_valid;
    wire        rx_ready;
    wire        rx_frame_err;
    wire        rx_parity_err;
    wire        rx_overrun;
    wire        err_clear;

    // Pins from outside are asynchronous to clk. tx_valid, rx_ready and
    // err_clear act once per rising edge; tx_data must be stable while
    // tx_valid rises.
    wire       rst_n_in, tx_valid_in, rx_ready_in, err_clear_in;
    wire [14:0] unused_in;             // input side of the output-only pads
    reg  [1:0] rst_s;
    reg  [2:0] txv_s, rxr_s, errc_s;
    assign rst_n     = rst_s[1];
    assign tx_valid  = txv_s[1]  && !txv_s[2];
    assign rx_ready  = rxr_s[1]  && !rxr_s[2];
    assign err_clear = errc_s[1] && !errc_s[2];
    always @(posedge clk) begin
        rst_s <= {rst_s[0], rst_n_in};
        if (!rst_n) begin
            txv_s <= 3'b000; rxr_s <= 3'b000; errc_s <= 3'b000;
        end else begin
            txv_s  <= {txv_s[1:0],  tx_valid_in};
            rxr_s  <= {rxr_s[1:0],  rx_ready_in};
            errc_s <= {errc_s[1:0], err_clear_in};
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

    // Power / Ground pads (2 sets across 4 sides)
    (* keep *) sky130_ef_io__vccd_lvc_clamped_pad  u_pad_vccd_w  ();
    (* keep *) sky130_ef_io__vssd_lvc_clamped_pad  u_pad_vssd_w  ();
    (* keep *) sky130_ef_io__vccd_lvc_clamped_pad  u_pad_vccd_e  ();
    (* keep *) sky130_ef_io__vssd_lvc_clamped_pad  u_pad_vssd_e  ();
    (* keep *) sky130_ef_io__vddio_hvc_clamped_pad u_pad_vddio_n ();
    (* keep *) sky130_ef_io__vssio_hvc_clamped_pad u_pad_vssio_n ();
    (* keep *) sky130_ef_io__vddio_hvc_clamped_pad u_pad_vddio_s ();
    (* keep *) sky130_ef_io__vssio_hvc_clamped_pad u_pad_vssio_s ();

    `define SKY130_PAD_IN(INST, PAD_PORT, CORE_SIG) \
        sky130_ef_io__gpiov2_pad INST ( \
            .PAD              (PAD_PORT), \
            .IN               (CORE_SIG), \
            .OUT              (1'b0), \
            .OE_N             (1'b1), \
            .INP_DIS          (1'b0), \
            .DM               (3'b001), \
            .HLD_H_N          (1'b1), \
            .ENABLE_H         (1'b1), \
            .ENABLE_INP_H     (1'b0), \
            .ENABLE_VDDA_H    (1'b0), \
            .ENABLE_VSWITCH_H (1'b0), \
            .ENABLE_VDDIO     (1'b1), \
            .IB_MODE_SEL      (1'b0), \
            .VTRIP_SEL        (1'b0), \
            .SLOW             (1'b0), \
            .HLD_OVR          (1'b0), \
            .ANALOG_EN        (1'b0), \
            .ANALOG_SEL       (1'b0), \
            .ANALOG_POL       (1'b0) \
        )

    `define SKY130_PAD_OUT(INST, PAD_PORT, CORE_SIG, UNUSED) \
        sky130_ef_io__gpiov2_pad INST ( \
            .PAD              (PAD_PORT), \
            .IN               (UNUSED), \
            .OUT              (CORE_SIG), \
            .OE_N             (1'b0), \
            .INP_DIS          (1'b1), \
            .DM               (3'b110), \
            .HLD_H_N          (1'b1), \
            .ENABLE_H         (1'b1), \
            .ENABLE_INP_H     (1'b0), \
            .ENABLE_VDDA_H    (1'b0), \
            .ENABLE_VSWITCH_H (1'b0), \
            .ENABLE_VDDIO     (1'b1), \
            .IB_MODE_SEL      (1'b0), \
            .VTRIP_SEL        (1'b0), \
            .SLOW             (1'b0), \
            .HLD_OVR          (1'b0), \
            .ANALOG_EN        (1'b0), \
            .ANALOG_SEL       (1'b0), \
            .ANALOG_POL       (1'b0) \
        )

    // West: TX group
    `SKY130_PAD_IN (u_pad_tx_data_0, tx_data_pad[0], tx_data[0]);
    `SKY130_PAD_IN (u_pad_tx_data_1, tx_data_pad[1], tx_data[1]);
    `SKY130_PAD_IN (u_pad_tx_data_2, tx_data_pad[2], tx_data[2]);
    `SKY130_PAD_IN (u_pad_tx_data_3, tx_data_pad[3], tx_data[3]);
    `SKY130_PAD_IN (u_pad_tx_data_4, tx_data_pad[4], tx_data[4]);
    `SKY130_PAD_IN (u_pad_tx_data_5, tx_data_pad[5], tx_data[5]);
    `SKY130_PAD_IN (u_pad_tx_data_6, tx_data_pad[6], tx_data[6]);
    `SKY130_PAD_IN (u_pad_tx_data_7, tx_data_pad[7], tx_data[7]);
    `SKY130_PAD_IN (u_pad_tx_valid,  tx_valid_pad,   tx_valid_in);
    `SKY130_PAD_OUT(u_pad_tx_ready,  tx_ready_pad,   tx_ready, unused_in[0]);
    `SKY130_PAD_OUT(u_pad_txd,       txd_pad,        txd, unused_in[1]);
    `SKY130_PAD_OUT(u_pad_tx_busy,   tx_busy_pad,    tx_busy, unused_in[2]);

    // North: Baud divisor[11:0]
    `SKY130_PAD_IN (u_pad_cfg_div_0,  cfg_div_pad[0],  cfg_div[0]);
    `SKY130_PAD_IN (u_pad_cfg_div_1,  cfg_div_pad[1],  cfg_div[1]);
    `SKY130_PAD_IN (u_pad_cfg_div_2,  cfg_div_pad[2],  cfg_div[2]);
    `SKY130_PAD_IN (u_pad_cfg_div_3,  cfg_div_pad[3],  cfg_div[3]);
    `SKY130_PAD_IN (u_pad_cfg_div_4,  cfg_div_pad[4],  cfg_div[4]);
    `SKY130_PAD_IN (u_pad_cfg_div_5,  cfg_div_pad[5],  cfg_div[5]);
    `SKY130_PAD_IN (u_pad_cfg_div_6,  cfg_div_pad[6],  cfg_div[6]);
    `SKY130_PAD_IN (u_pad_cfg_div_7,  cfg_div_pad[7],  cfg_div[7]);
    `SKY130_PAD_IN (u_pad_cfg_div_8,  cfg_div_pad[8],  cfg_div[8]);
    `SKY130_PAD_IN (u_pad_cfg_div_9,  cfg_div_pad[9],  cfg_div[9]);
    `SKY130_PAD_IN (u_pad_cfg_div_10, cfg_div_pad[10], cfg_div[10]);
    `SKY130_PAD_IN (u_pad_cfg_div_11, cfg_div_pad[11], cfg_div[11]);

    // East: RX group
    `SKY130_PAD_OUT(u_pad_rx_data_0,    rx_data_pad[0],   rx_data[0], unused_in[3]);
    `SKY130_PAD_OUT(u_pad_rx_data_1,    rx_data_pad[1],   rx_data[1], unused_in[4]);
    `SKY130_PAD_OUT(u_pad_rx_data_2,    rx_data_pad[2],   rx_data[2], unused_in[5]);
    `SKY130_PAD_OUT(u_pad_rx_data_3,    rx_data_pad[3],   rx_data[3], unused_in[6]);
    `SKY130_PAD_OUT(u_pad_rx_data_4,    rx_data_pad[4],   rx_data[4], unused_in[7]);
    `SKY130_PAD_OUT(u_pad_rx_data_5,    rx_data_pad[5],   rx_data[5], unused_in[8]);
    `SKY130_PAD_OUT(u_pad_rx_data_6,    rx_data_pad[6],   rx_data[6], unused_in[9]);
    `SKY130_PAD_OUT(u_pad_rx_data_7,    rx_data_pad[7],   rx_data[7], unused_in[10]);
    `SKY130_PAD_OUT(u_pad_rx_valid,     rx_valid_pad,     rx_valid, unused_in[11]);
    `SKY130_PAD_IN (u_pad_rx_ready,     rx_ready_pad,     rx_ready_in);
    `SKY130_PAD_IN (u_pad_rxd,          rxd_pad,          rxd);
    `SKY130_PAD_OUT(u_pad_rx_frame_err, rx_frame_err_pad, rx_frame_err, unused_in[12]);

    // South: Clock, reset, remaining config & error signals
    `SKY130_PAD_IN (u_pad_cfg_div_12,    cfg_div_pad[12],   cfg_div[12]);
    `SKY130_PAD_IN (u_pad_cfg_div_13,    cfg_div_pad[13],   cfg_div[13]);
    `SKY130_PAD_IN (u_pad_cfg_div_14,    cfg_div_pad[14],   cfg_div[14]);
    `SKY130_PAD_IN (u_pad_cfg_div_15,    cfg_div_pad[15],   cfg_div[15]);
    `SKY130_PAD_IN (u_pad_cfg_parity_en, cfg_parity_en_pad, cfg_parity_en);
    `SKY130_PAD_IN (u_pad_cfg_parity_odd,cfg_parity_odd_pad,cfg_parity_odd);
    `SKY130_PAD_IN (u_pad_cfg_stop2,     cfg_stop2_pad,     cfg_stop2);
    `SKY130_PAD_IN (u_pad_clk,           clk_pad,           clk);
    `SKY130_PAD_IN (u_pad_rst_n,         rst_n_pad,         rst_n_in);
    `SKY130_PAD_OUT(u_pad_rx_parity_err, rx_parity_err_pad, rx_parity_err, unused_in[13]);
    `SKY130_PAD_OUT(u_pad_rx_overrun,    rx_overrun_pad,    rx_overrun, unused_in[14]);
    `SKY130_PAD_IN (u_pad_err_clear,     err_clear_pad,     err_clear_in);

    `undef SKY130_PAD_IN
    `undef SKY130_PAD_OUT
endmodule
