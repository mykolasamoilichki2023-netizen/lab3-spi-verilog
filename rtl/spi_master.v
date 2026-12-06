// ============================================================================
// spi_master.v - верхній модуль SPI Master (варіант 18: SPI, Verilog)
//
// Режим SPI 0: CPOL = 0 (у спокої SCK = 0), CPHA = 0 (дані зчитуються на
// наростаючому фронті, змінюються на спадному). Повний дуплекс: за одну
// транзакцію одночасно передається tx_data по MOSI і приймається rx_data по MISO.
//
// Частота SCK = f_clk / (2 * CLK_DIV). Наприклад, при f_clk = 50 МГц і
// CLK_DIV = 4 отримуємо SCK = 6.25 МГц.
//
// Скінченний автомат (FSM):
//   IDLE     - очікування start; SS_n = 1, SCK = 0
//   SETUP    - SS_n = 0, завантаження Tx-регістра; витримка пів періоду SCK,
//              щоб перший біт на MOSI встиг встановитися
//   TRANSFER - генерація 2*DATA_WIDTH фронтів SCK: на наростаючому зчитуємо
//              MISO (spi_rx), на спадному зсуваємо MOSI (spi_tx)
//   DONE     - SS_n = 1, фіксація прийнятого байта, імпульс done; перехід в IDLE
// ============================================================================
module spi_master #(
    parameter DATA_WIDTH = 8,                // розрядність слова
    parameter CLK_DIV    = 4                 // півперіод SCK у тактах clk (>= 1)
)(
    input  wire                  clk,        // системний тактовий сигнал
    input  wire                  rst_n,      // асинхронне скидання, активний 0
    input  wire                  start,      // імпульс запуску транзакції
    input  wire [DATA_WIDTH-1:0] tx_data,    // байт, який треба передати
    output reg  [DATA_WIDTH-1:0] rx_data,    // прийнятий байт (дійсний після done)
    output wire                  busy,       // 1 - триває транзакція
    output reg                   done,       // імпульс на 1 такт: транзакція завершена
    // лінії інтерфейсу SPI
    output reg                   sck,        // тактовий сигнал SPI
    output wire                  mosi,       // Master Out Slave In
    input  wire                  miso,       // Master In Slave Out
    output reg                   ss_n        // вибір слейва, активний 0
);
    // ---------------- кодування станів FSM ----------------
    localparam [1:0] S_IDLE     = 2'd0,
                     S_SETUP    = 2'd1,
                     S_TRANSFER = 2'd2,
                     S_DONE     = 2'd3;

    reg [1:0] state;

    // ---------------- дільник частоти ----------------
    // div_cnt рахує такти clk; tick = 1 раз на CLK_DIV тактів (пів періоду SCK)
    reg  [$clog2(CLK_DIV+1)-1:0] div_cnt;
    wire tick = (div_cnt == CLK_DIV-1);

    // лічильник фронтів SCK у поточній транзакції (0 .. 2*DATA_WIDTH)
    reg  [$clog2(2*DATA_WIDTH+1)-1:0] edge_cnt;

    // ---------------- керуючі імпульси для Tx/Rx ----------------
    wire load   = (state == S_IDLE) && start;                     // завантажити Tx, очистити Rx
    wire sample = (state == S_TRANSFER) && tick && (sck == 1'b0); // наростаючий фронт SCK
    wire shift  = (state == S_TRANSFER) && tick && (sck == 1'b1); // спадний фронт SCK

    wire [DATA_WIDTH-1:0] rx_shreg;

    assign busy = (state != S_IDLE);

    // ---------------- підмодулі передавача і приймача ----------------
    spi_tx #(.DATA_WIDTH(DATA_WIDTH)) u_tx (
        .clk     (clk),
        .rst_n   (rst_n),
        .load    (load),
        .shift   (shift),
        .tx_data (tx_data),
        .mosi    (mosi)
    );

    spi_rx #(.DATA_WIDTH(DATA_WIDTH)) u_rx (
        .clk      (clk),
        .rst_n    (rst_n),
        .clear    (load),
        .sample   (sample),
        .miso     (miso),
        .rx_shreg (rx_shreg)
    );

    // ---------------- скінченний автомат ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= S_IDLE;
            div_cnt  <= 0;
            edge_cnt <= 0;
            sck      <= 1'b0;
            ss_n     <= 1'b1;
            done     <= 1'b0;
            rx_data  <= {DATA_WIDTH{1'b0}};
        end else begin
            done <= 1'b0;                                  // done - лише 1 такт

            case (state)
                S_IDLE: begin
                    sck      <= 1'b0;
                    ss_n     <= 1'b1;
                    div_cnt  <= 0;
                    edge_cnt <= 0;
                    if (start) begin
                        ss_n  <= 1'b0;                     // вибираємо слейв
                        state <= S_SETUP;
                    end
                end

                S_SETUP: begin                             // витримка пів періоду SCK
                    div_cnt <= tick ? 0 : div_cnt + 1'b1;
                    if (tick)
                        state <= S_TRANSFER;
                end

                S_TRANSFER: begin
                    div_cnt <= tick ? 0 : div_cnt + 1'b1;
                    if (tick) begin
                        sck      <= ~sck;                  // формуємо фронт SCK
                        edge_cnt <= edge_cnt + 1'b1;
                        if (edge_cnt == 2*DATA_WIDTH-1)    // останній (спадний) фронт
                            state <= S_DONE;
                    end
                end

                S_DONE: begin
                    ss_n    <= 1'b1;                       // знімаємо вибір слейва
                    rx_data <= rx_shreg;                   // фіксуємо прийнятий байт
                    done    <= 1'b1;
                    state   <= S_IDLE;
                end
            endcase
        end
    end
endmodule
