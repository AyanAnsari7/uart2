// UART transmitter. 8 data bits, LSB first, optional parity, 1 or 2 stop bits.
// cfg_div = clock cycles per bit (0 is treated as 1). Format inputs are sampled
// once at the start of each frame, so changing them mid-frame is safe.
module uart_tx (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [15:0] cfg_div,
    input  wire        cfg_parity_en,
    input  wire        cfg_parity_odd,
    input  wire        cfg_stop2,
    input  wire [7:0]  fifo_data,
    input  wire        fifo_empty,
    output wire        fifo_pop,
    output reg         txd,
    output wire        busy
);
    localparam [2:0] S_IDLE   = 3'd0,
                     S_START  = 3'd1,
                     S_DATA   = 3'd2,
                     S_PARITY = 3'd3,
                     S_STOP   = 3'd4;

    reg [2:0]  state;
    reg [15:0] cnt;
    reg [2:0]  bitn;
    reg [7:0]  shreg;
    reg        par_bit;
    reg        par_en_r;
    reg        stop_extra;

    reg        tick;                       // registered: high when cnt == 0

    wire [15:0] div_m1    = (cfg_div == 16'd0) ? 16'd0 : (cfg_div - 16'd1);
    wire        div_is_1  = (cfg_div[15:1] == 15'd0);   // cfg_div is 0 or 1

    assign fifo_pop = (state == S_IDLE) && !fifo_empty;
    assign busy     = (state != S_IDLE);

    // Bit-time counter: reloads at frame start and on every tick, otherwise
    // counts down. tick is registered (it is true in the cycle cnt == 0) so the
    // 16-bit zero detect is not on the state-machine critical path.
    always @(posedge clk) begin
        if (!rst_n) begin
            cnt  <= 16'd0;
            tick <= 1'b0;
        end else if (fifo_pop || tick) begin
            cnt  <= div_m1;
            tick <= div_is_1;
        end else begin
            cnt  <= cnt - 16'd1;
            tick <= (cnt == 16'd1);
        end
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            txd        <= 1'b1;
            bitn       <= 3'd0;
            stop_extra <= 1'b0;
        end else begin
            case (state)
                S_IDLE: begin
                    txd <= 1'b1;
                    if (!fifo_empty) begin
                        shreg      <= fifo_data;
                        par_bit    <= (^fifo_data) ^ cfg_parity_odd;
                        par_en_r   <= cfg_parity_en;
                        stop_extra <= cfg_stop2;
                        txd        <= 1'b0;
                        state      <= S_START;
                    end
                end
                S_START: begin
                    if (tick) begin
                        txd   <= shreg[0];
                        shreg <= {1'b0, shreg[7:1]};
                        bitn  <= 3'd0;
                        state <= S_DATA;
                    end
                end
                S_DATA: begin
                    if (tick) begin
                        if (bitn == 3'd7) begin
                            if (par_en_r) begin
                                txd   <= par_bit;
                                state <= S_PARITY;
                            end else begin
                                txd   <= 1'b1;
                                state <= S_STOP;
                            end
                        end else begin
                            txd   <= shreg[0];
                            shreg <= {1'b0, shreg[7:1]};
                            bitn  <= bitn + 3'd1;
                        end
                    end
                end
                S_PARITY: begin
                    if (tick) begin
                        txd   <= 1'b1;
                        state <= S_STOP;
                    end
                end
                S_STOP: begin
                    if (tick) begin
                        if (stop_extra) stop_extra <= 1'b0;
                        else            state      <= S_IDLE;
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
