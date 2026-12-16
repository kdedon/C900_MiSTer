// fd_media: a write not yet taken when its drive gets a new medium is
// dropped (no sd_wr, the job done without a transfer); a write already
// taken and a read go on.
`default_nettype none
`timescale 1ns/1ps
module tb_fdmount;
  import fd_pkg::*;

  logic             clk = 1'b0, rst_n = 1'b0;
  logic [1:0]       mount_ev = '0, present = 2'b11;
  logic [1:0][6:0]  w_trk = '0;
  logic [1:0]       w_req = '0, w_need = '0, w_sec_ok = '0;
  logic [1:0][13:0] w_raddr = '0;
  logic [1:0]       w_gnt, w_warm;
  logic [1:0][7:0]  w_rdata, w_ck_q;
  logic [1:0][4:0]  w_ck_idx = '0, w_sec = '0;
  logic [3:0]       r_rq = '0, r_rq_wr = '0;
  logic [3:0][5:0]  r_rq_blk = '0;
  logic [3:0]       r_take, r_done, r_pb_we, r_pb_rd;
  logic [8:0]       pb_addr;
  logic [7:0]       pb_d;
  logic [3:0][7:0]  r_pb_q = '0;
  logic [3:0][RawBlocks-1:0] r_written = '0;
  logic             dec_busy = 1'b0, dstart = 1'b0, dd = 1'b0, dside = 1'b0;
  logic [6:0]       dtrk = '0;
  logic [12:0]      s_raddr = '0;
  logic             s_rok, s_gnt, st_stall, cm_busy, dbusy;
  logic [31:0]      s_rq;
  logic             s_req = 1'b0, s_need = 1'b0, s_sec_ok = 1'b0, st_we = 1'b0, cm_req = 1'b0;
  logic [13:0]      s_laddr = '0, st_addr = '0;
  logic [7:0]       s_ldata, s_ck_q, st_d = '0;
  logic [4:0]       s_ck_idx = '0, s_sec = '0, cm_map16 = '0;
  logic [1:0][31:0] sd_lba;
  logic [1:0]       sd_scr, sd_rd, sd_wr;
  logic [1:0]       sd_ack = '0;
  logic [8:0]       sd_buff_addr = '0;
  logic [7:0]       sd_buff_dout = '0, sd_buff_din;
  logic             sd_buff_wr = 1'b0;

  fd_media dut (.*);

  always #5 clk = !clk;

  // the lane raises its request on rq_set and drops it when the engine takes it
  logic rq_set = 1'b0, rq_wr = 1'b0;
  always @(posedge clk) begin
    if (r_take[0])   r_rq[0] <= 1'b0;
    else if (rq_set) r_rq[0] <= 1'b1;
    r_rq_wr[0] <= rq_wr;
  end
  task automatic request(input logic wr);
    @(negedge clk) begin rq_set = 1'b1; rq_wr = wr; end
    @(negedge clk) rq_set = 1'b0;
  endtask

  int ndone;
  always @(posedge clk) if (r_done[0]) ndone++;

  task automatic fail(input string m);
    $display("FAIL: %s", m);
    $fatal(1);
  endtask

  // stimulus changes at the falling edge
  task automatic mount0;
    @(negedge clk) mount_ev[0] = 1'b1;
    @(negedge clk) mount_ev[0] = 1'b0;
  endtask

  task automatic quiet(input int n);
    repeat (n) begin
      @(posedge clk);
      if (sd_wr[0]) fail("sd_wr after the mount");
    end
  endtask

  initial begin
    repeat (4) @(posedge clk);
    @(negedge clk) rst_n = 1'b1;

    // [1] write pending, not taken: dropped at the mount
    ndone = 0;
    request(1'b1);
    wait (sd_wr[0]);
    repeat (3) @(posedge clk);
    if (!sd_wr[0]) fail("[1] request not held");
    mount0();
    @(posedge clk);
    quiet(20);
    if (ndone != 1) fail("[1] job not done once");
    $display("[1] pending write dropped at the mount: ok");

    // [2] write picked in the mount's clock: never requested
    ndone = 0;
    @(negedge clk) begin rq_set = 1'b1; rq_wr = 1'b1; end
    @(negedge clk) begin rq_set = 1'b0; mount_ev[0] = 1'b1; end   // taken in the mount's clock
    @(negedge clk) mount_ev[0] = 1'b0;
    quiet(20);
    if (ndone != 1) fail("[2] job not done once");
    $display("[2] write picked at the mount dropped: ok");

    // [3] write taken (ack up) before the mount: completes
    ndone = 0;
    request(1'b1);
    wait (sd_wr[0]);
    @(negedge clk) sd_ack[0] = 1'b1;
    mount0();
    repeat (5) @(posedge clk);
    if (ndone != 0) fail("[3] done while acked");
    @(negedge clk) sd_ack[0] = 1'b0;
    repeat (3) @(posedge clk);
    if (ndone != 1) fail("[3] not done after ack");
    $display("[3] write taken before the mount completes: ok");

    // [4] read pending at the mount: still requested
    ndone = 0;
    request(1'b0);
    wait (sd_rd[0]);
    @(posedge clk);
    mount0();
    repeat (5) @(posedge clk);
    if (!sd_rd[0]) fail("[4] read dropped");
    @(negedge clk) sd_ack[0] = 1'b1;
    @(negedge clk) sd_ack[0] = 1'b0;
    repeat (3) @(posedge clk);
    if (ndone != 1) fail("[4] read not done");
    $display("[4] read at the mount goes on: ok");

    $display("PASS");
    $finish;
  end
endmodule
`default_nettype wire
