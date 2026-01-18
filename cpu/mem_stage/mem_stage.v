// mem_stage.v
// MEM stage "đ�?i mới": không chứa RAM,
// map sang bus + decode store_type -> data_wen[3:0]

module mem_stage (
    // Tín hiệu từ EX/MEM pipeline
    input  wire [31:0] result,          // địa chỉ (ALU result)
    input  wire [31:0] op2_data,        // dữ liệu cần store
    input  wire        mem_write,       // 1 = store, 0 = load/khác
    input  wire [1:0]  store_type,      // 2'b00=SB, 2'b01=SH, 2'b10=SW
    input  wire [2:0]  load_type,       // LB/LH/LW/LBU/LHU (chuyển tiếp không dùng)

    // Bus dữ liệu từ ngoài (DMEM + PERIPH)
    input  wire [31:0] bus_rdata,       // dữ liệu đ�?c từ DMEM/periph

    // Bus xuất ra ngoài core
    output reg  [3:0]  data_wen,        // byte-enable: 1111=SW, 0011=SH, 0001=SB
    output wire [31:0] data_addr,       // địa chỉ gửi ra bus
    output wire [31:0] data_wdata,      // dữ liệu gửi ra bus

    // Tín hiệu đưa vào MEM/WB pipeline
    output wire [31:0] read_data,       // dữ liệu load full word
    output wire [31:0] calculated_result,
    output wire [2:0]  mem_load_type_out
);
    // �?ịa chỉ/dữ liệu ra bus đơn giản là ALU result + op2
    assign data_addr          = result;
    assign data_wdata         = op2_data;
    assign read_data          = bus_rdata;
    assign calculated_result  = result;
    assign mem_load_type_out  = load_type; // chuyển tiếp cho MEM/WB

    // Decode store_type -> wen[3:0]
    always @(*) begin
        data_wen = 4'b0000;
        if (mem_write) begin
            case (store_type)
                2'b00: begin // SB
                    case (result[1:0])
                        2'b00: data_wen = 4'b0001;
                        2'b01: data_wen = 4'b0010;
                        2'b10: data_wen = 4'b0100;
                        2'b11: data_wen = 4'b1000;
                    endcase
                end
                2'b01: begin // SH
                    case (result[1])
                        1'b0: data_wen = 4'b0011; // 2 byte thấp
                        1'b1: data_wen = 4'b1100; // 2 byte cao
                    endcase
                end
                2'b10: begin // SW
                    data_wen = 4'b1111;
                end
                default: data_wen = 4'b0000;
            endcase
        end
    end

endmodule
