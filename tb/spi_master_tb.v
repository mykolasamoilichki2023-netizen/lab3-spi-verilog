// ============================================================================
// spi_master_tb.v - тестбенч для SPI Master
// - генерує clk 50 МГц і сигнал скидання;
// - подає тестові байти на вхід передавача (tx_data);
// - містить поведінкову модель SPI Slave (режим 0), яка приймає MOSI і
//   одночасно передає свій байт по MISO (перевірка приймача);
// - автоматично порівнює результати і виводить PASS/FAIL;
// - записує осцилограми у файл spi_master_tb.vcd для GTKWave.
// ============================================================================
`timescale 1ns/1ps

module spi_master_tb;
    localparam DATA_WIDTH = 8;
    localparam CLK_DIV    = 4;               // SCK = 50 МГц / 8 = 6.25 МГц

    // ---------------- сигнали master ----------------
    reg                   clk = 1'b0;
    reg                   rst_n = 1'b0;
    reg                   start = 1'b0;
    reg  [DATA_WIDTH-1:0] tx_data = 0;
    wire [DATA_WIDTH-1:0] rx_data;
    wire                  busy, done;
    wire                  sck, mosi, ss_n;
    wire                  miso;

    // ---------------- пристрій, що тестується (DUT) ----------------
    spi_master #(.DATA_WIDTH(DATA_WIDTH), .CLK_DIV(CLK_DIV)) dut (
        .clk(clk), .rst_n(rst_n), .start(start),
        .tx_data(tx_data), .rx_data(rx_data),
        .busy(busy), .done(done),
        .sck(sck), .mosi(mosi), .miso(miso), .ss_n(ss_n)
    );

    // тактовий генератор: період 20 нс (50 МГц)
    always #10 clk = ~clk;

    // ---------------- модель SPI Slave (режим 0) ----------------
    reg [DATA_WIDTH-1:0] slave_tx = 0;       // що слейв відправляє майстру
    reg [DATA_WIDTH-1:0] slave_shreg = 0;    // зсувний регістр слейва
    reg [DATA_WIDTH-1:0] slave_rx = 0;       // що слейв прийняв від майстра

    assign miso = ss_n ? 1'bz : slave_shreg[DATA_WIDTH-1];

    always @(negedge ss_n) slave_shreg <= slave_tx;           // початок транзакції
    always @(posedge sck) if (!ss_n) slave_rx <= {slave_rx[DATA_WIDTH-2:0], mosi};
    always @(negedge sck) if (!ss_n) slave_shreg <= {slave_shreg[DATA_WIDTH-2:0], 1'b0};

    // ---------------- задача: одна транзакція з перевіркою ----------------
    integer errors = 0;
    integer tests  = 0;

    task transfer(input [DATA_WIDTH-1:0] m_byte, input [DATA_WIDTH-1:0] s_byte);
        begin
            slave_tx = s_byte;
            @(posedge clk);
            tx_data <= m_byte;
            start   <= 1'b1;
            @(posedge clk);
            start   <= 1'b0;
            @(posedge done);
            @(posedge clk);
            tests = tests + 1;
            if (slave_rx !== m_byte || rx_data !== s_byte) begin
                errors = errors + 1;
                $display("FAIL: master->slave 0x%h (got 0x%h), slave->master 0x%h (got 0x%h)",
                         m_byte, slave_rx, s_byte, rx_data);
            end else
                $display("PASS: master->slave 0x%h, slave->master 0x%h", m_byte, rx_data);
            repeat (5) @(posedge clk);       // пауза між транзакціями
        end
    endtask

    // ---------------- сценарій тесту ----------------
    initial begin
        $dumpfile("spi_master_tb.vcd");
        $dumpvars(0, spi_master_tb);

        repeat (3) @(posedge clk);
        rst_n = 1'b1;                        // знімаємо скидання
        repeat (3) @(posedge clk);

        transfer(8'hA5, 8'h3C);              // чергування бітів
        transfer(8'hFF, 8'h00);              // усі одиниці / усі нулі
        transfer(8'h00, 8'hFF);
        transfer(8'h5A, 8'hC3);
        transfer(8'h81, 8'h7E);              // крайні біти
        transfer(8'hAF, 8'hD9);              // перші байти мого GUID: af, d9

        $display("--------------------------------------------");
        if (errors == 0)
            $display("ALL TESTS PASSED: %0d/%0d", tests, tests);
        else
            $display("TESTS FAILED: %0d errors of %0d", errors, tests);
        $finish;
    end
endmodule
