#!/usr/bin/env python3
"""A bad network between a joiner and the host, for tests/net_match.gd.

Forwards UDP from --listen to the host at --to, losing some packets and
delaying the rest (with jitter, so some arrive out of order), and can go
completely silent for a while, as when a phone's Wi-Fi drops out:

    python3 tests/udp_proxy.py --listen 47820 --to 47810 --loss 0.1 \\
        --delay 0.06 --jitter 0.03 --blackout 20:14 --for 120

Each client address (a reconnect comes from a new port) gets its own
socket towards the host. Times are seconds since the proxy started.
"""
import argparse
import heapq
import random
import select
import socket
import time


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--listen", type=int, default=47820)
    ap.add_argument("--to", type=int, default=47810)
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--loss", type=float, default=0.1, help="chance each packet is lost")
    ap.add_argument("--delay", type=float, default=0.06, help="one-way delay (s)")
    ap.add_argument("--jitter", type=float, default=0.03, help="up to this much extra delay (s)")
    ap.add_argument("--blackout", default="", help="START:SECONDS with nothing getting through")
    ap.add_argument("--for", dest="duration", type=float, default=120.0, help="quit after (s)")
    ap.add_argument("--seed", type=int, default=1)
    args = ap.parse_args()
    rng = random.Random(args.seed)
    black = None
    if args.blackout:
        start, length = (float(x) for x in args.blackout.split(":"))
        black = (start, start + length)

    front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    front.bind(("127.0.0.1", args.listen))
    upstream = {}   # client address -> its socket towards the host
    client_of = {}  # that socket -> client address
    queue = []      # (when, n, socket, data, address)
    stats = {"in": 0, "lost": 0, "blacked": 0}
    t0 = time.monotonic()
    try:
        _run(args, rng, black, front, upstream, client_of, queue, stats, t0)
    except KeyboardInterrupt:
        pass
    print("udp_proxy: %(in)d packets, %(lost)d lost, %(blacked)d in the blackout" % stats, flush=True)


def _run(args, rng, black, front, upstream, client_of, queue, stats, t0):
    n = 0

    def send_later(sock, data, addr):
        nonlocal n
        now = time.monotonic() - t0
        stats["in"] += 1
        if black and black[0] <= now < black[1]:
            stats["blacked"] += 1
            return
        if rng.random() < args.loss:
            stats["lost"] += 1
            return
        n += 1
        heapq.heappush(queue, (now + args.delay + rng.random() * args.jitter, n, sock, data, addr))

    while time.monotonic() - t0 < args.duration:
        now = time.monotonic() - t0
        wait = 0.05 if not queue else max(0.0, min(0.05, queue[0][0] - now))
        ready, _, _ = select.select([front] + list(client_of), [], [], wait)
        for sock in ready:
            data, addr = sock.recvfrom(65536)
            if sock is front:
                if addr not in upstream:
                    up = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    up.bind(("127.0.0.1", 0))
                    upstream[addr] = up
                    client_of[up] = addr
                send_later(upstream[addr], data, (args.host, args.to))
            else:
                send_later(front, data, client_of[sock])
        now = time.monotonic() - t0
        while queue and queue[0][0] <= now:
            _, _, sock, data, addr = heapq.heappop(queue)
            sock.sendto(data, addr)


if __name__ == "__main__":
    main()
