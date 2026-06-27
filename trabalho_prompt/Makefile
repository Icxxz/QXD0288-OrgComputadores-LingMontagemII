CROSS_COMPILE ?= arm-linux-gnueabihf-

#FILES = uart.s utils.s wdt.s cp15.s gpio.s

OBJS = obj/startup.o obj/uart.o obj/utils.o obj/wdt.o obj/cp15.o obj/gpio.o obj/rtc.o

obj/%.o: src/%.s
	$(CROSS_COMPILE)as $< -o $@

all:  $(OBJS)
	$(CROSS_COMPILE)ld -o startup -T memmap $(OBJS)
	$(CROSS_COMPILE)objcopy startup bin/startup.bin -O binary
	$(CROSS_COMPILE)objdump -DSx -b binary -marm bin/startup.bin > startup.lst
	cp bin/*.bin /tftpboot

clean:
	rm -f obj/*.o bin/*.bin bin/*.lst
	


