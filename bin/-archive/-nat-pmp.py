#!/usr/bin/python3

import socket
import struct

GW = "192.168.88.1"   # your router's LAN IP
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.settimeout(3)
s.sendto(b"\x00\x00", (GW, 5351))   # version 0, opcode 0 = "external address request"
try:
    d, _ = s.recvfrom(64)
    ver, op, result, epoch = struct.unpack("!BBHI", d[:8])
    print("result code:", result, "(0 = success)")
    print("public IP:", socket.inet_ntoa(d[8:12]))
except TimeoutError:
    print("no reply: NAT-PMP is not reachable on", GW)