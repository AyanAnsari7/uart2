// UART receiver. 8 data bits, LSB first, optional parity, 1 or 2 stop bits.
// The input is double-synchronised, the start bit is found on a falling edge,
// and every bit is sampled once at its centre (needs cfg_div >= 4).
// Only the first stop bit is checked. A break (line held low) produces one
// frame with data 0 and a framing error, then the receiver waits for the line
// to return high.
// fifo_wdata = {parity_err, frame_err, data[7:0]}
module uart_rx (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [15:0] cfg_div,
    input  wire        cfg_parity_en,
    input  wire        cfg_parity_odd,
    input  wire        rxd,
    output wire        fifo_wr,
    output wire [9:0]  fifo_wdata,
    input  wire        fifo_full,
    input  wire        err_clear,
    output reg         overrun
);
    localparam [2:0] S_IDLE   = 3'd0,
                     S_START  = 3'd1,
                     S_DATA   = 3'd2,
                     S_PARITY = 3'd3,
                     S_STOP   = 3'd4;

    reg        rxd_s1, rxd_s2, rxd_s3;
    reg [2:0]  state;
    reg [15:0] cnt;
    reg [2:0]  bitn;
    reg [7:0]  shreg;
    reg        perr;
    reg        par_en_r;
    reg        par_odd_r;

    reg         tick;                      // registered: high when cnt == 0

    wire [15:0] div_m1   = (cfg_div == 16'd0) ? 16'd0 : (cfg_div - 16'd1);
    wire [15:0] half     = {1'b0, cfg_div[15:1]};
    wire [15:0] half_m1  = (half == 16'd0) ? 16'd0 : (half - 16'd1);
    wire        div_is_1 = (cfg_div[15:1] == 15'd0);   // cfg_div is 0 or 1
    wire        half_le1 = (cfg_div[15:2] == 14'd0);   // half is 0 or 1
    wire        start_edge = ~rxd_s2 & rxd_s3;
    wire        load_half  = (state == S_IDLE) && start_edge;

    assign fifo_wr    = (state == S_STOP) && tick;
    assign fifo_wdata = {perr, ~rxd_s2, shreg};

    // Bit-time counter: loads half a bit on a start edge (to sample mid-bit),
    // reloads a full bit on every tick, otherwise counts down. tick is
    // registered so the 16-bit zero detect is off the state-machine path.
    always @(posedge clk) begin
        if (!rst_n) begin
            cnt  <= 16'd0;
            tick <= 1'b0;
        end else if (load_half) begin
            cnt  <= half_m1;
            tick <= half_le1;
        end else if (tick) begin
            cnt  <= div_m1;
            tick <= div_is_1;
        end else begin
            cnt  <= cnt - 16'd1;
            tick <= (cnt == 16'd1);
        end
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            rxd_s1  <= 1'b1;
            rxd_s2  <= 1'b1;
            rxd_s3  <= 1'b1;
            state   <= S_IDLE;
            bitn    <= 3'd0;
            perr    <= 1'b0;
            overrun <= 1'b0;
        end else begin
            rxd_s1 <= rxd;
            rxd_s2 <= rxd_s1;
            rxd_s3 <= rxd_s2;

            if (err_clear)             overrun <= 1'b0;
            if (fifo_wr && fifo_full)  overrun <= 1'b1;

            case (state)
                S_IDLE: begin
                    if (start_edge) begin
                        state     <= S_START;
                        perr      <= 1'b0;
                        par_en_r  <= cfg_parity_en;
                        par_odd_r <= cfg_parity_odd;
                    end
                end
                S_START: begin
                    if (tick) begin
                        if (rxd_s2) begin
                            state <= S_IDLE;          // glitch, not a start bit
                        end else begin
                            state <= S_DATA;
                            bitn  <= 3'd0;
                        end
                    end
                end
                S_DATA: begin
                    if (tick) begin
                        shreg <= {rxd_s2, shreg[7:1]};
                        bitn  <= bitn + 3'd1;
                        if (bitn == 3'd7) state <= par_en_r ? S_PARITY : S_STOP;
                    end
                end
                S_PARITY: begin
                    if (tick) begin
                        perr  <= (rxd_s2 != ((^shreg) ^ par_odd_r));
                        state <= S_STOP;
                    end
                end
                S_STOP: begin
                    if (tick) state <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
