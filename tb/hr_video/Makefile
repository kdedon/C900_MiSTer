# HR video window bench: hr_syn timing into hr_video, all JP3 modes.
ROOT := ../..
HR   := $(ROOT)/rtl/hr_display
SRCS := $(ROOT)/rtl/common/c900_sync2.sv $(ROOT)/rtl/common/vid_fifo.sv $(ROOT)/rtl/host/hr_video.sv \
  $(HR)/hr_u262.sv $(HR)/hr_syn.sv

VFLAGS := --binary --timing -Wall -Wno-fatal --timescale 1ps/1ps +incdir+$(HR)

.PHONY: all clean
all: obj_hr/tb_hr_video
	./obj_hr/tb_hr_video

obj_hr/tb_hr_video: tb_hr_video.sv $(SRCS)
	verilator $(VFLAGS) -O3 --Mdir obj_hr --top-module tb_hr_video -o tb_hr_video $(SRCS) tb_hr_video.sv > /dev/null

clean:
	rm -rf obj_hr
