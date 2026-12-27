"""A WatchParty room as its server speaks it: socket.io 4 over a websocket, one namespace per room."""

import json
import time
import urllib.parse
import urllib.request

import websocket

DEFAULT_SERVER = "https://www.watchparty.me"


class RoomError(Exception):
    pass


def parse_room(link):
    """Returns the server and room id of a room link, a /r/ vanity link or a bare room id."""
    link = link.strip()
    url = urllib.parse.urlsplit(link)
    if not url.netloc:
        return DEFAULT_SERVER, link.strip("/#")
    server = f"{url.scheme}://{url.netloc}"
    if url.fragment:
        return server, url.fragment
    path = [p for p in url.path.split("/") if p]
    if len(path) == 2 and path[0] == "watch":
        return server, path[1]
    if len(path) == 2 and path[0] == "r":
        with urllib.request.urlopen(f"{server}/resolveRoom/{urllib.parse.quote(path[1])}") as resp:
            room = json.load(resp)
        if room:
            return server, room["roomId"].lstrip("/")
    raise RoomError(f"Not a WatchParty room: {link}")


class Room:
    def __init__(self, server, room_id, client_id, session_id, password=""):
        self.client_id = client_id
        self.namespace = "/" + room_id
        with urllib.request.urlopen(f"{server}/resolveShard/{room_id}") as resp:
            shard = resp.read().decode().strip()
        query = urllib.parse.urlencode(
            {
                "EIO": 4,
                "transport": "websocket",
                "clientId": client_id,
                "password": password,
                "shard": shard,
                "roomId": room_id,
            }
        )
        self.ws = websocket.create_connection(f"{server.replace('http', 'ws', 1)}/socket.io/?{query}", timeout=15)
        self.ws.recv()  # engine.io's open packet
        self._send("40", {"sessionId": session_id})
        for event, _ in self.receive(15):
            if event == "connect":
                return
        raise RoomError("The room did not answer")

    def _send(self, kind, data):
        self.ws.send(f"{kind}{self.namespace},{json.dumps(data)}")

    def emit(self, event, data):
        self._send("42", [event, data])

    def receive(self, timeout):
        """Yields each event that arrives within timeout seconds, answering the server's pings."""
        deadline = time.monotonic() + timeout
        while (left := deadline - time.monotonic()) > 0:
            self.ws.settimeout(left)
            try:
                packet = self.ws.recv()
            except websocket.WebSocketTimeoutException:
                return
            if packet == "2":
                self.ws.send("3")
                continue
            kind, _, rest = packet.partition(self.namespace)
            payload = json.loads(rest[1:]) if rest.startswith(",") else None
            if kind == "40":
                yield "connect", payload
            elif kind == "42":
                yield payload[0], payload[1] if len(payload) > 1 else None
            elif kind == "44":
                raise RoomError(payload.get("message", "Refused"))
            elif kind in ("1", "41"):
                raise RoomError("The room closed the connection")

    def close(self):
        self.ws.close()
