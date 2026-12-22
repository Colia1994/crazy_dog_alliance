"""Regenerate the original weapon Foley with Python 3 (standard library only).

All timings are in milliseconds. Render offline so no oscillator, filter or
random-number work needs to run during a game. One trigger is one mono clip.
"""
import array
import math
import random
import sys
import wave
from pathlib import Path

RATE = 24000
OUT = Path(__file__).resolve().parents[1] / "assets/audio"
TAU = math.tau


class Sound:
    def __init__(self, name):
        self.name = name
        self.rand = random.Random(name)
        self.pcm = []

    def layer(self, start, duration, gain, rise, decay, samples):
        offset = round(start * RATE / 1000)
        size = round(duration * RATE / 1000)
        self.pcm.extend([0.0] * max(0, offset + size - len(self.pcm)))
        for i in range(size):
            t = i / size
            attack = min(1.0, duration * t / rise)
            release = min(1.0, (size - i - 1) / (RATE * 0.008))
            self.pcm[offset + i] += gain * attack * release * math.exp(-decay * t) * next(samples)

    def tone(self, start, duration, f0, f1, gain, rise=1.0, decay=5):
        def oscillator():
            phase = 0.0
            for i in range(round(duration * RATE / 1000)):
                t = i * 1000 / RATE / duration
                phase += TAU / RATE * (f1 + (f0 - f1) * (1 - t) ** 5)
                yield math.sin(phase)
        self.layer(start, duration, gain, rise, decay, oscillator())

    def air(self, start, duration, f0, f1, gain, rise=1.0, decay=4, q=1.0):
        # Swept bandpass through white noise. A higher Q gives the whistle
        # of a blade, a broad band gives a puff of air or a short crack.
        def filtered():
            x1 = x2 = y1 = y2 = 0.0
            for i in range(round(duration * RATE / 1000)):
                t = i * 1000 / RATE / duration
                angle = TAU / RATE * (f0 + (f1 - f0) * t)
                a = math.sin(angle) / (2 * q)
                x = self.rand.uniform(-1, 1)
                y = (a * (x - x2) + 2 * math.cos(angle) * y1 - (1 - a) * y2) / (1 + a)
                x2, x1, y2, y1 = x1, x, y1, y
                yield y * math.sqrt(q * 1600 / (f0 + (f1 - f0) * t))
        self.layer(start, duration, gain, rise, decay, filtered())

    def ring(self, start, duration, pitch, gain):
        for ratio, volume in [(1, 1), (1.48, .54), (2.16, .35), (3.72, .2)]:
            self.tone(start, duration, pitch * ratio, pitch * ratio * .997,
                      gain * volume, 1.4, 3.2 + .6 * ratio)

    def knock(self, start, pitch, gain):
        self.air(start, 32, 2950, 710, gain, .4, 6)
        self.tone(start, 71, pitch * 1.4, pitch, gain * .65)
        self.tone(start, 57, pitch * 2.65, pitch * 2.46, gain * .32)

    def save(self, level=1.0):
        # Match energy rather than peak-normalising all short and long clips
        # alike. Soft saturation rounds the loudest transients before mixing.
        energy = sum(x*x for x in self.pcm) / RATE
        gain = .083 * level / math.sqrt(energy)
        data = array.array('h', (round(27850 * math.tanh(x * gain)) for x in self.pcm))
        if sys.byteorder != "little":
            data.byteswap()
        with wave.open(str(OUT / (self.name + ".wav")), "wb") as file:
            file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            file.writeframes(data.tobytes())


def melee():
    for name in ["fist", "snow_claw"]:
        s = Sound(name)
        s.air(0, 93, 640, 2300, 1.15, 18, 2.9)
        for i in range(3):
            s.air(12 + 12*i, 46, 4250 - i*520, 1020, .72, 3, 3, 2.5)
        s.knock(41, 270, .45)
        if name == "snow_claw":
            s.ring(29, 145, 1260, .24)
            s.ring(54, 108, 1880, .15)
        s.save(.93)

    for name, freq, length, hit in [("knife", 2700, 86, 32), ("sword", 1370, 157, 63),
                                    ("spear", 920, 125, 48), ("twin_fang", 2040, 82, 29)]:
        s = Sound(name)
        for start, pitch in ([(0, freq), (49, freq*.76)] if name == "twin_fang" else [(0, freq)]):
            s.air(start, length, pitch * .43, pitch * 2, 1.35, hit * .7, 3, 2)
            s.air(start+hit, length * .57, pitch * 1.8, 510, .92, 1, 3)
            s.ring(start+hit, length, pitch * .63, .18)
        if name == "spear":
            s.knock(hit, 355, .55)
        s.save(.91 if name == "knife" else 1.01)

    for name, pitch in [("hammer", 155), ("riot_shield", 244), ("wrench", 395)]:
        s = Sound(name)
        s.air(0, 82, 420, 1300, .67, 29, 2.8)
        s.knock(35, pitch, 1)
        s.tone(36, 138, pitch * 1.55, pitch * .45, .88, 1.4)
        if name == "hammer":
            s.knock(53, 319, .42)
        else:
            s.ring(36, 160, pitch * 2.14, .42)
            s.air(30, 102, 5270, 760, .55)
        s.save(1.22)

    for name, teeth, hz in [("impact_drill", 4, 335), ("circular_saw", 10, 810)]:
        s = Sound(name)
        step = 104 / teeth
        for i in range(teeth):
            s.air(i * step, step * 1.7, 3800, 960, 1.1 - i*.052, .8, 3)
            s.tone(i * step, step * 1.6, hz * 1.55, hz, .44, .65, 2)
        s.air(0, 134, hz, hz * 1.85, .57, 12, 2, 5)
        s.save(.78)


