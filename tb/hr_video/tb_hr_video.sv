// HR video window bench: the HR sync group (hr_syn) drives hr_video in each
// JP3 mode; at ce_pix the bench checks the window the scaler sees:
//   1024x800   1060 x 848, from 18 px after DE rises, 24 border lines
//              above and below the -VBLANK picture
//   1024x1024  1060 x 1060, 18 border lines
//   colour     656 x 400, the DE..DE DLY window and -VBLANK
// then Border Extended: 1080 x 864 (28 px, 32 lines) and 1080 x 1080
// (28 lines) from 8 px after DE rises; then Border Off: mono 1024 x 800 and
// 1024 x 1024 from 36 px after DE rises; colour unchanged in both;
// and in every mode: VSYNC edges outside the window, one VSYNC per frame.
`timescale 1ps/1ps
`default_nettype none
module tb_hr_video;
  localparam int HALF_SYS = 10416;   // 48 MHz
  localparam int HALF_VID = 5208;    // 96 MHz

  logic clk = 1'b0, clk_vid = 1'b0;
  always #(HALF_SYS) clk = ~clk;
  always #(HALF_VID) clk_vid = ~clk_vid;

  logic [1:0] mode = 2'd0;
  logic [1:0] border = 2'd1;    // Off, On, Extended
  logic       ck24 = 1'b0;
  always @(posedge clk) ck24 <= ~ck24;

  logic [3:0]  t;
  logic [7:0]  f;
  logic [11:0] v;
  hr_syn syn (.clk, .ck24_rise(ck24), .mc(~mode[1]), .pc4(mode == 2'd0), .t, .f, .v);

  logic       ce_pix, hs, vs, hblank, vblank;
  logic [7:0] r, g, b;
  wire unused = ^{r, g, b, t, v, f[7], f[3:2]};
  hr_video dut (.clk, .ck24, .colour(mode[1]), .hsync(f[1]), .vsync_n(f[4]), .de(f[0]),
    .de_dly(f[6]), .vblank_n(f[5]), .rgbi(4'hF), .u104(4'hF), .mono_en(1'b1), .mono_i(1'b1),
    .clk_vid, .tall(mode == 2'd1), .border(border != 2'd0), .ext(border[1]), .ce_pix, .r, .g, .b, .hs, .vs, .hblank, .vblank);

  int errors = 0;
  task automatic fail(input string s);
    $display("FAIL: %s", s);
    errors++;
  endtask

  // Per mode: window width, lines, picture lines, border lines, window
  // start in the card's DE..DE DLY window.
  int want_w, want_h, want_pic, want_bord, want_x0;
  int frames = 0, wx = 0, wy = 0, cx = 0, pic_first = -1, pic_last = -1;
  logic vs_q = 1'b0, win_q = 1'b0, cw_q = 1'b0, win;
  // The card's window and -VBLANK, aligned with the registered outputs.
  logic cwin = 1'b0, cpic = 1'b0;
  always @(posedge clk_vid) begin
    cwin <= !dut.cur[7];
    cpic <= !dut.cur[6];
  end

  always @(posedge clk_vid) begin
    if (ce_pix) begin
      win = !hblank && !vblank;
      if (cwin && !cw_q) cx = 0;
      if (vs != vs_q && win) fail($sformatf("mode %0d: VSYNC edge inside the window", mode));
      if (vs && !vs_q) begin
        if (frames >= 3) begin
          if (wy != want_h) fail($sformatf("mode %0d: %0d window lines, want %0d", mode, wy, want_h));
          if (pic_first != want_bord || pic_last != want_bord + want_pic - 1)
            fail($sformatf("mode %0d: picture lines %0d..%0d, want %0d..%0d", mode, pic_first, pic_last,
                           want_bord, want_bord + want_pic - 1));
        end
        frames++;
        wy = 0; pic_first = -1; pic_last = -1;
      end
      if (win && !win_q) begin
        wx = 0;
        if (frames >= 3 && cx != want_x0)
          fail($sformatf("mode %0d: window starts %0d px into DE, want %0d", mode, cx, want_x0));
        if (cpic) begin
          if (pic_first < 0) pic_first = wy;
          pic_last = wy;
        end
      end
      if (win) wx++;
      if (!win && win_q) begin
        if (frames >= 3 && wx != want_w) fail($sformatf("mode %0d: window width %0d, want %0d", mode, wx, want_w));
        wy++;
      end
      if (cwin) cx++;
      vs_q = vs; win_q = win; cw_q = cwin;
    end
  end

  task automatic run(input logic [1:0] bo, input logic [1:0] m, input int w, input int h, input int pic, input int bord, input int x0w);
    border = bo; mode = m; want_w = w; want_h = h; want_pic = pic; want_bord = bord; want_x0 = x0w;
    frames = 0;
    wait (frames == 6);
    $display("mode %0d border %0d: window %0d x %0d, picture lines %0d..%0d checked", m, bo, w, h, bord, bord + pic - 1);
  endtask

  initial begin
    run(2'd1, 2'd0, 1060, 848, 800, 24, 18);
    run(2'd1, 2'd1, 1060, 1060, 1024, 18, 18);
    run(2'd1, 2'd2, 656, 400, 400, 0, 0);
    run(2'd2, 2'd0, 1080, 864, 800, 32, 8);
    run(2'd2, 2'd1, 1080, 1080, 1024, 28, 8);
    run(2'd2, 2'd2, 656, 400, 400, 0, 0);
    run(2'd0, 2'd0, 1024, 800, 800, 0, 36);
    run(2'd0, 2'd1, 1024, 1024, 1024, 0, 36);
    run(2'd0, 2'd2, 656, 400, 400, 0, 0);
    if (errors != 0) $fatal(1, "tb_hr_video: %0d failures", errors);
    $display("tb_hr_video: PASS");
    $finish;
  end
endmodule

`default_nettype wire
