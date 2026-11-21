# Installing Coherent from the floppy set

The Coherent 0.7.3 floppy set on zimmers.net
(`pub/cbm/firmware/computers/c900/`) installs onto a blank hard disk
image on this core, as on the real machine. About 25 minutes of disk
work at 6 MHz.

## The disk set

| File | Contents |
|---|---|
| Coherent.0.7.3.Vol1.Hi.Res.bin | boot and install floppy, HR card |
| Coherent.0.7.3.Vol1.Low.Res.bin | boot and install floppy, LR card |
| Coherent.0.7.3.Vol2.bin | /bin utilities |
| Coherent.0.7.3.Vol3.bin | /etc, /lib, /usr |

The `.bin` files are raw floppy images (512-byte blocks), which is what
the core expects. The OSD lists only `.img` files: rename them, for
example `Vol1.Hi.Res.img`. Some are a few bytes short of a whole block;
use them as they are.

## Before you start

- Display Card must match the Vol1 floppy: HR for Hi.Res, LR for
  Low.Res. The Hi.Res floppy on the default LR card stops at "Automatic
  boot in progress" on screen while the system runs on the serial line.
- The installer runs on the serial console (U74 B, 9600 baud, OSD
  Serial Port default). Connect a terminal to the MiSTer UART. The
  floppy's screen console gets only the single-user shell.
- Blank hard disk: 21,307,392 bytes of zeros, the geometry the stock
  kernel is built for (612 cylinders, 4 heads, 17 sectors):

      truncate -s 21307392 hd.img

  No low-level format is needed.
- Memory 1M and CPU 6 MHz are fine; faster speeds also work.

## Install

1. Mount Vol1 on Floppy 1 and the blank image on Hard Disk 0. Reset.
2. The screen shows `#`, the single-user root shell. Press Ctrl-D for
   multi-user; `Coherent login:` appears on the serial console. Log in
   as `root`.
3. On the serial console run `build` and answer its prompts. The bad
   block scan takes about 5 minutes, `mkfs` about 2.5. `build` makes the
   terminal it runs on the installed system's console.
4. Mount Vol2 on Floppy 1 (it holds no kernel, so the boot ROM falls
   through to the hard disk). Reset.
5. The hard disk boots into `cpsys`: "Insert volume 2 and press return
   key". Press Return (about 8 minutes), then mount Vol3 when asked
   and press Return (about 6 minutes).
6. Eject the floppy and Reset. At `#` press Ctrl-D and log in as `root`.
   `df` shows `/dev/hd0` with about 5200 of 10149 blocks used.

## After installing

- `build` makes a file system on `hd0` only, yet the installed `/etc/rc`
  also mounts `hd1` to `hd3` (on /u, /v and /tmp); those mounts fail
  without a message. To use them, run `/etc/mkfs /dev/hdN 10336` for N =
  1, 2, 3.
- Hi.Res installs drive the HR card only; see KNOWN_ISSUES.md for the
  other limits of the stock software.
- Wait for the disk LED to go out before switching off (README, Disk
  images).
