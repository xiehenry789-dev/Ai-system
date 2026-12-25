"""The microphone and speakers for Live mode.

Sound goes in as 16 kHz and comes out as 24 kHz, both plain 16-bit mono, which is what Google's
live service uses. Nothing is written to disk.
"""

from __future__ import annotations

import array
import logging
import math
import threading
import time
from collections import deque
from typing import Callable

log = logging.getLogger("jarvis")

MIC_RATE, SPEAKER_RATE = 16_000, 24_000
BLOCK = 640  # 40 ms of microphone sound
TAIL = 0.35  # the room still echoes this long after JARVIS stops talking
TALK_OVER = 3  # this many loud blocks in a row (about 0.1 s) means you're talking over JARVIS


def loudness(pcm: bytes) -> float:
    samples = array.array("h", pcm)
    return math.sqrt(sum(s * s for s in samples) / len(samples)) if samples else 0.0


class EchoGate:
    """Keeps JARVIS from hearing itself through the speakers, while letting you talk over it.

    While JARVIS talks, the microphone picks up its voice at a fairly steady level. Only sound
    clearly louder than that goes through. With headphones there's no echo, so everything does."""

    def __init__(self, headphones: bool = False) -> None:
        self.headphones = headphones
        self.echo = 400.0  # how loud JARVIS sounds in the microphone, learned as it talks
        self.held: deque[bytes] = deque(maxlen=TALK_OVER)
        self.open = False

    def __call__(self, pcm: bytes, speaking: bool) -> bytes:
        if self.headphones or not speaking:
            self.held.clear()
            self.open = False
            return pcm
        if self.open:
            return pcm
        level = loudness(pcm)
        if level > max(1200.0, self.echo * 2.5):
            self.held.append(pcm)
            if len(self.held) == TALK_OVER:
                self.open = True
                return b"".join(self.held)  # the start of what you said isn't lost
        else:
            self.held.clear()
            self.echo += (level - self.echo) * 0.1
        return bytes(len(pcm))  # silence, so the service keeps its sense of time


class Sound:
    """The real devices. `on_mic` gets each block of microphone sound, on the sound thread."""

    def __init__(self, on_mic: Callable[[bytes], None], headphones: bool = False) -> None:
        self.on_mic = on_mic
        self.gate = EchoGate(headphones)
        self.muted = False
        self.silent = False  # don't play JARVIS's voice (the words still show)
        self._queue = bytearray()
        self._lock = threading.Lock()
        self._spoke_at = -1e9
        self.mic = self.speaker = None

    def start(self) -> list[str]:
        """Opens both devices. Returns what didn't work, in plain words."""
        problems = []
        try:
            import sounddevice as sd
        except Exception as err:  # not installed, or no sound system
            log.warning("No sound: %r", err)
            return ["Sound isn't available, so type to me instead. Running “Install JARVIS.bat” again may fix it."]
        try:
            self.speaker = sd.RawOutputStream(samplerate=SPEAKER_RATE, channels=1, dtype="int16",
                                              callback=self._play)
            self.speaker.start()
        except Exception as err:
            log.warning("No speakers: %r", err)
            self.speaker = None
            problems.append("I couldn't open your speakers, so I'll answer in text.")
        try:
            self.mic = sd.RawInputStream(samplerate=MIC_RATE, channels=1, dtype="int16", blocksize=BLOCK,
                                         callback=self._record)
            self.mic.start()
        except Exception as err:
            log.warning("No microphone: %r", err)
            self.mic = None
            problems.append("I couldn't open your microphone, so type to me instead. Check Windows Settings → "
                            "Privacy & security → Microphone → Let desktop apps access your microphone.")
        return problems

    @property
    def speaking(self) -> bool:
        return bool(self._queue) or time.monotonic() - self._spoke_at < TAIL

    def _record(self, data, _frames, _time, _status) -> None:
        if not self.muted:
            self.on_mic(self.gate(bytes(data), self.speaking))

    def _play(self, out, _frames, _time, _status) -> None:
        with self._lock:
            chunk = bytes(self._queue[:len(out)])
            del self._queue[:len(out)]
        if chunk:
            self._spoke_at = time.monotonic()
        out[:] = chunk + bytes(len(out) - len(chunk))

    def play(self, pcm: bytes) -> None:
        if self.speaker and not self.silent:
            with self._lock:
                self._queue += pcm

    def hush(self) -> None:
        """You started talking: drop what's left of JARVIS's sentence."""
        with self._lock:
            self._queue.clear()

    def close(self) -> None:
        for stream in (self.mic, self.speaker):
            try:
                if stream:
                    stream.stop()
                    stream.close()
            except Exception:
                log.exception("Could not close a sound device")
        self.mic = self.speaker = None
