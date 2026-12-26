`timescale 1ns/1ps
module tb;
reg clk=0, gtx=0, rstn=0;
always #5 clk=~clk;
always #4 gtx=~gtx;
wire [7:0] gmii;
wire en, er;
reg corrupt=0;
reg [31:0] tx=0;
reg [3:0] tk=0;
reg tv=0,tl=0;
wire tr,rv,rl,sv,sl,cr;
wire [31:0] rx,sts;
wire [3:0] rk,sk;
reg rr=0,sr=0;
reg [36:0] held_data, held_status;
reg d_wait=0, s_wait=0;
always @(posedge clk) begin
 if (rstn && d_wait && (!rv || {rx,rk,rl} !== held_data))
  $fatal(1,"RXD changed while stalled");
 if (rstn && s_wait && (!sv || {sts,sk,sl} !== held_status))
  $fatal(1,"RXS changed while stalled");
 d_wait <= rstn && rv && !rr;
 s_wait <= rstn && sv && !sr;
 held_data <= {rx,rk,rl};
 held_status <= {sts,sk,sl};
end
reg [31:0] control;
reg cv=0,cl=0;
task send_control;
integer word_idx;
begin
 for(word_idx=0;word_idx<6;word_idx=word_idx+1) begin
  @(negedge clk);
  cv=1; cl=word_idx==5;
  control=word_idx==0 ? 32'ha0000000 : 0;
  @(posedge clk);
  if(!cr) $fatal(1,"control stalled");
 end
 @(negedge clk); cv=0; cl=0;
end endtask
reg [17:0] addr;
reg [31:0] wd;
reg [3:0] strb;
reg av=0,wv=0,ar=0;
wire awready,wready,bvalid,rvalid;
wire [31:0] rd;
wire mdc,mo,mt;
reg mi=1;
axi_ethernet_mac dut(
.axis_clk(clk),.gtx_clk(gtx),.clk_en(1'b1),
.s_axi_aresetn(rstn),.axi_txd_arstn(rstn),.axi_txc_arstn(rstn),
.axi_rxd_arstn(rstn),.axi_rxs_arstn(rstn),
.gmii_txd(gmii),.gmii_tx_en(en),.gmii_tx_er(er),
.gmii_rxd(gmii ^ {7'b0,corrupt}),.gmii_rx_dv(en),.gmii_rx_er(er),
.s_axis_txd_tdata(tx),.s_axis_txd_tkeep(tk),.s_axis_txd_tvalid(tv),
.s_axis_txd_tlast(tl),.s_axis_txd_tready(tr),
.s_axis_txc_tvalid(cv),.s_axis_txc_tready(cr),.s_axis_txc_tlast(cl),
.s_axis_txc_tkeep(4'hf),.s_axis_txc_tdata(control),
.m_axis_rxd_tdata(rx),.m_axis_rxd_tkeep(rk),.m_axis_rxd_tvalid(rv),
.m_axis_rxd_tready(rr),.m_axis_rxd_tlast(rl),
.m_axis_rxs_tdata(sts),.m_axis_rxs_tkeep(sk),.m_axis_rxs_tvalid(sv),
.m_axis_rxs_tready(sr),.m_axis_rxs_tlast(sl),
.s_axi_awaddr(addr),.s_axi_awvalid(av),.s_axi_awready(awready),
.s_axi_wdata(wd),.s_axi_wstrb(strb),.s_axi_wvalid(wv),.s_axi_wready(wready),
.s_axi_bvalid(bvalid),.s_axi_bready(1'b1),.s_axi_araddr(addr),
.s_axi_arvalid(ar),.s_axi_rdata(rd),.s_axi_rvalid(rvalid),.s_axi_rready(1'b1),
.mdio_mdc(mdc),.mdio_mdio_i(mi),.mdio_mdio_o(mo),.mdio_mdio_t(mt));
task write(input [17:0] a,input [31:0] d,input [3:0] be);
begin
 @(negedge clk); addr=a; wd=d; strb=be; wv=1;
 do @(posedge clk); while (!wready);
 @(negedge clk); wv=0;
 repeat(2) @(negedge clk); av=1;
 do @(posedge clk); while (!awready);
 @(negedge clk); av=0;
 wait(bvalid); @(posedge clk);
end endtask
task check(input [17:0] a,input [31:0] d);
begin
 @(negedge clk); addr=a; ar=1;
 @(negedge clk); ar=0;
 if (!rvalid || rd!==d) $fatal(1,"reg %h got %h expected %h",a,rd,d);
end endtask
task send(input integer len);
integer i,j;
begin
 send_control;
 for(i=0;i<len;i=i+4) begin
  @(negedge clk); tv=1; tl=(i+4>=len);
  for(j=0;j<4;j=j+1) begin
   tx[j*8+:8]=i+j; tk[j]=(i+j<len);
  end
  do @(posedge clk); while(!tr);
  if (!cr) $fatal(1,"TXC stalled");
 end
 @(negedge clk); tv=0; tl=0;
end endtask
task receive_frame(input integer len,input integer status_first);
integer i,j,k;
begin
 i=0; k=0;
 while(i<len || k<6) begin
  @(negedge clk);
  rr=(!status_first || k==6) && $urandom_range(1,0);
  sr=(status_first || i==len) && $urandom_range(1,0);
  @(posedge clk);
  if(rv && rr) begin
   if(rl!==(i+4>=len)) $fatal(1,"RX TLAST at %d",i);
   for(j=0;j<4;j=j+1) begin
    if(rk[j] !== (i<len)) $fatal(1,"keep");
    if(rk[j]) begin
     if(rx[j*8+:8] !== i[7:0]) $fatal(1,"byte %d got %h",i,rx);
     i=i+1;
    end
   end
  end
  if(sv && sr) begin
   if(sk!==15 || sl!==(k==5) || sts!==(k==0 ? 32'h50000000 : k==5 ? len : 0))
    $fatal(1,"bad status word %d %h",k,sts);
   k=k+1;
  end
 end
 @(negedge clk); rr=0; sr=0;
end endtask
reg [63:0] mdio_bits;
always @(posedge mdc) mdio_bits={mdio_bits[62:0],mo};
integer b;
reg [15:0] response=16'hbc51;
initial begin
 repeat(10) @(negedge clk); rstn=1;
 repeat(20) @(negedge clk);
 write('h700,32'h11223344,15); write('h700,32'h55667788,5);
 check('h700,32'h11663388);
 write('h500,32'h53,15);
 write('h508,'h5ac3,15);
 write('h504,'h01024800,15);
 wait(!dut.cpu_regs_inst.busy);
 if(mdio_bits!=={32'hffffffff,4'b0101,5'd1,5'd2,2'b10,16'h5ac3}) $fatal(1,"MDIO write");
 write('h504,'h01028800,15);
 wait(mt);
 repeat(2) @(negedge mdc);
 for(b=15;b>=0;b=b-1) begin
  mi=response[b]; @(negedge mdc);
 end
 check('h504,'h80); check('h50c,response);
 send(60); send(61); send(62); send(63);
 receive_frame(60,1); receive_frame(61,0);
 receive_frame(62,1); receive_frame(63,0);
 send(1514); receive_frame(1514,1);
 check('h290,5);
 fork
  send(80);
  begin
   wait(en); repeat(20) @(negedge gtx); corrupt=1; @(negedge gtx); corrupt=0;
  end
 join
 repeat(250) @(posedge clk);
 if(rv || sv) $fatal(1,"bad FCS passed");
 send(1519); repeat(1800) @(posedge clk);
 if(rv || sv) $fatal(1,"oversize passed");
 send(65); receive_frame(65,0);
 send(1518); receive_frame(1518,1);
 send(77); wait(rv && sv);
 @(negedge clk); rstn=0;
 repeat(8) @(negedge clk);
 rstn=1; repeat(20) @(negedge clk);
 if(rv || sv) $fatal(1,"old frame survived reset");
 write('h404,0,15);
 repeat(8) @(negedge clk);
 send(64); repeat(200) @(negedge clk);
 if(rv || sv) $fatal(1,"disabled RX accepted traffic");
 write('h404,'h10000000,15);
 send(67); receive_frame(67,1);
 check('h290,1);
 $display("PASS GMII loopback, FCS, length, backpressure, AXI-Lite, MDIO");
 $finish;
end
initial #500000 $fatal(1,"timeout");
endmodule
