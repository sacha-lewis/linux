"""Runs inside the box. Hermes starts it and talks to it; it passes everything
to the helper on the laptop through a socket file in /helper.

The box opens the socket and the helper connects, because SELinux blocks the
other direction.
"""
import os
import socket
import sys
import threading

path = f"/helper/{os.getpid()}-{os.urandom(4).hex()}.sock"
with socket.socket(socket.AF_UNIX) as server:
    server.bind(path)
    try:
        server.listen(1)
        server.settimeout(20)
        helper, _ = server.accept()
    except TimeoutError:
        sys.exit("the DigiAI helper on the laptop did not answer")
    finally:
        os.unlink(path)


def to_helper():
    while data := os.read(0, 65536):
        helper.sendall(data)
    helper.shutdown(socket.SHUT_WR)


helper.settimeout(None)
threading.Thread(target=to_helper, daemon=True).start()
while data := helper.recv(65536):
    while data:
        data = data[os.write(1, data):]
