// UART with 8-deep TX and RX FIFOs.
//
// TX: pulse tx_valid for one clock while tx_ready is high to queue tx_data.
// RX: rx_valid high means rx_data (and the error flags) belong to the oldest
//     received byte; pulse rx_ready for one clock to pop it.
// cfg_div is clock cycles per bit (RX needs >= 4). rx_overrun is sticky until
// err_clear is pulsed. rx_frame_err / rx_parity_err apply to the byte at the
// head of the RX FIFO.
module uart #(
    parameter FIFO_AW = 3
) (
    input  wire        clk,
    input  wire        rst_n,        // synchronous, active low

    input  wire [15:0] cfg_div,
    input  wire        cfg_parity_en,
    input  wire        cfg_parity_odd,
    input  wire        cfg_stop2,

    input  wire [7:0]  tx_data,
    input  wire        tx_valid,
    output wire        tx_ready,
    output wire        txd,
    output wire        tx_busy,

    input  wire        rxd,
    output wire [7:0]  rx_data,
    output wire        rx_valid,
    input  wire        rx_ready,
    output wire        rx_frame_err,
    output wire        rx_parity_err,
    output wire        rx_overrun,
    input  wire        err_clear
);
    // TX path
    wire       txf_full, txf_empty, txf_pop;
    wire [7:0] txf_rdata;

    uart_fifo #(.WIDTH(8), .AW(FIFO_AW)) u_tx_fifo (
        .clk(clk), .rst_n(rst_n),
        .wr_en(tx_valid), .wr_data(tx_data), .full(txf_full),
        .rd_en(txf_pop),  .rd_data(txf_rdata), .empty(txf_empty)
    );

    uart_tx u_tx (
        .clk(clk), .rst_n(rst_n),
        .cfg_div(cfg_div), .cfg_parity_en(cfg_parity_en),
        .cfg_parity_odd(cfg_parity_odd), .cfg_stop2(cfg_stop2),
        .fifo_data(txf_rdata), .fifo_empty(txf_empty), .fifo_pop(txf_pop),
        .txd(txd), .busy(tx_busy)
    );

    assign tx_ready = ~txf_full;

    // RX path
    wire       rxf_full, rxf_empty, rxf_wr;
    wire [9:0] rxf_wdata, rxf_rdata;

    uart_rx u_rx (
        .clk(clk), .rst_n(rst_n),
        .cfg_div(cfg_div), .cfg_parity_en(cfg_parity_en),
        .cfg_parity_odd(cfg_parity_odd),
        .rxd(rxd),
        .fifo_wr(rxf_wr), .fifo_wdata(rxf_wdata), .fifo_full(rxf_full),
        .err_clear(err_clear), .overrun(rx_overrun)
    );

    uart_fifo #(.WIDTH(10), .AW(FIFO_AW)) u_rx_fifo (
        .clk(clk), .rst_n(rst_n),
        .wr_en(rxf_wr), .wr_data(rxf_wdata), .full(rxf_full),
        .rd_en(rx_ready), .rd_data(rxf_rdata), .empty(rxf_empty)
    );

    assign rx_valid      = ~rxf_empty;
    assign rx_data       = rxf_rdata[7:0];
    assign rx_frame_err  = rx_valid & rxf_rdata[8];
    assign rx_parity_err = rx_valid & rxf_rdata[9];
endmodule
