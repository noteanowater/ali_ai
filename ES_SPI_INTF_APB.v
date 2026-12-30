module ES_SPI_INTF_APB (
input           EXT_SCK_IN        ,     // I 1
input           EXT_MOSI_IN       ,     // I 1
output          EXT_MISO_OUT      ,     // O 1
input           TEST_SE           ,     // I 1
input           SPI_CLK           ,     // I 1
input           SPI_RSTJ          ,     // I 1
output [31:0]   RF_SPI_APB_S_PADDR    , // O [31:0]
output [31:0]   RF_SPI_APB_S_PWDATA   , // O [31:0]
output          RF_SPI_APB_S_PWRITE   , // O 1
output          RF_SPI_APB_S_PSEL     , // O 1
output          RF_SPI_APB_S_PENABLE  , // O 1
output [2:0]    RF_SPI_APB_S_PPROT    , // O [2:0]
output [3:0]    RF_SPI_APB_S_PSTRB    , // O [3:0]
input           RF_SPI_APB_S_PREADY   , // I 1
input  [31:0]   RF_SPI_APB_S_PRDATA   , // I [31:0]
input           RF_SPI_APB_S_PSLVERR    // I 1
);

parameter UDLY = 1;

//-- CLOCK1 DOMAIN M->S

reg [63:0] RX_SHIFT_REG;
reg [6:0]  RX_SHIFT_CNT_F;
reg [7:0]  RX_SHIFT_HEAD;
reg        W_COMMAND_ST;
reg        R_COMMAND_ST;
reg        W_COMMAND_ST_FIN;
reg        R_COMMAND_ST_FIN;
reg        EXT_MOSI_IN_D;
reg        COMMAND_S_FIN;
reg        SYNC_ACK_A_M_ST;
reg        SYNC_ACK_B_M_ST;
reg        SYNC_ACK_C_M_ST;
wire       SYNC_ACK_M_ST;

always  @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            RX_SHIFT_HEAD  <= #UDLY 8'h0;
        else
            RX_SHIFT_HEAD  <= #UDLY {RX_SHIFT_HEAD[6:0], EXT_MOSI_IN};

