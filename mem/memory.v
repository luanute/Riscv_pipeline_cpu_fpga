// main_mem.v

module memory #(
    parameter ADDR_WIDTH = 12  // 2^12 word = 4096 word = 16KB
)(
    input  wire              clk,

    // ===== Instruction port (IF stage) =====
    input  wire              rst,        // reset active-high
    input  wire              flush,     
    input  wire              if_en,     

    input  wire [31:0]       pc,         
    output reg  [31:0]       instr,      
    // ===== Data port (MEM stage) =====
    input  wire [31:0]       data_addr, 
    input  wire [31:0]       data_wdata, 
    input  wire [3:0]        data_wstrb, 
    output reg  [31:0]       data_rdata  
);


    // 16KB = 4096 word x 32-bit
    (* ram_style = "block" *)
    reg [31:0] mem [0:(1<<ADDR_WIDTH)-1];

    initial begin
        $readmemh("firmware.hex", mem);
    end

    wire [ADDR_WIDTH-1:0] pc_word_addr   = pc[ADDR_WIDTH+1:2];
    wire [ADDR_WIDTH-1:0] data_word_addr = data_addr[ADDR_WIDTH+1:2];
    
    wire [31:0] if_intruction;
    assign if_intruction = (flush)? 32'h0000_0013 : mem[pc_word_addr];

    // ===== Port A: Instruction side (IF) =====
    always @(posedge clk) begin
        if (rst) begin
            instr <=  32'h0000_0000;              // reset -> NOP
        end else if (flush) begin
            instr <= 32'h0000_0013;              // flush -> NOP
        end else if (if_en) begin
            instr <= mem[pc_word_addr]; 
        end

    end

    // ===== Port B: Data side (MEM) =====
    always @(posedge clk) begin
        // Ghi theo byte-enable
        if (data_wstrb[0]) mem[data_word_addr][7:0]   <= data_wdata[7:0];
        if (data_wstrb[1]) mem[data_word_addr][15:8]  <= data_wdata[15:8];
        if (data_wstrb[2]) mem[data_word_addr][23:16] <= data_wdata[23:16];
        if (data_wstrb[3]) mem[data_word_addr][31:24] <= data_wdata[31:24];

        data_rdata <= mem[data_word_addr];
    end

endmodule
