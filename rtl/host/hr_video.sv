// HR card video pins to the MiSTer video path, one for one.
//
// Each 24M period the pins go into a 16-entry dual-clock FIFO (clk ->
// clk_vid).  clk_vid runs at 96 MHz with the HR card fitted, from the same
// 50 MHz reference as clk, so the fill stays put: reading starts at half
// full, one entry per four clk_vid.  The PLL's fractional step leaves
// clk_vid 2.4e-12 slow: one entry drift every 4.8 hours, a dropped 24M
// period once the FIFO fills after about 38 hours.
//
//   clk     : ck24 -> push {mono, hs, vs, hblank, vblank, level, pixels}
//   clk_vid : every 4th clock pop; mono shifts four pixels out, one per
//             clock (CE_PIXEL always on); colour shows one pixel with
//             CE_PIXEL every fourth clock
//
// Blanking is the card's U262 nets: HBlank while neither DE nor DE DLY is
// high (mono: DE leads the shifter output by 9 periods, DE DLY trails it
// by 7; colour: 8 and 8),
// VBlank while -VBLANK is low.
//
// Mono border: the scaler window is the monitor face, the picture centred
// with HB pixels each side and VB lines above and below (1024x800), all
// from the card's blanking.  The window starts HB pixels before the
// picture (36 after DE rises) and ends HB after it (HB up to 28).  Below
// the picture the border runs past VSYNC, so the scaler gets VSYNC VB
// lines late.  1024x1024 frames (1117 lines, 893 at 1024x800) sweep the
// same face: VB_1K lines.  Extended: the wider margin HBX, VBX (VB_1KX),
// HBX all the card's blanking right of the picture.  Border Off: the
// picture alone, 1024 wide from 36 px after DE rises, VBlank and VSYNC as
// the card gives them.
//
// Levels: mono lit 0xFF (intensity) or 0xCC, dark with MONO EN off;
// colour gun 0xFF with I, 0xAA without.
`default_nettype none

module hr_video #(
  parameter int HB = 18,
  parameter int VB = 24,
  parameter int HBX = 28,
  parameter int VBX = 32
) (
  input  logic       clk,        // master clock, 48 MHz
  input  logic       ck24,       // the card's 24M rise pulse
  input  logic       colour,     // JP3 M/C linked
  input  logic       hsync,
  input  logic       vsync_n,
  input  logic       de,
  input  logic       de_dly,
  input  logic       vblank_n,
  input  logic [3:0] rgbi,       // I, R, G, B
  input  logic [3:0] u104,       // four mono pixels, bit 3 first
  input  logic       mono_en,
  input  logic       mono_i,
  input  logic       clk_vid,    // 96 MHz
  input  logic       tall,       // 1024x1024 when mono, in clk_vid
  input  logic       border,     // mono border on, in clk_vid
  input  logic       ext,        // border extended, in clk_vid
  output logic       ce_pix = 1'b0,
  output logic [7:0] r = '0,
  output logic [7:0] g = '0,
  output logic [7:0] b = '0,
  output logic       hs = 1'b0,
  output logic       vs = 1'b0,
  output logic       hblank = 1'b1,
  output logic       vblank = 1'b1
);
  // ---- clk: one entry per 24M period ----
  // Level code: 0 dark, 1 0xAA, 2 0xCC, 3 0xFF.
  logic [1:0] lvl;
  logic [3:0] nib;
  always_comb begin
    if (colour) begin
      lvl = rgbi[3] ? 2'd3 : 2'd1;
      nib = {1'b0, rgbi[2:0]};
    end else begin
      lvl = !mono_en ? 2'd0 : (mono_i ? 2'd3 : 2'd2);
      nib = u104;
    end
  end

  logic [10:0] word;
  assign word = {~colour, hsync, ~vsync_n, ~(de | de_dly), ~vblank_n, lvl, nib};

  logic [1:0]  ph;
  logic [10:0] cur;
  logic        cur_ok;
  vid_fifo #(.W(11)) u_fifo (.clk_src(clk), .push(ck24), .word(word),
    .clk_vid(clk_vid), .ph(ph), .cur(cur), .cur_ok(cur_ok));

  function automatic logic [7:0] level(input logic [1:0] c);
    case (c)
      2'd1:    level = 8'hAA;
      2'd2:    level = 8'hCC;
      2'd3:    level = 8'hFF;
      default: level = 8'h00;
    endcase
  endfunction

  logic       mono;
  logic [3:0] pix;
  logic [2:0] on;
  assign mono = cur[10];
  assign pix  = cur[3:0];
  assign on   = mono ? {3{pix[~ph]}} : pix[2:0];

  // ---- clk_vid: mono border ----
  localparam int PIC_X = 36;
  localparam int PIC_W = 1024;
  localparam int VB_1K = ((800 + 2 * VB) * 1117 / 893 - 1024) / 2;
  localparam int VB_1KX = ((800 + 2 * VBX) * 1117 / 893 - 1024) / 2;
  localparam logic [10:0] WIN_L = 11'(PIC_X - HB);
  localparam logic [10:0] WIN_R = 11'(PIC_X + PIC_W + HB);
  localparam logic [10:0] WINX_L = 11'(PIC_X - HBX);
  localparam logic [10:0] WINX_R = 11'(PIC_X + PIC_W + HBX);
  localparam logic [10:0] PIC_L = 11'(PIC_X);
  localparam logic [10:0] PIC_R = 11'(PIC_X + PIC_W);
  localparam int VSD = VBX > VB_1KX ? VBX : VB_1KX;

  // Justification: (reg-a) pixel in the DE..DE DLY window, last HBlank
  // level, -VBLANK and VSYNC of this line, blank lines since the picture
  // and last frame's count, border flag of this line, VSYNC per line.
  logic [10:0] hx;
  logic        hb_q, vb_ln, vs_ln, bord;
  logic [6:0]  bl, bl_n;
  logic [VSD-2:0] vs_sr;

  logic        eol;
  logic [6:0]  bl_d;
  logic [VSD-1:0] vs_sr_d;
  logic [6:0]  vbm;
  logic [10:0] wl, wr;
  assign eol     = cur_ok && cur[7] && !hb_q;
  assign bl_d    = !vb_ln ? 7'd0 : (bl == 7'd127) ? bl : bl + 7'd1;
  assign vs_sr_d = {vs_sr, vs_ln};
  assign vbm     = ext ? (tall ? 7'(VB_1KX) : 7'(VBX)) : (tall ? 7'(VB_1K) : 7'(VB));
  assign wl      = !border ? PIC_L : ext ? WINX_L : WIN_L;
  assign wr      = !border ? PIC_R : ext ? WINX_R : WIN_R;

  always_ff @(posedge clk_vid) begin
    hb_q <= cur[7];
    hx   <= cur[7] ? 11'd0 : hx + 11'd1;
    if (!cur[7]) begin
      vb_ln <= cur[6];
      vs_ln <= cur[8];
    end
    if (eol) begin
      bl    <= bl_d;
      if (!vb_ln && bl != 7'd0) bl_n <= bl;
      bord  <= bl_d < vbm || {1'b0, bl_d} + {1'b0, vbm} >= {1'b0, bl_n};
      vs_sr <= vs_sr_d[VSD-2:0];
    end
  end

  always_ff @(posedge clk_vid) begin
    ce_pix <= cur_ok && (mono || ph == 2'd0);
    hs     <= cur[9];
    if (!mono || !border) begin
      vs     <= cur[8];
      vblank <= cur[6];
    end else begin
      if (eol) vs <= ext ? (tall ? vs_sr_d[VB_1KX-1] : vs_sr_d[VBX-1])
                         : (tall ? vs_sr_d[VB_1K-1] : vs_sr_d[VB-1]);
      vblank <= cur[6] && !bord;
    end
    hblank <= cur[7] || (mono && (hx < wl || hx >= wr));
    r <= on[2] ? level(cur[5:4]) : 8'h00;
    g <= on[1] ? level(cur[5:4]) : 8'h00;
    b <= on[0] ? level(cur[5:4]) : 8'h00;
  end
endmodule

`default_nettype wire
