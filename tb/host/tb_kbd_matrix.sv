// ps2_kbd_matrix: ps2_key events as hps_io delivers them, each followed by
// two firmware scans and one sent byte; matrix keys and modifiers checked.
`default_nettype none
module tb_kbd_matrix;
  logic         clk = 1'b0;
  logic         rst_n = 1'b0;
  logic [10:0]  ps2_key = '0;
  logic [7:0]   pb = '1;
  logic [5:0]   pc = '1;
  logic         pa7 = 1'b1;
  logic [103:0] keys;
  logic [4:0]   mods;
  int           errors = 0;

  always #5 clk = ~clk;

  ps2_kbd_matrix dut (.clk(clk), .rst_n(rst_n), .ps2_key(ps2_key), .osd(1'b0),
    .kbd_pb(pb), .kbd_pc(pc), .kbd_pa7(pa7), .keys(keys), .mods(mods));

  task automatic scan();
    pc = 6'h1F;
    repeat (4) @(negedge clk);
    pc = 6'h3F;
    for (int c = 0; c < 13; c++) begin
      repeat (2) @(negedge clk);
      {pc[4:0], pb} = ~(13'd1 << c);
      repeat (4) @(negedge clk);
      {pc[4:0], pb} = '1;
    end
    repeat (2) @(negedge clk);
  endtask

  task automatic send_byte();
    repeat (9) begin
      pa7 = 1'b0;
      repeat (2) @(negedge clk);
      pa7 = 1'b1;
      repeat (2) @(negedge clk);
    end
  endtask

  // ev: {pressed, E0, code}.  Expect key idx down (-1: none) and mods.
  task automatic step(logic [9:0] ev, int idx, logic [4:0] m, string what);
    logic [103:0] k = '0;
    ps2_key = {~ps2_key[10], ev};
    repeat (4) @(negedge clk);
    scan();
    send_byte();
    scan();
    if (idx >= 0) k[idx] = 1'b1;
    if (keys !== k || mods !== m) begin
      $display("FAIL %s: keys %h mods %b, want %h %b", what, keys, mods, k, m);
      errors++;
    end
  endtask

  initial begin
    repeat (4) @(negedge clk);
    rst_n = 1'b1;
    repeat (4) @(negedge clk);
    step(10'h37C,  40, 5'b00000, "PrtSc make");
    step(10'h17C,  -1, 5'b00000, "PrtSc break");
    step(10'h27C, 103, 5'b00000, "keypad * make");
    step(10'h07C,  -1, 5'b00000, "keypad * break");
    step(10'h312,  -1, 5'b00000, "E0 12 make");
    step(10'h359,  -1, 5'b00000, "E0 59 make");
    step(10'h112,  -1, 5'b00000, "E0 12 break");
    step(10'h159,  -1, 5'b00000, "E0 59 break");
    step(10'h27E,  48, 5'b00000, "Scroll Lock make");
    step(10'h07E,  -1, 5'b00000, "Scroll Lock break");
    step(10'h207,  -1, 5'b00000, "F12 make");
    step(10'h007,  -1, 5'b00000, "F12 break");
    step(10'h271,   6, 5'b00000, "keypad . make");
    step(10'h071,  -1, 5'b00000, "keypad . break");
    step(10'h32F,  87, 5'b00000, "Menu make");
    step(10'h12F,  -1, 5'b00000, "Menu break");
    step(10'h212,  -1, 5'b00001, "LShift make");
    step(10'h012,  -1, 5'b00000, "LShift break");
    if (errors == 0) $display("PASS tb_kbd_matrix");
    else $display("FAIL tb_kbd_matrix: %0d errors", errors);
    $finish;
  end
endmodule
`default_nettype wire
