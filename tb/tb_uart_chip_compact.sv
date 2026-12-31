// Pad-level test of uart_chip_compact with txd looped back to rxd.
`timescale 1ns/1ps
module tb_uart_chip_compact;
    logic clk = 0, rst_n = 0, wr = 0, rd = 0, drive = 0;
    logic [2:0] addr = 0;
    logic [7:0] wdata = 0, got;
    wire  [7:0] data;
    wire        txd;
    int         errors = 0;
    assign data = drive ? wdata : 8'hzz;
    // inout ports must be connected to nets, not variables
    wire       clk_w = clk, rst_w = rst_n, wr_w = wr, rd_w = rd;
    wire [2:0] addr_w = addr;
    always #5 clk = ~clk;

    uart_chip_compact dut (.clk_pad(clk_w), .rst_n_pad(rst_w), .txd_pad(txd), .rxd_pad(txd),
        .data_pad(data), .addr_pad(addr_w), .wr_en_pad(wr_w), .rd_en_pad(rd_w));

    // strobes are deliberately long and off the clock edge, like a slow host
    task write(input [2:0] a, input [7:0] d);
        #13 addr = a; wdata = d; drive = 1; #20 wr = 1; #200 wr = 0; #60 drive = 0; #40;
    endtask
    task read(input [2:0] a, output [7:0] d);
        #13 addr = a; #20 rd = 1; #200 d = data; rd = 0; #80;
    endtask
    task check(input string name, input [7:0] v, input [7:0] exp);
        if (v !== exp) begin errors++; $display("FAIL %s: got %02h expected %02h", name, v, exp); end
        else $display("ok   %s = %02h", name, v);
    endtask

    initial begin
        #52 rst_n = 1; #100;
        write(2, 8'd8); write(3, 8'd0);
        read(2, got); check("cfg_div low", got, 8'd8);
        write(0, 8'hA5);
        #3000;
        read(1, got); check("status: one byte waiting", got, 8'h05);
        read(0, got); check("rx byte", got, 8'hA5);
        read(1, got); check("status: fifo empty (byte sent once)", got, 8'h01);
        read(0, got); check("empty read returns 0", got, 8'h00);
        write(0, 8'h11); write(0, 8'h22); #3000;
        read(0, got); check("first of two", got, 8'h11);
        read(0, got); check("second of two", got, 8'h22);
        $display(errors ? "TEST FAILED (%0d)" : "TEST PASSED", errors);
        $finish;
    end
    initial begin #200000; $display("TEST FAILED (timeout)"); $finish; end
endmodule