always@(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
             W_COMMAND_ST       <= #UDLY 1'h0;
        else if (W_COMMAND_ST & (RX_SHIFT_CNT_F == 7'h40))
             W_COMMAND_ST       <= #UDLY 1'h0;
        else if ((RX_SHIFT_HEAD == 8'h8e) & (RX_SHIFT_CNT_F == 7'h00))
//        else if (!RX_SHIFT_HEAD[0] & RX_SHIFT_HEAD[1] & 
//                  RX_SHIFT_HEAD[2] & RX_SHIFT_HEAD[3] & RX_SHIFT_HEAD[4] & RX_SHIFT_HEAD[5] &
//                 !RX_SHIFT_HEAD[6] & RX_SHIFT_HEAD[7] & (RX_SHIFT_CNT_F == 7'h00))
             W_COMMAND_ST       <= #UDLY 1'h1;

always@(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
             R_COMMAND_ST       <= #UDLY 1'h0;
        //else if ((RX_SHIFT_HEAD == 8'h81) & (RX_SHIFT_CNT_F == 7'h00))
        else if (R_COMMAND_ST & (RX_SHIFT_CNT_F == 7'h20))
             R_COMMAND_ST       <= #UDLY 1'h0;
        else if ((RX_SHIFT_HEAD == 8'h81) & (RX_SHIFT_CNT_F == 7'h00))
//        else if (RX_SHIFT_HEAD[0] & !RX_SHIFT_HEAD[1] &
//                 RX_SHIFT_HEAD[2] & RX_SHIFT_HEAD[3] & RX_SHIFT_HEAD[4] & RX_SHIFT_HEAD[5] &
//                 !RX_SHIFT_HEAD[6] & RX_SHIFT_HEAD[7] & (RX_SHIFT_CNT_F == 7'h00))
             R_COMMAND_ST       <= #UDLY 1'h1;

always@(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
             EXT_MOSI_IN_D       <= #UDLY 1'h0;
        else
             EXT_MOSI_IN_D       <= #UDLY EXT_MOSI_IN;

always  @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
        begin
            RX_SHIFT_REG      <= #UDLY 64'h0;
            RX_SHIFT_CNT_F    <= #UDLY 7'h0;
        end
        else if ((W_COMMAND_ST & (RX_SHIFT_CNT_F == 7'h40)) | (R_COMMAND_ST & (RX_SHIFT_CNT_F == 7'h20)))
        begin
            RX_SHIFT_REG      <= #UDLY RX_SHIFT_REG;
            /*
            W_COMMAND_ST      <= #UDLY 1'b0;
            R_COMMAND_ST      <= #UDLY 1'b0;
            */
            RX_SHIFT_CNT_F    <= #UDLY 7'h0;
        end
        else if (W_COMMAND_ST)
        begin
            RX_SHIFT_REG      <= #UDLY {RX_SHIFT_REG[62:0], EXT_MOSI_IN_D};
            RX_SHIFT_CNT_F    <= #UDLY RX_SHIFT_CNT_F + 7'h1;
        end
        else if (R_COMMAND_ST)
        begin
            RX_SHIFT_REG      <= #UDLY {RX_SHIFT_REG[62:32], EXT_MOSI_IN_D, RX_SHIFT_REG[31:0]};
            RX_SHIFT_CNT_F    <= #UDLY RX_SHIFT_CNT_F + 7'h1;
        end

always  @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            W_COMMAND_ST_FIN  <= #UDLY 1'b0;
        else if (SYNC_ACK_M_ST)
            W_COMMAND_ST_FIN  <= #UDLY 1'b0;
        else if (W_COMMAND_ST & (RX_SHIFT_CNT_F == 7'h40))
            W_COMMAND_ST_FIN  <= #UDLY 1'b1;

always  @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            R_COMMAND_ST_FIN  <= #UDLY 1'b0;
        else if (SYNC_ACK_M_ST)
            R_COMMAND_ST_FIN  <= #UDLY 1'b0;
        else if (R_COMMAND_ST & (RX_SHIFT_CNT_F == 7'h20))
            R_COMMAND_ST_FIN  <= #UDLY 1'b1;

// 3st latch
always @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
if (!SPI_RSTJ)
begin
    SYNC_ACK_A_M_ST    <= #UDLY 1'B0;
    SYNC_ACK_B_M_ST    <= #UDLY 1'B0;
    SYNC_ACK_C_M_ST    <= #UDLY 1'B0;
end
else
begin
    SYNC_ACK_A_M_ST    <= #UDLY COMMAND_S_FIN;
    SYNC_ACK_B_M_ST    <= #UDLY SYNC_ACK_A_M_ST;
    SYNC_ACK_C_M_ST    <= #UDLY SYNC_ACK_B_M_ST;
end

assign  SYNC_ACK_M_ST = SYNC_ACK_B_M_ST & !SYNC_ACK_C_M_ST;

//-- CLOCK2 DOMAIN M->S

reg SYNC_REQ_A_S;
reg SYNC_REQ_B_S;
reg SYNC_REQ_C_S;
reg W_COMMAND_ST_FIN_SYNC;
reg R_COMMAND_ST_FIN_SYNC;
reg [63:0] RX_VALID_DATA;
reg HTRANS;
reg SYNC_ACK_A_S_EN;
reg SYNC_ACK_B_S_EN;
reg SYNC_ACK_C_S_EN;

wire COMMAND_FIN;
wire REQ_PUL_S;
wire COMMAND_ST_FIN_SYNC;

// 3st latch
always @(posedge SPI_CLK or negedge SPI_RSTJ)
if (!SPI_RSTJ)
begin
    SYNC_REQ_A_S    <= #UDLY 1'B0;
    SYNC_REQ_B_S    <= #UDLY 1'B0;
    SYNC_REQ_C_S    <= #UDLY 1'B0;
end
else
begin
    SYNC_REQ_A_S    <= #UDLY (W_COMMAND_ST_FIN | R_COMMAND_ST_FIN);
    SYNC_REQ_B_S    <= #UDLY SYNC_REQ_A_S;
    SYNC_REQ_C_S    <= #UDLY SYNC_REQ_B_S;
end

assign REQ_PUL_S   = SYNC_REQ_B_S & !SYNC_REQ_C_S;

wire SYNC_ACK_S_EN;
always @(posedge SPI_CLK or negedge SPI_RSTJ)
if (!SPI_RSTJ)
    RX_VALID_DATA   <= #UDLY 64'h0;
else if (SYNC_ACK_S_EN)
    RX_VALID_DATA   <= #UDLY 64'h0;
else if (REQ_PUL_S)
    RX_VALID_DATA   <= #UDLY RX_SHIFT_REG;

// 3st latch
always @(posedge SPI_CLK or negedge SPI_RSTJ)
if (!SPI_RSTJ)
begin
    SYNC_ACK_A_S_EN    <= #UDLY 1'B0;
    SYNC_ACK_B_S_EN    <= #UDLY 1'B0;
    SYNC_ACK_C_S_EN    <= #UDLY 1'B0;
end
else
begin
    SYNC_ACK_A_S_EN    <= #UDLY SYNC_ACK_M_ST;
    SYNC_ACK_B_S_EN    <= #UDLY SYNC_ACK_A_S_EN;
    SYNC_ACK_C_S_EN    <= #UDLY SYNC_ACK_B_S_EN;
end

assign  SYNC_ACK_S_EN = SYNC_ACK_B_S_EN & !SYNC_ACK_C_S_EN;

always  @(posedge SPI_CLK or negedge SPI_RSTJ)
        if (!SPI_RSTJ) 
           W_COMMAND_ST_FIN_SYNC <= #UDLY 1'b0;
        else if (SYNC_ACK_S_EN)
           W_COMMAND_ST_FIN_SYNC <= #UDLY 1'b0;
        else if (REQ_PUL_S)
           W_COMMAND_ST_FIN_SYNC <= #UDLY W_COMMAND_ST_FIN;

wire R_COMMAND_F_LOCK;
always  @(posedge SPI_CLK or negedge SPI_RSTJ)
        if (!SPI_RSTJ) 
           R_COMMAND_ST_FIN_SYNC <= #UDLY 1'b0;
        else if (SYNC_ACK_S_EN)
           R_COMMAND_ST_FIN_SYNC <= #UDLY 1'b0;
        else if (REQ_PUL_S)
           R_COMMAND_ST_FIN_SYNC <= #UDLY R_COMMAND_ST_FIN;

assign COMMAND_ST_FIN_SYNC = (W_COMMAND_ST_FIN_SYNC | R_COMMAND_ST_FIN_SYNC);

reg COMMAND_ST_FIN_SYNC_1T;
always  @(posedge SPI_CLK or negedge SPI_RSTJ)
        if (!SPI_RSTJ) 
           COMMAND_ST_FIN_SYNC_1T <= #UDLY 1'b0;
        else
           COMMAND_ST_FIN_SYNC_1T <= #UDLY COMMAND_ST_FIN_SYNC;

assign COMMAND_FIN = COMMAND_ST_FIN_SYNC & !COMMAND_ST_FIN_SYNC_1T;
always  @(posedge SPI_CLK or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            HTRANS <= #UDLY 1'b0;
        else if (COMMAND_FIN)
            HTRANS <= #UDLY 1'b1;
        else
            HTRANS <= #UDLY 1'b0;

always  @(posedge SPI_CLK or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            COMMAND_S_FIN <= #UDLY 1'b0;
        else if (COMMAND_FIN)
            COMMAND_S_FIN <= #UDLY 1'b1;
        else if (SYNC_ACK_S_EN)
            COMMAND_S_FIN <= #UDLY 1'b0;

assign RF_SPI_APB_S_PADDR   = RX_VALID_DATA[63:32];
assign RF_SPI_APB_S_PWDATA  = (W_COMMAND_ST_FIN_SYNC)? RX_VALID_DATA[31:0]: 32'b0;
assign RF_SPI_APB_S_PWRITE  = W_COMMAND_ST_FIN_SYNC;
assign RF_SPI_APB_S_PSEL    = W_COMMAND_ST_FIN_SYNC | R_COMMAND_ST_FIN_SYNC;
assign RF_SPI_APB_S_PENABLE = COMMAND_S_FIN;
assign RF_SPI_APB_S_PPROT   = 3'h0;
assign RF_SPI_APB_S_PSTRB   = 4'hf;

//-- CLOCK3 DOMAIN S->M

wire R_COMMAND_F;
reg  RF_SPI_APB_S_PREADY_REG;
reg  SYNC_ACK_A_S_ST;
reg  SYNC_ACK_B_S_ST;
reg  SYNC_ACK_C_S_ST;
wire SYNC_ACK_S_ST;
reg  MISO_DATA_FIN;

// 3st latch
always @(posedge SPI_CLK or negedge SPI_RSTJ)
if (!SPI_RSTJ)
begin
    SYNC_ACK_A_S_ST    <= #UDLY 1'B0;
    SYNC_ACK_B_S_ST    <= #UDLY 1'B0;
    SYNC_ACK_C_S_ST    <= #UDLY 1'B0;
end
else
begin
    SYNC_ACK_A_S_ST    <= #UDLY MISO_DATA_FIN;
    SYNC_ACK_B_S_ST    <= #UDLY SYNC_ACK_A_S_ST;
    SYNC_ACK_C_S_ST    <= #UDLY SYNC_ACK_B_S_ST;
end

assign SYNC_ACK_S_ST = SYNC_ACK_B_S_ST & !SYNC_ACK_C_S_ST;

always@(posedge SPI_CLK or negedge SPI_RSTJ)
       if (!SPI_RSTJ)
          RF_SPI_APB_S_PREADY_REG   <= #UDLY 1'b0;
       else if(HTRANS & R_COMMAND_ST_FIN_SYNC) 
          RF_SPI_APB_S_PREADY_REG   <= #UDLY 1'b1;
       else if(SYNC_ACK_S_ST)
          RF_SPI_APB_S_PREADY_REG   <= #UDLY 1'b0;

assign R_COMMAND_F = RF_SPI_APB_S_PREADY_REG ;//& RF_SPI_APB_S_PREADY);

reg R_COMMAND_F_1D;
reg R_COMMAND_F_2D;
always@(posedge SPI_CLK or negedge SPI_RSTJ)
       if (!SPI_RSTJ) begin
          R_COMMAND_F_1D   <= #UDLY 1'b0;
          R_COMMAND_F_2D   <= #UDLY 1'b0;
       end
       else begin
          R_COMMAND_F_1D   <= #UDLY R_COMMAND_F;
          R_COMMAND_F_2D   <= #UDLY R_COMMAND_F_1D;
       end

assign R_COMMAND_F_LOCK = R_COMMAND_F_1D & !R_COMMAND_F_2D;

reg [31:0] READ_DATA_REG;
always  @(posedge SPI_CLK or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            READ_DATA_REG  <= #UDLY 32'b0;
        else if (SYNC_ACK_S_ST)
            READ_DATA_REG  <= #UDLY 32'b0;
        else if (R_COMMAND_F_LOCK)
            READ_DATA_REG  <= #UDLY RF_SPI_APB_S_PRDATA;

//-- CLOCK4 DOMAIN S->M

reg [39:0] MISO_SHIFT_REG;
reg [6:0] MISO_SHIFT_COUNT;
reg EXT_MISO_OUT_REG;
reg SYNC_REQ_A_M;
reg SYNC_REQ_B_M;
reg SYNC_REQ_C_M;
wire SYNC_REQ_M;

// 3st latch
always @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
if (!SPI_RSTJ)
begin
    SYNC_REQ_A_M    <= #UDLY 1'B0;
    SYNC_REQ_B_M    <= #UDLY 1'B0;
    SYNC_REQ_C_M    <= #UDLY 1'B0;
end
else
begin
    SYNC_REQ_A_M    <= #UDLY R_COMMAND_F;
    SYNC_REQ_B_M    <= #UDLY SYNC_REQ_A_M;
    SYNC_REQ_C_M    <= #UDLY SYNC_REQ_B_M;
end

assign SYNC_REQ_M   = SYNC_REQ_B_M & !SYNC_REQ_C_M;

always  @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ)
            MISO_SHIFT_REG   <= #UDLY 40'h0;
        else if (SYNC_REQ_M) begin
            MISO_SHIFT_REG   <= #UDLY {8'h81,READ_DATA_REG};
        end
        else begin
            MISO_SHIFT_REG   <= #UDLY {MISO_SHIFT_REG[38:0],1'b0} ;//MISO_SHIFT_REG << 1;  fix Spyglass
        end

always  @(posedge EXT_SCK_IN or negedge SPI_RSTJ)
        if (!SPI_RSTJ) begin
            MISO_SHIFT_COUNT <= #UDLY 7'h0;
            MISO_DATA_FIN    <= #UDLY 1'h0;
        end
        else if (SYNC_REQ_M) begin
            MISO_SHIFT_COUNT <= #UDLY 7'h1;
            MISO_DATA_FIN    <= #UDLY 1'h0;
        end
        else if (MISO_SHIFT_COUNT == 7'd40) begin
            MISO_SHIFT_COUNT <= #UDLY 7'h0;
            MISO_DATA_FIN    <= #UDLY 1'h1;
        end
        else if (MISO_SHIFT_COUNT != 7'd0)begin
            MISO_SHIFT_COUNT <= #UDLY MISO_SHIFT_COUNT + 7'd1;
        end

always  @(negedge EXT_SCK_IN or negedge SPI_RSTJ)
       if (!SPI_RSTJ)
           EXT_MISO_OUT_REG <= #UDLY 1'b0;
       else
           EXT_MISO_OUT_REG <= #UDLY MISO_SHIFT_REG[39];

assign EXT_MISO_OUT = EXT_MISO_OUT_REG;

endmodule
