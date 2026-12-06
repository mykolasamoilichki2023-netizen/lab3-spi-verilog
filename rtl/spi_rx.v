// ============================================================================
// spi_rx.v - приймач (Rx) SPI Master
// Зсувний регістр, що побітно збирає байт із лінії MISO, старшим бітом уперед.
// У режимі SPI 0 вхід MISO зчитується на наростаючому фронті SCK.
// ============================================================================
module spi_rx #(
    parameter DATA_WIDTH = 8                 // розрядність слова
)(
    input  wire                  clk,        // системний тактовий сигнал
    input  wire                  rst_n,      // асинхронне скидання, активний 0
    input  wire                  clear,      // імпульс: очистити регістр перед прийомом
    input  wire                  sample,     // імпульс: зчитати біт (наростаючий фронт SCK)
    input  wire                  miso,       // вхід даних Master In Slave Out
    output wire [DATA_WIDTH-1:0] rx_shreg    // поточний вміст приймального регістра
);
    // Внутрішній зсувний регістр приймача
    reg [DATA_WIDTH-1:0] shreg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            shreg <= {DATA_WIDTH{1'b0}};
        else if (clear)
            shreg <= {DATA_WIDTH{1'b0}};
        else if (sample)
            shreg <= {shreg[DATA_WIDTH-2:0], miso};    // новий біт заходить справа
    end

    assign rx_shreg = shreg;
endmodule
