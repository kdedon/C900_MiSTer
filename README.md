# C900_MiSTer

MiSTer FPGA core for the Commodore 900, a Zilog Z8001 Unix (Coherent)
workstation from 1984-85, never sold. Target: DE10-Nano (Cyclone V
5CSEBA6U23I7).

Boots Coherent from hard disk or floppy to a login:

- with the LR text card
- with the HR bitmap card and mouse
- headless, on the serial console

Also built: keyboard, RTC, second hard disk and the NON-STOCK options (RAM
card, LANCE, LC card, Z8070, 10/12/48 MHz CPU, serial mouse). Verilator
runs the whole core through the boot ROM (`tb/core/gate.sh <rom_dir>`),
cycle for cycle against the C900 Go simulator.

- Open problems: docs/KNOWN_ISSUES.md
- How the machine works: docs/theory/README.md
- The 1985 software on this core, and workarounds: docs/KNOWN_ISSUES.md

The rule: match the real hardware.

- A part without RTL is a stub: real port list, outputs held inactive.
- A chip model has only its real chip's ports and runs from its clock
  pins (docs/DECISIONS.md).
- Options the real machine never had are labelled NON-STOCK and off by
  default. Off, they leave the stock machine unchanged.

## Layout

```
C900.sv             emu: MiSTer shell (hps_io, PLL, reset, video, UART, SDRAM)
C900.qpf/.qsf/.sdc  Quartus project; sources in files.qip
sys/                Template_MiSTer framework, byte-identical (do not edit)
rtl/c900_core.sv    the machine: backplane, bus resolution, cards
rtl/clock/          Y1 12 MHz oscillator, LS93, off-board crystal stand-ins
rtl/common/         sync, reset sync, ROM, display RAM, video FIFO
rtl/motherboard/    CPU board: I/O decode, U54, DRAM, latch, RTC,
                    8716 PDMAC (pdmac/), mainboard
rtl/fdc/            floppy controller (CPU board sheets 13-16): 6508, 8723,
                    drives
rtl/hdc/            WD1003-CMD hard disk card: 8049, U8, WD2010, WD10C20, drive
rtl/keyboard/       keyboard (6500/1) and the 311075 daughterboard
rtl/hr_display/     HR graphics card (top hr_card)
rtl/lr_display/     LR text card: CRTC (mc6845/), U13, U18, U22, CDR,
                    pixel path, U31 and U36 SCCs
rtl/lc_display/     NON-STOCK LC card: 8568 VDC
rtl/expansion/      NON-STOCK: LANCE card, RAM card, Z8070 APU
rtl/host/           platform adapters: PS/2 keyboard, PS/2 and serial mouse
                    adapters, disk images, LANCE link, HR video
rtl/sdram/          SDRAM controller
rtl/pll/, pll.*     user PLL: 48 MHz system, 96 MHz SDRAM, 32 MHz LC card
rtl/pll_vid.v       video PLL, reprogrammed per card
                    (HR 96 MHz, LR 65.028 MHz, LC 64 MHz)
rtl/vendor/         synced external RTL + MANIFEST.txt (do not edit)
rtl/vendor_patches/ local patches applied by sync_vendor.sh
tb/                 per-board testbenches (tb/README.md)
lint/               Verilator waivers (rtl/vendor, moved chips)
scripts/            sync_vendor.sh, build.sh, make_boot_rom.sh
docs/               theory/ (how the C900 works), DECISIONS, EXPANSIONS,
                    KNOWN_ISSUES
releases/           release .rbf files
```

## Vendored RTL

External RTL is copied into `rtl/vendor/`. The Quartus project references
nothing outside the repo.

```
scripts/sync_vendor.sh             # from ../k8000/rtl and the upstream cores
SYNC_SYS=1 scripts/sync_vendor.sh  # also refresh sys/ from ../Template_MiSTer
```

The script copies each source at a commit (`HEAD`, or `K8000_REF`) with
`git archive` and records the commits in `rtl/vendor/MANIFEST.txt`. It:

- reports uncommitted changes in a source, without copying them
- fetches, never pulls
- refuses a source behind its upstream; `FORCE=1` overrides

Sources:

