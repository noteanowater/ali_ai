`timescale 1ns/1ps
// Register configuration over SPI -> APB.
//   write: 8'h8E + addr[31:0] + data[31:0] + IDLE_CLKS zeros   (MSB first)
//   read : 8'h81 + addr[31:0], then keep clocking zeros until MISO
//          returns 8'h81 + rdata[31:0], + IDLE_CLKS zeros
// SPI mode 0: MOSI changes while SCK is low, both sides sample on posedge.
module tb_ES_SPI_INTF_APB;

parameter SCK_HALF  = 50;   // ns, 10 MHz SCK
parameter CLK_HALF  = 5;    // ns, 100 MHz SPI_CLK
parameter IDLE_CLKS = 16;   // trailing clocks with MOSI = 0
parameter WAITS     = 0;    // APB slave wait states

reg sck = 0, mosi = 0, clk = 0, rstn = 1;
wire miso;
wire [31:0] paddr, pwdata;
wire pwrite, psel, penable;
integer errors = 0;

always #(CLK_HALF) clk = ~clk;

//---------------- APB register slave: 16 x 32-bit RW ----------------
reg [31:0] regs [0:15];
integer acc_cnt = 0;        // completed APB transfers as the slave sees them
integer wcnt = 0, i;
wire pready = psel & penable & (wcnt >= WAITS);
wire [31:0] prdata = pready ? regs[paddr[5:2]] : 32'hDEADDEAD;
always @(posedge clk or negedge rstn)
    if (!rstn) begin
        for (i = 0; i < 16; i = i + 1) regs[i] <= 0;
        wcnt <= 0;
    end else begin
        wcnt <= (psel & penable) ? wcnt + 1 : 0;
        if (pready) acc_cnt <= acc_cnt + 1;
        if (pready & pwrite) regs[paddr[5:2]] <= pwdata;
    end

ES_SPI_INTF_APB dut (
    .EXT_SCK_IN(sck), .EXT_MOSI_IN(mosi), .EXT_MISO_OUT(miso),
    .TEST_SE(1'b0), .SPI_CLK(clk), .SPI_RSTJ(rstn),
    .RF_SPI_APB_S_PADDR(paddr), .RF_SPI_APB_S_PWDATA(pwdata),
    .RF_SPI_APB_S_PWRITE(pwrite), .RF_SPI_APB_S_PSEL(psel),
    .RF_SPI_APB_S_PENABLE(penable), .RF_SPI_APB_S_PPROT(),
    .RF_SPI_APB_S_PSTRB(), .RF_SPI_APB_S_PREADY(pready),
    .RF_SPI_APB_S_PRDATA(prdata), .RF_SPI_APB_S_PSLVERR(1'b0));

//---------------- SPI host ----------------
reg [39:0] rx = 0;
task spi_bit(input b);
    begin
        mosi = b;
        #(SCK_HALF) sck = 1; rx = {rx[38:0], miso};
        #(SCK_HALF) sck = 0;
    end
endtask

task spi_idle(input integer n);
    integer k;
    for (k = 0; k < n; k = k + 1) spi_bit(1'b0);
endtask

task spi_send(input [71:0] d, input integer n);   // low n bits, MSB first
    integer k;
    for (k = n - 1; k >= 0; k = k - 1) spi_bit(d[k]);
endtask

task spi_write(input [31:0] addr, input [31:0] data);
    begin
        spi_send({8'h8E, addr, data}, 72);
        spi_idle(IDLE_CLKS);
    end
endtask

task spi_read(input [31:0] addr, output [31:0] data, output ok);
    integer k;
    begin
        rx = 0; ok = 0; data = 32'hx;
        spi_send({32'h0, 8'h81, addr}, 40);
        for (k = 0; k < 100 && !ok; k = k + 1) begin
            spi_bit(1'b0);
            if (rx[39:32] == 8'h81) begin ok = 1; data = rx[31:0]; end
        end
        spi_idle(IDLE_CLKS);
    end
endtask

task check(input [31:0] addr, input [31:0] exp);
    reg [31:0] d; reg ok;
    begin
        spi_read(addr, d, ok);
        if (!ok || d !== exp) begin
            errors = errors + 1;
            $display("FAIL rd %h = %h (ok=%b) exp %h", addr, d, ok, exp);
        end else $display("PASS rd %h = %h", addr, d);
    end
endtask

`ifndef CUSTOM_TEST
initial begin
    #100 rstn = 0; #200 rstn = 1; #200;   // needs a real negedge: SCK is idle in reset
    spi_write(32'h0000_0000, 32'h1234_5678);
    spi_write(32'h0000_0004, 32'hFFFF_FFFF);
    spi_write(32'h0000_0008, 32'h0000_0001);
    spi_write(32'h0000_000C, 32'h8E81_8E23);   // payload containing opcodes
    check(32'h0000_0000, 32'h1234_5678);
    check(32'h0000_0004, 32'hFFFF_FFFF);
    check(32'h0000_0008, 32'h0000_0001);
    check(32'h0000_000C, 32'h8E81_8E23);
    if (errors == 0) $display("ALL PASS"); else $display("%0d ERROR(S)", errors);
    $finish;
end
`else
`include "custom_test.vh"
`endif
endmodule
