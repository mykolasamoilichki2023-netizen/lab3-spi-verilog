// ============================================================================
// spi_tx.v - передавач (Tx) SPI Master
// Зсувний регістр, що побітно видає байт на лінію MOSI, старшим бітом уперед.
// Режим SPI 0 (CPOL = 0, CPHA = 0): MOSI змінюється на спадному фронті SCK,
// а слейв зчитує його на наростаючому.
// ============================================================================
module spi_tx #(
    parameter DATA_WIDTH = 8                 // розрядність слова
)(
    input  wire                  clk,        // системний тактовий сигнал
    input  wire                  rst_n,      // асинхронне скидання, активний 0
    input  wire                  load,       // імпульс: завантажити tx_data у регістр
    input  wire                  shift,      // імпульс: зсунути регістр (спадний фронт SCK)
    input  wire [DATA_WIDTH-1:0] tx_data,    // байт для передачі
    output wire                  mosi        // вихід даних Master Out Slave In
);
    // Внутрішній зсувний регістр передавача
    reg [DATA_WIDTH-1:0] shreg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            shreg <= {DATA_WIDTH{1'b0}};
        else if (load)
            shreg <= tx_data;                          // паралельне завантаження
        else if (shift)
            shreg <= {shreg[DATA_WIDTH-2:0], 1'b0};    // зсув уліво: наступний біт на MSB
    end

    // На лінію MOSI завжди подається старший біт регістра
    assign mosi = shreg[DATA_WIDTH-1];
endmodule
