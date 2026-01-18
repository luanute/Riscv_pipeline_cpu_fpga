// ============================================================================
// simpleuart.v
// UART đơn giản cho SoC RISC-V, dùng được với bus memory-mapped
//
// - Có 2 "thanh ghi":
//   + DIV  : cấu hình baud (cfg_divider)
//   + DATA : ghi = gửi byte (TX), đ�?c = nhận byte (RX)
//
// - Cách xài từ phía MMIO wrapper:
//   * GHI DIV:
//       reg_div_we != 0, reg_div_di = giá trị mới
//   * GHI DATA (TX):
//       reg_dat_we = 1, reg_dat_di[7:0] = byte cần gửi
//   * �?ỌC DATA (RX):
//       reg_dat_re = 1, đ�?c reg_dat_do[7:0]
//   * TRẠNG TH�?I TX:
//       reg_dat_wait = 1 --> đang bận (chưa gửi xong frame hiện tại)
//
// - DEFAULT_DIV:
//    gần bằng: Fclk / baud
//    ví dụ: clk = 50 MHz, baud = 115200
//      DEFAULT_DIV ≈ 50_000_000 / 115200 ≈ 434
// ============================================================================

module simpleuart #(
    parameter integer DEFAULT_DIV = 1   // chia clock mặc định để ra baud
)(
    input               clk,
    input               resetn,         // active-low reset

    // Chân UART ngoài
    output              ser_tx,
    input               ser_rx,

    // Thanh ghi DIV (baud divider)
    input       [3:0]   reg_div_we,     // byte-enable ghi DIV
    input       [31:0]  reg_div_di,
    output      [31:0]  reg_div_do,

    // Thanh ghi DATA (TX/RX)
    input               reg_dat_we,     // 1 = ghi byte TX
    input               reg_dat_re,     // 1 = đ�?c byte RX (clear flag)
    input       [31:0]  reg_dat_di,     // chỉ dùng [7:0] cho TX
    output      [31:0]  reg_dat_do,     // byte RX trong [7:0], nếu chưa có = 0xFFFF_FFFF
    output              reg_dat_wait,    // 1 = TX đang bận (chưa sẵn sàng nhận byte mới)
    output              reg_dat_rx_valid
);

    // =========================================================================
    // 1. Thanh ghi cấu hình baud: cfg_divider
    // =========================================================================

    reg [31:0] cfg_divider;

    assign reg_div_do = cfg_divider;

    always @(posedge clk) begin
        if (resetn) begin
            cfg_divider <= DEFAULT_DIV;
        end else begin
            // ghi từng byte nếu reg_div_we cho phép
            if (reg_div_we[0]) cfg_divider[ 7:0]  <= reg_div_di[7:0];
            if (reg_div_we[1]) cfg_divider[15:8]  <= reg_div_di[15:8];
            if (reg_div_we[2]) cfg_divider[23:16] <= reg_div_di[23:16];
            if (reg_div_we[3]) cfg_divider[31:24] <= reg_div_di[31:24];
        end
    end

    // =========================================================================
    // 2. RX logic: nhận 1 byte UART vào buffer, có c�? valid
    // =========================================================================

    // Trạng thái state: 0=IDLE, 1=canh giữa start bit, 2..9=data bits, 10=stop
    reg  [3:0]  recv_state;
    reg  [31:0] recv_divcnt;
    reg  [7:0]  recv_pattern;   // shift register nhận data
    reg  [7:0]  recv_buf_data;  // byte đã nhận xong
    reg         recv_buf_valid; // =1 khi có byte mới chưa đ�?c

    // Nếu có dữ liệu thì trả byte trong [7:0], nếu không thì trả 0xFFFF_FFFF
    assign reg_dat_do = recv_buf_valid ? {24'h000000, recv_buf_data} : 32'hFFFF_FFFF;

    always @(posedge clk) begin
        if (resetn) begin
            recv_state     <= 0;
            recv_divcnt    <= 0;
            recv_pattern   <= 0;
            recv_buf_data  <= 0;
            recv_buf_valid <= 0;
        end else begin
            // Tăng counter chia baud
            recv_divcnt <= recv_divcnt + 1;

            // Khi CPU đ�?c DATA (reg_dat_re), clear c�? valid
            if (reg_dat_re)
                recv_buf_valid <= 0;

            case (recv_state)
                4'd0: begin
                    // IDLE: ch�? start bit (ser_rx kéo xuống 0)
                    if (!ser_rx) begin
                        recv_state  <= 4'd1;
                        recv_divcnt <= 0;
                    end
                end

                4'd1: begin
                    // Ch�? nửa bit để canh giữa start bit
                    if (2 * recv_divcnt > cfg_divider) begin
                        recv_state  <= 4'd2;
                        recv_divcnt <= 0;
                        recv_pattern <= 8'd0;
                    end
                end

                4'd10: begin
                    // STOP bit: ch�? thêm 1 chu kỳ bit rồi chốt dữ liệu
                    if (recv_divcnt > cfg_divider) begin
                        recv_buf_data  <= recv_pattern;
                        recv_buf_valid <= 1;
                        recv_state     <= 4'd0;   // quay v�? IDLE
                    end
                end

                default: begin
                    // Các state 2..9: nhận 8 bit data
                    if (recv_divcnt > cfg_divider) begin
                        // Mỗi bit time: dịch 1 bit mới vào MSB
                        recv_pattern <= {ser_rx, recv_pattern[7:1]};
                        recv_state   <= recv_state + 1;
                        recv_divcnt  <= 0;
                    end
                end
            endcase
        end
    end
    assign reg_dat_rx_valid = recv_buf_valid;
    // =========================================================================
    // 3. TX logic: gửi 1 frame 10 bit (start + 8 data + stop)
    // =========================================================================

    reg  [9:0]  send_pattern;   // shift register frame TX
    reg  [3:0]  send_bitcnt;    // số bit còn lại để gửi (0 = idle)
    reg  [31:0] send_divcnt;    // counter chia baud
    reg         send_dummy;     // gửi 1 frame "dummy" sau khi đổi DIV

    // TX line là LSB của send_pattern
    assign ser_tx = send_pattern[0];

    // TX đang bận khi còn bit đang gửi hoặc còn dummy
    assign reg_dat_wait = (send_bitcnt != 0) || send_dummy;

    always @(posedge clk) begin
        if (resetn) begin
            // Idle: line ở mức 1, không gửi gì
            send_pattern <= 10'b11_1111_1111;
            send_bitcnt  <= 0;
            send_divcnt  <= 0;
            send_dummy   <= 1; // sau reset gửi 1 frame idle
        end else begin
            // Mỗi clock: tăng counter chia baud
            send_divcnt <= send_divcnt + 1;

            // Nếu viết lại DIV -> gửi 1 dummy frame để ổn định baud mới
            if (|reg_div_we)
                send_dummy <= 1;

            if (send_dummy && !send_bitcnt) begin
                // Gửi 1 frame dummy toàn 1 (line idle), chỉ để ổn định pha
                send_pattern <= 10'b11_1111_1111;
                send_bitcnt  <= 10;
                send_divcnt  <= 0;
                send_dummy   <= 0;
            end else begin
                if (reg_dat_we && !send_bitcnt) begin
                    // CPU ghi byte mới: tạo frame [stop=1][data8][start=0]
                    send_pattern <= {1'b1, reg_dat_di[7:0], 1'b0};
                    send_bitcnt  <= 10;
                    send_divcnt  <= 0;
                end else if (send_bitcnt != 0 && send_divcnt > cfg_divider) begin
                    // Hết 1 chu kỳ bit: dịch sang phải, bơm 1 vào MSB (idle)
                    send_pattern <= {1'b1, send_pattern[9:1]};
                    send_bitcnt  <= send_bitcnt - 1;
                    send_divcnt  <= 0;
                end
            end
        end
    end

endmodule
