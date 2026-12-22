#!/usr/bin/env python3
import usb.core, time, sys
try:
    devs=list(usb.core.find(find_all=True, idVendor=0x339b, idProduct=0x107d))
    for dev in devs:
        try:
            r=dev.ctrl_transfer(0xC0, 0xA5, 0x000E, 0, 8, timeout=2000)
            print('switch14 sent', dev.bus, dev.address, list(r))
            sys.exit(0)
        except Exception as e:
            print('switch14 err', dev.bus, dev.address, repr(e))
except Exception as e:
    print('find err', repr(e))
sys.exit(1)
