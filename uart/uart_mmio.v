// uart_mmio.v
// Memory-mapped UART, b�?c quanh simpleuart:
//  - 0x00 : DIV    (baud divider)
//  - 0x04 : DATA   (write = TX, read = RX)
//  - 0x08 : STATUS (bit0 = TX ready)

module uart_mmio #(
    parameter integer DEFAULT_DIV = 1
)(
    input  wire        clk,
    input  wire        rst,

    // Bus từ core
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,    
    input  wire        ren,      
    output wire [31:0] rdata,    

    // UART pins
    output wire        ser_tx,
    input  wire        ser_rx
);
    // offset theo word: 0x00, 0x04, 0x08 ...
    wire [1:0] word_off = addr[3:2];

    wire sel_div   = (word_off == 2'b00); // 0x00
    wire sel_data  = (word_off == 2'b01); // 0x04
    wire sel_stat  = (word_off == 2'b10); // 0x08

    // Kết nối sang simpleuart
    wire [3:0]  reg_div_we;
    wire [31:0] reg_div_di;
    wire [31:0] reg_div_do;

    wire        reg_dat_we;
    wire        reg_dat_re;
    wire [31:0] reg_dat_di;
    wire [31:0] reg_dat_do;
    wire        reg_dat_wait;
    wire        reg_dat_rx_valid;

    // Ghi DIV (baud divider)
    assign reg_div_we = (wstrb != 4'b0000 && sel_div) ? wstrb : 4'b0000;
    assign reg_div_di = wdata;

    // Ghi DATA (TX)
    assign reg_dat_we = (wstrb != 4'b0000) && sel_data;
    assign reg_dat_di = wdata;

    // �?�?c DATA (RX)
    assign reg_dat_re = ren && sel_data;

    // Core UART gốc
    simpleuart #(
        .DEFAULT_DIV(DEFAULT_DIV)
    ) u_simpleuart (
        .clk          (clk),
        .resetn       (rst),

        .ser_tx       (ser_tx),
        .ser_rx       (ser_rx),

        .reg_div_we   (reg_div_we),
        .reg_div_di   (reg_div_di),
        .reg_div_do   (reg_div_do),

        .reg_dat_we   (reg_dat_we),
        .reg_dat_re   (reg_dat_re),
        .reg_dat_di   (reg_dat_di),
        .reg_dat_do   (reg_dat_do),
        .reg_dat_wait (reg_dat_wait),
        .reg_dat_rx_valid (reg_dat_rx_valid) 
    );

    // -------------------------------------------------
    // Read mux (combinational) 
    // -------------------------------------------------
    reg  [31:0] rdata_reg;
    reg  [31:0] rdata_comb;

   

 always @(*) begin
        rdata_comb = 32'h0000_0000;

        if (sel_div) begin
            rdata_comb = reg_div_do;
        end else if (sel_data) begin
            rdata_comb = reg_dat_do;
        end else if (sel_stat) begin
            // bit0 = TX ready (1 = có thể ghi)
            rdata_comb = {30'b0, reg_dat_rx_valid, ~reg_dat_wait};
        end
    end

    // sync 1 chu kỳ khi ren = 1
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rdata_reg <= 32'h0000_0000;
        end else if (ren) begin
            rdata_reg <= rdata_comb;
        end
    end

    assign rdata = rdata_reg;

endmodule