- k8000: Z8001 CPU, Z8010 MMU, Z8030 SCC, Z8036 CIO, Z8070 FPU
- NeoGeo_MiSTer: SDRAM controller
- C128_MiSTer (patched): 8563/8568 VDC
- upstream VHDL: T65 (`rtl/vendor/t65`), T48 (`rtl/vendor/t48`)

Quartus compiles the VHDL. The Verilator benches netlist it at build time
with the pinned GHDL that `scripts/get_ghdl.sh` fetches into `tools/ghdl`
(`mk/ghdl.mk`).

## Firmware

ROM images are not distributed. Build the core's files from your C900 ROM
dumps and copy them to `games/C900/` on the MiSTer (layout:
docs/DECISIONS.md).

| File | Contents |
|---|---|
| `boot0.rom` | boot ROM: 32 KB (23128 pair) or 64 KB (27256 pair), U17 then U18 |
| `boot1.rom` | 6508, 8049, 6500/1 and LR character ROMs, 16 KB |
| `boot2.rom` | LANCE card boot ROM (`firmware/lance_bootrom`, `make`); optional |

```
scripts/make_boot_rom.sh <rom_dir> [out_dir] [u17_32k u18_32k]
```

`boot.rom` from earlier releases is not accepted: delete it.

## Disk images

Mount floppy images on S0/S1 and hard disk images on S2/S3 from the OSD.

Images stream on demand; nothing is copied to DDR memory. The drive's
current cylinder is read into block RAM when the head moves. It is written
back when the head leaves or after 0.1 s without writes. The disk LED stays
on while writes are pending. Wait for it to go out before ejecting or
switching off, or the last writes are lost (docs/DECISIONS.md).

- Floppy: raw 512-byte blocks, `.img` or `.bin`. The zimmers.net images
  load as they are.
- Hard disk (`.img` or `.hdf`): raw, sized to a C900 drive type, or a fixed
  VHD of at most 2047 cylinders, 8 heads and 17 sectors. Any other image is
  no drive.

Installing Coherent from the floppy set onto a blank hard disk:
docs/INSTALLING_COHERENT.md.

## Display card

OSD Display Card:

- LR
- HR
- None: empty slot, black video
- LC 8563: 8568 colour card, 64 KB, ports 0181H/0183H, ID C1 at 01FFH,
  INTR on the non-vectored _NVI

OSD HR Mode, shown with the HR card, sets its JP3 jumper:

- 1024x800 (mono)
- 1024x1024 (mono)
- 640x400 RGBI (colour)

Changes take effect after reset.

OSD Border:

- Off (default): the picture alone
- On: the monitor margin around the HR mono and LR picture
- Extended: the HR mono margin widened to the card's full blanking
  (1080 x 864, 1.25x on 1080p); LR as On

On 1080p, pick a filter from Interpolation (Soft) to Interpolation (Sharp)
in the OSD video processing menu. At fractional scales the default filter
blends the HR 1-pixel lines into grey.

## Keyboard

Every C900 key is on a US 104-key PC keyboard.

**PC keyboard to C900 keys**

![PC keyboard to C900 keys](docs/img/keymap-c900.png)

| PC key | Does |
|---|---|
| F12 | opens the OSD, as in other cores |
| Menu | PF2, which types "." |
| keypad . | C900 keypad ".": types "00" under Coherent |

Image generated from rtl/host/ps2_kbd_matrix.sv by scripts/gen_kbd_img.py.

## Memory

OSD Motherboard RAM:

- 1M (default)
- 512K

Page 1 RAM card (non-stock), from segment 18H up:

- None
- 2M
- 4M
- 8M
- 15M

The stock BIOS works with 2M on every display card. With the LR card, 4M,
8M and 15M need the new BIOS: the stock one takes the LR character RAM
(37H) as memory.

Changes take effect after reset.

## CPU clock

OSD CPU Clock:

- 6 MHz (default): stock. Y1 12 MHz crystal divided by two; a Z8001A
  (6 MHz grade) on the board.
- 10 MHz (non-stock): the fastest Z8000 Zilog sold (Z8001B, later
  Z0800110). Not a C900 configuration.
- 12 MHz (non-stock): a Z8000 overclocked slightly past the 10 MHz part.
  Not a C900 configuration.
