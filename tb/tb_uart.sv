`timescale 1ns/1ps
// Self-checking testbench. All stimulus is driven and sampled on the falling
// clock edge so it never races the DUT.
module tb_uart;
    logic        clk = 0;
    logic        rst_n = 0;
    always #5 clk = ~clk;

    logic [15:0] cfg_div = 16'd16;
    logic        cfg_parity_en = 0, cfg_parity_odd = 0, cfg_stop2 = 0;
    logic [7:0]  tx_data = 0;
    logic        tx_valid = 0;
    wire         tx_ready, txd, tx_busy;
    logic        rxd_drv = 1, loop_en = 1;
    wire         rxd = loop_en ? txd : rxd_drv;
    wire  [7:0]  rx_data;
    wire         rx_valid, rx_frame_err, rx_parity_err, rx_overrun;
    logic        rx_ready = 0, err_clear = 0;

    uart dut (.*);

    int errors = 0;
    int checks = 0;

    task automatic check(input bit cond, input string msg);
        checks++;
        if (!cond) begin
            errors++;
            $display("[FAIL] t=%0t %s", $time, msg);
        end
    endtask

    task automatic cycles(input int n);
        repeat (n) @(negedge clk);
    endtask

    task automatic do_reset();
        rst_n = 0; tx_valid = 0; rx_ready = 0; err_clear = 0; rxd_drv = 1;
        cycles(5);
        rst_n = 1;
        cycles(3);
    endtask

    task automatic set_fmt(input int div, input int pm, input int stops);
        cfg_div        = div[15:0];
        cfg_parity_en  = (pm != 0);
        cfg_parity_odd = (pm == 2);
        cfg_stop2      = (stops == 2);
    endtask

    task automatic push(input [7:0] d);
        @(negedge clk);
        while (!tx_ready) @(negedge clk);
        tx_data = d; tx_valid = 1;
        @(negedge clk);
        tx_valid = 0;
    endtask

    task automatic wait_idle();
        int t = 0;
        while (tx_busy && t < 200000) begin @(negedge clk); t++; end
        check(t < 200000, "timeout waiting for tx idle");
        cycles(cfg_div + 4);
    endtask

    task automatic pop_rx(output [7:0] d, output bit fe, output bit pe);
        int t = 0;
        while (!rx_valid && t < 200000) begin @(negedge clk); t++; end
        check(t < 200000, "timeout waiting for rx_valid");
        d = rx_data; fe = rx_frame_err; pe = rx_parity_err;
        rx_ready = 1;
        @(negedge clk);
        rx_ready = 0;
    endtask

    // Independent monitor of the txd pin: checks start, data, parity, stop.
    task automatic tx_expect(input [7:0] exp, input int pm, input int stops);
        logic [7:0] got;
        int bt = int'(cfg_div);
        begin
            @(negedge txd);
            repeat (bt/2) @(negedge clk);
            check(txd === 1'b0, "tx start bit not low");
            for (int i = 0; i < 8; i++) begin
                repeat (bt) @(negedge clk);
                got[i] = txd;
            end
            check(got === exp, $sformatf("tx data got %02h exp %02h", got, exp));
            if (pm != 0) begin
                repeat (bt) @(negedge clk);
                check(txd === ((^exp) ^ (pm == 2)), $sformatf("tx parity bit wrong for %02h", exp));
            end
            repeat (bt) @(negedge clk);
            check(txd === 1'b1, "tx stop bit 1 not high");
            if (stops == 2) begin
                repeat (bt) @(negedge clk);
                check(txd === 1'b1, "tx stop bit 2 not high");
            end
        end
    endtask

    // Bit-bang one frame into rxd (bit time = bt clocks).
    task automatic drive_frame(input [7:0] d, input int pm, input int stops,
                               input bit bad_par, input bit bad_stop, input int bt);
        begin
            rxd_drv = 0; repeat (bt) @(negedge clk);
            for (int i = 0; i < 8; i++) begin
                rxd_drv = d[i]; repeat (bt) @(negedge clk);
            end
            if (pm != 0) begin
                rxd_drv = ((^d) ^ (pm == 2)) ^ bad_par;
                repeat (bt) @(negedge clk);
            end
            rxd_drv = bad_stop ? 1'b0 : 1'b1;
            repeat (bt) @(negedge clk);
            rxd_drv = 1;
            if (stops == 2) repeat (bt) @(negedge clk);
        end
    endtask

    task automatic loopback(input int n, input string tag);
        logic [7:0] q[$];
        logic [7:0] d, g; bit fe, pe;
        for (int i = 0; i < n; i++) begin
            d = 8'($urandom);
            q.push_back(d);
            push(d);
        end
        for (int i = 0; i < n; i++) begin
            pop_rx(g, fe, pe);
            d = q.pop_front();
            check(g === d, $sformatf("%s loopback byte %0d got %02h exp %02h", tag, i, g, d));
            check(!fe && !pe, $sformatf("%s unexpected error flag on byte %0d", tag, i));
        end
        wait_idle();
        check(!rx_valid, $sformatf("%s rx fifo not empty at end", tag));
        check(!rx_overrun, $sformatf("%s unexpected overrun", tag));
    endtask

    logic [7:0] gd; bit gfe, gpe;
    int divs [4] = '{4, 5, 16, 33};

    initial begin
        $dumpfile("tb_uart.vcd");
        $dumpvars(0, tb_uart);

        // 1. Reset state
        do_reset();
        check(txd === 1'b1, "txd idle high after reset");
        check(tx_ready === 1'b1, "tx_ready after reset");
        check(rx_valid === 1'b0, "rx_valid low after reset");
        check(rx_overrun === 1'b0, "overrun low after reset");
        check(tx_busy === 1'b0, "tx_busy low after reset");

        // 2. Loopback: all formats x several bit times
        loop_en = 1;
        foreach (divs[k])
            for (int pm = 0; pm < 3; pm++)
                for (int st = 1; st <= 2; st++) begin
                    set_fmt(divs[k], pm, st);
                    loopback(8, $sformatf("div=%0d pm=%0d stop=%0d", divs[k], pm, st));
                end

        // 3. TX pin checked independently, including back-to-back frames
        for (int pm = 0; pm < 3; pm++)
            for (int st = 1; st <= 2; st++) begin
                set_fmt(8, pm, st);
                fork
                    begin push(8'hA5); push(8'h00); push(8'hFF); push(8'h3C); end
                    begin tx_expect(8'hA5, pm, st); tx_expect(8'h00, pm, st);
                          tx_expect(8'hFF, pm, st); tx_expect(8'h3C, pm, st); end
                join
                wait_idle();
                // the same frames were looped back into the RX FIFO: check and drain them
                begin
                    logic [7:0] exp4 [4] = '{8'hA5, 8'h00, 8'hFF, 8'h3C};
                    for (int i = 0; i < 4; i++) begin
                        pop_rx(gd, gfe, gpe);
                        check(gd === exp4[i] && !gfe && !gpe,
                              $sformatf("tx monitor loopback byte %0d got %02h", i, gd));
                    end
                    check(!rx_valid, "rx fifo empty after tx monitor test");
                end
            end

        // 4. RX with a bit-banged driver
        loop_en = 0;
        set_fmt(16, 1, 1);                        // even parity, 1 stop
        drive_frame(8'h5A, 1, 1, 0, 0, 16);
        drive_frame(8'hC3, 1, 1, 0, 0, 16);       // back-to-back
        cycles(40);
        pop_rx(gd, gfe, gpe); check(gd === 8'h5A && !gfe && !gpe, $sformatf("rx good frame 1 got %02h fe=%b pe=%b", gd, gfe, gpe));
        pop_rx(gd, gfe, gpe); check(gd === 8'hC3 && !gfe && !gpe, $sformatf("rx good frame 2 got %02h fe=%b pe=%b", gd, gfe, gpe));

        drive_frame(8'h77, 1, 1, 1, 0, 16);       // bad parity
        cycles(40);
        pop_rx(gd, gfe, gpe);
        check(gd === 8'h77 && gpe && !gfe, "rx parity error flagged");

        drive_frame(8'h81, 1, 1, 0, 1, 16);       // bad stop bit
        cycles(40);
        pop_rx(gd, gfe, gpe);
        check(gd === 8'h81 && gfe && !gpe, "rx framing error flagged");

        // break: line low for 30 bit times, then a normal frame
        rxd_drv = 0; cycles(16 * 30); rxd_drv = 1; cycles(16 * 3);
        pop_rx(gd, gfe, gpe);
        check(gd === 8'h00 && gfe, "break gives one frame with framing error");
        cycles(16 * 12);
        check(!rx_valid, "break must not repeat frames");
        drive_frame(8'hE1, 1, 1, 0, 0, 16);
        cycles(40);
        pop_rx(gd, gfe, gpe); check(gd === 8'hE1 && !gfe && !gpe, "rx recovers after break");

        // glitch shorter than half a bit is ignored
        rxd_drv = 0; cycles(3); rxd_drv = 1; cycles(16 * 12);
        check(!rx_valid, "glitch must not create a frame");

        // 5. Baud-rate tolerance (+/- ~3%) at 32 clocks/bit, no parity, 2 stops
        set_fmt(32, 0, 2);
        drive_frame(8'hA7, 0, 2, 0, 0, 31);
        drive_frame(8'h58, 0, 2, 0, 0, 33);
        cycles(80);
        pop_rx(gd, gfe, gpe); check(gd === 8'hA7 && !gfe, "rx tolerates fast sender");
        pop_rx(gd, gfe, gpe); check(gd === 8'h58 && !gfe, "rx tolerates slow sender");

        // 6. Overrun: 9 frames into an 8-deep FIFO
        set_fmt(8, 0, 1);
        for (int i = 0; i < 9; i++) drive_frame(8'(8'h10 + i), 0, 1, 0, 0, 8);
        cycles(20);
        check(rx_overrun, "overrun flag set");
        for (int i = 0; i < 8; i++) begin
            pop_rx(gd, gfe, gpe);
            check(gd === 8'(8'h10 + i), $sformatf("overrun fifo byte %0d got %02h", i, gd));
        end
        check(!rx_valid, "9th byte dropped");
        check(rx_overrun, "overrun is sticky");
        err_clear = 1; @(negedge clk); err_clear = 0; @(negedge clk);
        check(!rx_overrun, "err_clear clears overrun");

        // 7. TX FIFO fills: tx_ready drops and no byte is lost
        loop_en = 1;
        set_fmt(8, 0, 1);
        for (int i = 0; i < 12; i++) push(8'(8'hA0 + i));
        for (int i = 0; i < 12; i++) begin
            pop_rx(gd, gfe, gpe);
            check(gd === 8'(8'hA0 + i), $sformatf("tx fifo stress byte %0d got %02h", i, gd));
        end
        wait_idle();

        // 8. Reset in the middle of a frame returns everything to idle
        set_fmt(16, 0, 1);
        push(8'h55); cycles(40);
        check(tx_busy, "tx busy mid-frame");
        do_reset();
        check(txd === 1'b1 && !tx_busy && !rx_valid && tx_ready, "reset mid-frame returns to idle");

        $display("-----------------------------------------");
        if (errors == 0) $display("PASS: %0d checks passed", checks);
        else             $display("FAIL: %0d of %0d checks failed", errors, checks);
        $display("-----------------------------------------");
        if (errors != 0) $fatal(1, "testbench failed");
        $finish;
    end

    initial begin
        #200_000_000;
        $fatal(1, "watchdog timeout");
    end
endmodule
