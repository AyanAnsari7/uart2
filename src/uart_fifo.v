// Synchronous FIFO, first-word-fall-through read, DEPTH = 2**AW.
// Writes while full and reads while empty are ignored.
// rd_data is only meaningful while empty == 0 (storage is not reset).
module uart_fifo #(
    parameter WIDTH = 8,
    parameter AW    = 3
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire             wr_en,
    input  wire [WIDTH-1:0] wr_data,
    output wire             full,
    input  wire             rd_en,
    output wire [WIDTH-1:0] rd_data,
    output wire             empty
);
    reg [WIDTH-1:0] mem [0:(1<<AW)-1];
    reg [AW:0]      wptr;
    reg [AW:0]      rptr;

    assign empty   = (wptr == rptr);
    assign full    = (wptr[AW-1:0] == rptr[AW-1:0]) && (wptr[AW] != rptr[AW]);
    assign rd_data = mem[rptr[AW-1:0]];

    wire do_wr = wr_en && !full;
    wire do_rd = rd_en && !empty;

    always @(posedge clk) begin
        if (!rst_n) begin
            wptr <= {(AW+1){1'b0}};
            rptr <= {(AW+1){1'b0}};
        end else begin
            if (do_wr) wptr <= wptr + 1'b1;
            if (do_rd) rptr <= rptr + 1'b1;
        end
    end

    always @(posedge clk) begin
        if (do_wr) mem[wptr[AW-1:0]] <= wr_data;
    end
endmodule