- 48 MHz (non-stock): a fantasy accelerator. Not a C900 configuration.
  Residuals: docs/DECISIONS.md, docs/KNOWN_ISSUES.md.

Only the CPU clock moves. Every other chip, I/O cycle and DMA keeps stock
timing. The turbo logic stretches CPU cycles to meet it
(docs/DECISIONS.md). Sources: docs/theory/SYSTEM.md sec. 2.

Changes take effect after reset.

## Serial port

OSD Serial Port picks the SCC line on the MiSTer UART (/dev/ttyS1 on the
HPS):

- U74 B (console): default
- U74 A
- LR U31 A
- LR U31 B
- LR U36 A
- LR U36 B

The LR lines idle without the LR card. Unpicked lines idle with nothing
attached. Set connection and speed in the UART menu. The switch takes
effect at once. Switching while the line is busy may garble a character.
Example: SLIP on tty51 (U74 A), console on a display card.

Page 1 Serial mouse (non-stock, off by default): the MiSTer mouse as a
1200-baud Mouse Systems mouse on U74 A. It takes over U74 A's input from
the MiSTer UART. Not offered with the HR card, which has its own mouse
port.

## Network

Page 1 Network interface (non-stock):

- None (default)
- eth0
- eth1
- wlan0
- tap0

Any but None fits the LANCE card (Am7990). Its frames pass through a ring
in DDR memory to Main, which bridges them to that MiSTer interface. Card
boot ROM: `boot2.rom`.

The bridge needs the network Main, `releases/MiSTer_gennet` (Main_MiSTer
branch `generic-net`). Copy it to `/media/fat` and add to `MiSTer.ini`:

```
[C900]
main=MiSTer_gennet
```

Changes take effect after reset.

## Lint

```
make lint
```

Verilator `-Wall` over the core (top `c900_core`) and the platform
adapters. Our RTL has no suppressions. `lint/vendor.vlt` waives
`rtl/vendor/`, which is linted in its home repo.

## Build

```
scripts/build.sh
```

Full Quartus compile, on at most 4 processors, in the pinned Quartus Lite
17.0.2 Docker image or with `quartus_sh` on PATH. Writes
`output_files/C900.rbf` and `output_files/summary.txt`. Fails on negative
slack.

Timing rule (scripts/timing_check.sh): every clock's setup, hold, recovery
and removal slack >= 0, except pll_hdmi setup (framework scaler), allowed
down to -0.250 ns.

## License

The core's own files are licensed under the GNU General Public License,
version 2 or (at your option) any later version (LICENSE). Some vendored
files are GPL version 3 or later: rtl/vendor/sdram/sdram.sv and, in sys/,
hps_io.sv, ddr_svc.sv, scandoubler.v and sd_card.sv. A core built from
this repository (the .rbf) is therefore distributed under GPL version 3.
Sources and commits of vendored files: rtl/vendor/MANIFEST.txt.

## AI disclosure

This core was developed with AI assistance (Claude, by Anthropic) for
writing and reviewing the RTL, simulation benches and documentation,
analysing the original software and running the hardware tests. Hardware
results were checked on a real DE10-Nano.

## Thanks

Thanks to the people whose help, hardware and research made this project
possible:

- [Bo Zimmerman](https://www.zimmers.net/), who let me use his C900.
  Without that, my journey with this machine would never have started. His
  documentation and help were invaluable in getting the project off the
  ground.
- [Michał Pleban](https://github.com/MichalPleban), for great stories of
  bootstrapping hard drives, his work modernizing Coherent, a wealth of
  useful documentation, and much more. His contributions made this project
  far more accurate and usable.
- The [Classic Computing forum](https://forum.classic-computing.de), for C900
  discussion, high-resolution photos, and previously missing chip information.

## Acknowledgements

This core could not exist without the following projects:

* The MiSTer project (Template_MiSTer framework, SDRAM controller by Sorgelig)
* T48, (c) 2004-2023 Arnim Laeuger
* T65, (c) 2002-2015 Daniel Wallner, Mike Johnson, Wolfgang Scherr,
  Morten Leikvoll
* VDC (8563/8568), from C128_MiSTer by Erik Scheffers
* MC6845, from BBC Micro for Altera DE1 (c) 2011 Mike Stirling,
  (c) 2022 David Banks