def ranged():
    for name, pitch, tail, level in [("smg", 265, 68, .60), ("revolver", 178, 166, 1.1),
                                    ("shotgun", 119, 232, 1.32), ("rocket_launcher", 97, 293, 1.3)]:
        s = Sound(name)
        s.air(0, 32, 3660, 1100, 1.3, .45, 5)
        s.air(1, tail, 840, 160, 1.07, 2.3, 5)
        s.tone(0, tail * .71, pitch * 2.09, pitch * .52, .64, 1.0, 4)
        if name == "rocket_launcher":
            s.air(14, 242, 260, 1750, .87, 60, 2, 2.8)
        elif name == "shotgun":
            s.air(9, 150, 2150, 298, 1.0, 3, 3)
            s.knock(109, 392, .23)
        elif name == "revolver":
            s.ring(7, 112, 816, .18)
            s.knock(80, 601, .2)
        s.save(level)

    for name in ["pistol", "rubber_ball", "snowball"]:
        s = Sound(name)
        s.air(0, 82, 2050, 390, .9, 1, 4)
        if name == "pistol":
            s.tone(3, 92, 705, 230, .75, 1, 5)
            s.knock(8, 284, .45)
            s.air(9, 94, 440, 1480, .55, 12, 3)
        elif name == "rubber_ball":
            s.tone(4, 116, 293, 830, .65, 3, 4)
            s.tone(8, 105, 580, 1190, .24, 4, 5)
        else:
            s.air(2, 146, 523, 265, 1.0, 11, 3)
            for i in range(5):
                s.air(19*i, 50, 5400, 2550, .91, 2, 5, 2)
            s.ring(42, 128, 1090, .16)
        s.save(.89 if name == "pistol" else 1.0)

    s = Sound("crossbow")
    s.knock(0, 410, .7)
    for freq in [332, 665, 981]:
        s.tone(4, 134, freq*1.47, freq, .31)
    s.air(9, 120, 1800, 490, .96, 11, 3, 2)
    s.save()

    s = Sound("rivet_gun")
    s.air(0, 101, 3670, 670, 1, 1, 3)
    s.knock(2, 515, .91)
    s.knock(36, 330, .73)
    s.ring(38, 84, 1190, .26)
    s.save(.89)

    s = Sound("fetch_disc")
    s.air(0, 188, 820, 2640, 1.1, 21, 3, 3)
    for i in range(4):
        s.air(32*i, 52, 3100, 950, .7 - i*.12, 7, 2, 4)
    s.tone(20, 123, 940, 438, .12, 12, 2)
    s.save(.93)

    s = Sound("spring_bone")
    s.knock(0, 310, .88)
    for i, freq in enumerate([770, 433, 562, 320]):
        s.tone(i * 28, 103, freq, freq * .43, .55 - .1*i, 2, 3)
    s.knock(80, 188, .39)
    s.save()


def elements():
    s = Sound("laser_gun")
    s.air(0, 66, 2460, 640, .85, 1, 3)
    for freq in [1860, 1820, 910]:
        s.tone(1, 134, freq, freq * .17, .28, 2, 3.7)
    s.save(.77)

    for name in ["flamethrower", "torch"]:
        s = Sound(name)
        if name == "flamethrower":
            s.air(0, 151, 450, 1790, 1.0, 21, 2.4)
            s.air(0, 125, 1240, 240, .73, 6, 3.7)
        else:
            s.air(0, 205, 1200, 175, 1.1, 41, 2.7)
            s.knock(46, 262, .44)
        for i in range(9):
            s.air(s.rand.uniform(4, 112), 14, 3710, 730, .56, .34, 4)
        s.save(.68 if name == "flamethrower" else 1.02)

    s = Sound("frost_bell")
    s.knock(0, 530, .47)
    s.ring(1, 284, 880, .39)
    s.ring(48, 207, 1319, .20)
    s.air(15, 166, 5900, 1600, .36, 30, 3)
    s.save(.80)

    s = Sound("tesla_coil")
    for start, freq in [(0, 1040), (18, 2200), (31, 1330), (64, 710)]:
        s.air(start, 43, 4820, 890, .86, .65, 4)
        s.tone(start, 44, freq, 255, .5, 1, 4)
    s.air(0, 132, 1320, 354, .39, 8, 3, 5)
    s.save(.83)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    melee()
    ranged()
    elements()
