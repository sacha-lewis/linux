"""Passes connections on port 11434 to one address, given as the argument.

Runs in its own container. It is the only thing the Hermes container can reach.
"""
import signal
import socket
import sys
import threading

PORT = 11434
TARGET = (sys.argv[1], PORT)


def pipe(source, target):
    try:
        while data := source.recv(65536):
            target.sendall(data)
    except OSError:
        pass
    finally:
        try:
            target.shutdown(socket.SHUT_WR)
        except OSError:
            pass


def handle(client):
    with client:
        try:
            model = socket.create_connection(TARGET, timeout=10)
        except OSError as error:
            print(f"can't reach the model: {error}", flush=True)
            return
        with model:
            model.settimeout(None)  # answers can take minutes
            threading.Thread(target=pipe, args=(client, model), daemon=True).start()
            pipe(model, client)


signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
with socket.create_server(("0.0.0.0", PORT)) as server:
    while True:
        connection, _ = server.accept()
        threading.Thread(target=handle, args=(connection,), daemon=True).start()
