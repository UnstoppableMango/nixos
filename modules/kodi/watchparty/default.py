import json
import os
import time
import urllib.parse
import uuid

import websocket
import xbmc
import xbmcaddon
import xbmcgui
import xbmcvfs

from watchparty import Room, RoomError, parse_room

# How far Kodi may drift from the room before it seeks back.
MAX_DRIFT = 3
# How long the room's timestamps lag a play, pause or seek.
SETTLE = 3
LOAD_TIMEOUT = 60

profile = xbmcvfs.translatePath(xbmcaddon.Addon().getAddonInfo("profile"))
state_file = os.path.join(profile, "state.json")


def notify(message):
    xbmcgui.Dialog().notification("WatchParty", message)


def kodi_url(video):
    """What Kodi plays for a room's video, or None for screen shares, file shares, the virtual browser and torrents."""
    url = urllib.parse.urlsplit(video)
    youtube = None
    if url.netloc == "youtu.be":
        youtube = url.path.lstrip("/")
    elif url.netloc.endswith("youtube.com"):
        youtube = urllib.parse.parse_qs(url.query).get("v", [None])[0]
    if youtube:
        return f"plugin://plugin.video.youtube/play/?video_id={youtube}"
    return video if url.scheme in ("http", "https") else None


class Player(xbmc.Player):
    stopped = False

    def onPlayBackStopped(self):
        self.stopped = True


class Follower:
    def __init__(self, room):
        self.room = room
        self.player = Player()
        self.paused = True
        self.leader = None
        # The position to seek to once Kodi has opened the video, and when it was asked to.
        self.pending = None
        self.loading_since = 0
        self.playing = False
        self.stop_ignored_until = 0
        self.settled_at = 0

    def handle(self, event, data):
        if event in ("REC:host", "REC:play", "REC:pause", "REC:seek"):
            self.settled_at = time.monotonic() + SETTLE
        if event == "REC:host":
            self.paused = data["paused"]
            self.load(data["video"], data["videoTS"])
        elif event in ("REC:play", "REC:pause"):
            self.paused = event == "REC:pause"
            self.apply_pause()
        elif event == "REC:seek":
            if self.pending is not None:
                self.pending = data
            elif self.playing:
                self.player.seekTime(data)
        elif event == "REC:tsMap":
            others = [ts for client, ts in data.items() if client != self.room.client_id]
            self.leader = max(others) if others else None
        elif event == "errorMessage":
            notify(str(data))

    def load(self, video, position):
        self.playing = False
        self.pending = None
        url = kodi_url(video)
        if not url:
            if self.player.isPlaying():
                self.ignore_stop()
                self.player.stop()
            notify("Kodi can't play what the room is showing" if video else "The room has nothing on")
            return
        self.ignore_stop()
        self.player.play(url)
        self.pending = position
        self.loading_since = time.monotonic()

    def ignore_stop(self):
        self.player.stopped = False
        self.stop_ignored_until = time.monotonic() + 5

    def apply_pause(self):
        if self.playing and self.paused != xbmc.getCondVisibility("Player.Paused"):
            self.player.pause()

    def tick(self):
        """Keeps Kodi with the room. Returns False once the viewer has stopped playback, which leaves the room."""
        if self.player.stopped and time.monotonic() > self.stop_ignored_until:
            return False
        self.player.stopped = False
        if self.pending is not None:
            if self.player.isPlayingVideo() and self.player.getTotalTime() > 0:
                if self.pending > 1:
                    self.player.seekTime(self.pending)
                self.pending = None
                self.playing = True
                self.apply_pause()
            elif time.monotonic() - self.loading_since > LOAD_TIMEOUT:
                self.pending = None
                notify("Kodi couldn't open the room's video")
            return True
        # Live streams have no length, and every viewer is at their own point in them.
        if (
            self.playing
            and not self.paused
            and self.leader is not None
            and time.monotonic() > self.settled_at
            and self.player.getTotalTime() > 0
        ):
            if abs(self.player.getTime() - self.leader) > MAX_DRIFT:
                self.player.seekTime(self.leader)
        return True


def load_state():
    try:
        with open(state_file) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_state(state):
    os.makedirs(profile, exist_ok=True)
    with open(state_file, "w") as f:
        json.dump(state, f)


def join(state, link):
    server, room_id = parse_room(link)
    passwords = state.setdefault("passwords", {})
    while True:
        try:
            return Room(server, room_id, state["clientId"], state["sessionId"], passwords.get(room_id, ""))
        except RoomError as e:
            if str(e) != "password":
                raise
        password = xbmcgui.Dialog().input("Room password", option=xbmcgui.ALPHANUM_HIDE_INPUT)
        if not password:
            return None
        passwords[room_id] = password


def main():
    state = load_state()
    link = xbmcgui.Dialog().input("WatchParty room link", state.get("room", ""))
    if not link:
        return
    state["room"] = link
    # The server ties a client id to the first session that claims it.
    state.setdefault("clientId", str(uuid.uuid4()))
    state.setdefault("sessionId", str(uuid.uuid4()))
    try:
        room = join(state, link)
    except (RoomError, OSError, websocket.WebSocketException) as e:
        notify(f"Couldn't join: {e}")
        return
    finally:
        save_state(state)
    if room is None:
        return
    room.emit("CMD:name", xbmc.getInfoLabel("System.FriendlyName") or "Kodi")
    notify("Following the room")
    follower = Follower(room)
    monitor = xbmc.Monitor()
    try:
        while not monitor.abortRequested():
            for event, data in room.receive(1):
                follower.handle(event, data)
            if not follower.tick():
                break
        notify("Left the room")
    except (RoomError, OSError, websocket.WebSocketException) as e:
        notify(f"Lost the room: {e}")
    finally:
        room.close()


main()
