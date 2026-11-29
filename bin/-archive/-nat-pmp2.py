#!/usr/bin/python3

import socket, struct
GW = "192.168.88.1"
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.settimeout(3)
# version 0, opcode 2 = TCP (1 = UDP), reserved, internal port, suggested external port, lifetime
s.sendto(struct.pack("!BBHHHI", 0, 2, 0, 8080, 8080, 3600), (GW, 5351))
d, _ = s.recvfrom(64)
ver, op, result, epoch, iport, eport, life = struct.unpack("!BBHIHHI", d)
print("result:", result, "| internal:", iport, "| external:", eport, "| lease:", life)