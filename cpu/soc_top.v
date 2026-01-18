// soc_top.v

module soc_top (
    input  wire        clk,
    input  wire        rst,

    output wire        uart_tx,
    input  wire        uart_rx,
    output wire [7:0]  leds
  );

/*
reg  [15:0] por_cnt = 16'h0000;
wire        rst     = ~por_cnt[15];  // rst = 1 khi por_cnt[15]==0

always @(posedge clk) begin
    if (!por_cnt[15]) begin
        por_cnt <= por_cnt + 1'b1;
    end
end
*/
  wire [31:0] imem_addr;
  wire [31:0] instr;
  wire        if_flush;
  wire        if_en;

  wire [31:0] mem_addr;
  wire [31:0] mem_wdata;
  wire [3:0]  mem_wstrb;
  wire [31:0] mem_rdata;

  rv32_core core (
              .clk        (clk),
              .rst       (rst),

              .instr_addr  (imem_addr),
              .instr_rdata (instr),
              .pipeline_flush   (if_flush),
              .pipeline_en      (if_en),

              .data_addr   (mem_addr),
              .data_wdata  (mem_wdata),
              .data_wen  (mem_wstrb),
              .data_rdata  (mem_rdata)
            );

  // -------------------------
  // main_mem: 16KB @ 0x0000_0000
  // -------------------------
  wire [31:0] main_rdata;
  // Gating wstrb cho main_mem để tránh ghi nhầm khi truy cập MMIO
  wire [3:0] main_wstrb;

  memory #(
             .ADDR_WIDTH(12)   // 16KB = 4096 word
           ) mem (
             .clk        (clk),
             // IF port
             .rst        (rst),     
             .flush      (if_flush),
             .if_en      (if_en),
             .pc         (imem_addr),
             .instr      (instr),

             // MEM port
             .data_addr  (mem_addr),
             .data_wdata (mem_wdata),
             .data_wstrb (main_wstrb),
             .data_rdata (main_rdata)
           );

  // -------------------------
  // Memory map MMIO
  // -------------------------
  // Main memory logic: 0x0000_0000 .. 0x0000_3FFF (16KB)
  localparam MAIN_BASE = 32'h0000_0000;
  localparam MAIN_SIZE = 32'h0000_4000;

  // UART base: 0x4000_0000
  localparam UART_BASE = 32'h4000_0000;
  // LED base:  0x4000_1000
  localparam LED_BASE  = 32'h4000_1000;

  // Ch�?n vùng main_mem
  wire sel_main = (mem_addr[31:14] == MAIN_BASE[31:14]);

  // Ch�?n vùng UART 
  wire sel_uart = (mem_addr[31:12] == UART_BASE[31:12]);
  // Ch�?n vùng LED
  wire sel_led  = (mem_addr[31:12] == LED_BASE[31:12]);



  // Ghi vào main_mem chỉ khi địa chỉ thuộc vùng main
  assign main_wstrb = sel_main ? mem_wstrb : 4'b0000;
 
  
  reg sel_main_q, sel_uart_q, sel_led_q;

  always @(posedge clk or posedge rst)begin
      if (rst) begin
          sel_main_q <= 1'b0;
          sel_uart_q <= 1'b0;
          sel_led_q  <= 1'b0;
      end else begin
          // chốt select của lệnh N để dùng cho data trả v�? ở chu kỳ N+1
          sel_main_q <= sel_main;
          sel_uart_q <= sel_uart;
          sel_led_q  <= sel_led;
      end
  end


  // Rdata từ peripheral
  wire [31:0] uart_rdata;
  wire [31:0] led_rdata;

  // -------------------------
  // UART MMIO inst
  // -------------------------
  uart_mmio #(
              // DEFAULT_DIV = f_clk / (baud * 2) (tuỳ simpleuart)
              // VD: clk = 50MHz, baud = 115200:
              // DEFAULT_DIV ≈ 50_000_000 / (115200) ≈ 434
              .DEFAULT_DIV(434)
            ) uart (
              .clk   (clk),
              .rst  (rst),
              .addr  (mem_addr),
              .wdata (mem_wdata),
              .wstrb (sel_uart ? mem_wstrb : 4'b0000),
              .ren   (sel_uart && (mem_wstrb == 4'b0000)),
              .rdata (uart_rdata),
              .ser_tx(uart_tx),
              .ser_rx(uart_rx)
            );

  // -------------------------
  // LED MMIO inst
  // -------------------------
  gpio_mmio led (
             .clk   (clk),
             .rst  (rst),
             .wdata (mem_wdata),
             .wstrb (sel_led ? mem_wstrb : 4'b0000),
             .ren   (sel_led && (mem_wstrb == 4'b0000)),

             .rdata (led_rdata),

             .leds  (leds)
           );

  // -------------------------
  // Mux wb
  // -------------------------
  assign mem_rdata =
         sel_main_q ? main_rdata :
         sel_uart_q ? uart_rdata :
         sel_led_q  ? led_rdata  :
         32'h0000_0000;  // default

endmodule
