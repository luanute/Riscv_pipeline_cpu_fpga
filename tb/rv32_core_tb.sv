`timescale 1ns/1ps

module tb_soc_top;

    //================================================================
    // Clock & reset
    //================================================================
    reg clk = 0;
    reg rst = 1;     // active-high

    // UART & LED
    wire uart_tx;
    reg  uart_rx = 1'b1;   // RX idle (kh?ng d?ng)
    wire [7:0] leds;

    // Clock 50 MHz
    localparam integer CLK_FREQ_HZ   = 50_000_000;
    localparam integer CLK_PERIOD_NS = 20;           // 1/50MHz = 20ns
    localparam integer HALF_PERIOD   = CLK_PERIOD_NS/2;

    // Clock generator
    always #(HALF_PERIOD) clk = ~clk;

    //================================================================
    // DUT: SoC top
    //================================================================
    soc_top dut (
        .clk     (clk),
        .rst     (rst),
        .uart_tx (uart_tx),
        .uart_rx (uart_rx),
        .leds    (leds)
    );

    //================================================================
    // RESET + th?i gian m? ph?ng
    //================================================================
    initial begin
        // Gi? reset ~10 chu k?
        rst = 1'b1;
        repeat (10) @(posedge clk);
        rst = 1'b0;

        // Ch?y kho?ng 100 ms @50MHz (?? cho UART + LED)
        repeat (5_000_000) @(posedge clk); // 5e6 / 50e6 = 0.1 s

        $display("\n[TB] H?t th?i gian m? ph?ng, finish.\n");
        $finish;
    end

    //================================================================
    // Monitor LED (??i gi? tr? th? in ra)
    //================================================================
    reg [7:0] leds_q;
    initial leds_q = 8'hXX;

    always @(posedge clk) begin
        if (!rst && leds !== leds_q) begin
            $display("[%0t ns] LEDS = 0x%02h", $time, leds);
            leds_q <= leds;
        end
    end

    //================================================================
    // UART monitor: nghe tr?c ti?p byte CPU ghi v?o UART DATA
    //
    //  - B?n trong soc_top c? instance:
    //        uart_mmio u_uart ( ... );
    //  - Khi core ghi d? li?u: u_uart.reg_dat_we = 1,
    //    byte g?i n?m trong u_uart.reg_dat_di[7:0]
    //================================================================
    wire [7:0] dbg_uart_tx_data;
    wire       dbg_uart_tx_we;

    // Hierarchy: dut (soc_top) -> u_uart (uart_mmio)
    assign dbg_uart_tx_data = dut.uart.reg_dat_di[7:0];
    assign dbg_uart_tx_we   = dut.uart.reg_dat_we;

    always @(posedge clk) begin
        if (!rst && dbg_uart_tx_we) begin
            if (dbg_uart_tx_data >= 8'h20 && dbg_uart_tx_data <= 8'h7E)
                $write("%c", dbg_uart_tx_data);      // k? t? in ???c
            else if (dbg_uart_tx_data == 8'h0A)
                $write("\n");                        // newline
            else if (dbg_uart_tx_data == 8'h0D)
                ;                                     // b? qua CR
            else
                $write("[0x%02h]", dbg_uart_tx_data); // byte l?
        end
    end

endmodule
