"""Host-side stand-in for CoMapeo Desktop: advertise an echo service on one address and browse."""
import socket, sys, threading, time
from zeroconf import IPVersion, ServiceBrowser, ServiceInfo, Zeroconf

TYPE = "_nsdtest._tcp.local."
addr, name, seconds = sys.argv[1], sys.argv[2], int(sys.argv[3])

srv = socket.socket()
srv.bind((addr, 0))
srv.listen()
port = srv.getsockname()[1]

def serve():
    while True:
        c, peer = srv.accept()
        line = c.makefile().readline().strip()
        print(f"echo request from {peer[0]}: {line}", flush=True)
        c.sendall(f"ECHO:{line}\n".encode())
        c.close()

threading.Thread(target=serve, daemon=True).start()

zc = Zeroconf(interfaces=[addr], ip_version=IPVersion.V4Only)
zc.register_service(ServiceInfo(TYPE, f"{name}.{TYPE}", addresses=[socket.inet_aton(addr)], port=port))
print(f"advertising {name} on {addr}:{port}", flush=True)

class Listener:
    def add_service(self, zc, t, n):
        info = zc.get_service_info(t, n)
        print(f"host found {n} at {info.parsed_addresses() if info else '?'}", flush=True)
    def update_service(self, *a): pass
    def remove_service(self, *a): pass

ServiceBrowser(zc, TYPE, Listener())
time.sleep(seconds)
zc.close()
