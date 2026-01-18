module gpio_mmio (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    input  wire        ren,
    output reg  [31:0] rdata, 
    output wire [7:0]  leds
);
    reg [31:0] led_reg;

    // Ghi LED
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            led_reg <= 32'h0000_0000;
        end else begin
                 if (wstrb[0]) led_reg[7:0]   <= wdata[7:0];
                 if (wstrb[1]) led_reg[15:8]  <= wdata[15:8];
                 if (wstrb[2]) led_reg[23:16] <= wdata[23:16];
                 if (wstrb[3]) led_reg[31:24] <= wdata[31:24];
            end
        end
    

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rdata <= 32'h0000_0000;
        end else if (ren) begin
            rdata <= led_reg;
        end
    end

    assign leds = led_reg[7:0];

endmodule