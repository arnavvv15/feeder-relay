# Makes harder test signals, and the answer key for each one, in the tests folder.
import os
import numpy as np
from tables import look_up

RATE = 1920
MID = 2048
CPA = 400            # counts per amp

def sine(amps, seconds, hertz=60, angle=0):
    t = np.arange(round(seconds * RATE)) / RATE
    return np.sqrt(2) * amps * np.sin(2 * np.pi * hertz * t + angle)

def offset_fault(amps, seconds, tau):
    # A fault that starts at the peak, plus an offset that dies away
    t = np.arange(round(seconds * RATE)) / RATE
    peak = np.sqrt(2) * amps
    return peak * np.cos(2 * np.pi * 60 * t) - peak * np.exp(-t / tau)

def to_adc(current, noise=0, seed=0):
    counts = MID + CPA * current
    counts = counts + np.random.default_rng(seed).normal(0, 1, len(current)) * noise
    return np.clip(np.rint(counts), 0, 4095).astype(int)

def run_relay(line):
    # The same rules as relay.py, but it returns the events
    limit = 32 * 200**2
    big_limit = 32 * 680**2
    waits = [1, 2, 4]
    x = np.zeros(len(line), dtype=int)
    state = "CLOSED"
    bucket = big_count = tries = timer = 0
    events = []
    for k in range(len(line)):
        if state == "CLOSED" or state == "RECLOSE":
            x[k] = line[k] - MID
        S = np.sum(x[max(0, k - 31) : k + 1] ** 2)
        big_count = big_count + 1 if S > big_limit else 0
        bucket = bucket + look_up(int(S)) if S > limit else 0
        trip = big_count >= 40 or bucket >= 2**24

        if state == "CLOSED":
            if trip:
                events.append([k, 1])
                state = "WAIT"
                timer = 0
        elif state == "WAIT":
            timer = timer + 1
            if timer >= RATE * waits[tries]:
                tries = tries + 1
                events.append([k, 2])
                state = "RECLOSE"
                timer = bucket = big_count = 0
        elif state == "RECLOSE":
            timer = 0 if S > limit else timer + 1
            if trip:
                events.append([k, 1])
                timer = 0
                if tries == 3:
                    events.append([k, 3])
                    state = "LOCKOUT"
                else:
                    state = "WAIT"
            elif timer >= RATE * 10:
                events.append([k, 4])
                state = "CLOSED"
                tries = 0
    return events

load = sine(0.26, 0.5)

bad_sample = to_adc(sine(0.26, 3))
bad_sample[2000] = 4095

cases = [
    ("normal load, 10 s", to_adc(sine(0.26, 10))),
    ("exactly at pickup", np.tile([2248, 1848], RATE * 2)),
    ("one bad sample", bad_sample),
    ("small fault, 0.80 A", to_adc(np.concatenate([load, sine(0.80, 15)]))),
    ("medium fault, 1.46 A", to_adc(np.concatenate([load, sine(1.46, 10)]))),
    ("large fault, 2.00 A", to_adc(np.concatenate([load, sine(2.00, 8)]))),
    ("medium fault with noise", to_adc(np.concatenate([load, sine(1.46, 10)]), noise=3, seed=1)),
    ("fault that clears", to_adc(np.concatenate([load, sine(1.46, 1), sine(0.26, 12)]), noise=3, seed=2)),
    ("offset, 30 ms", to_adc(np.concatenate([load, offset_fault(1.46, 1.2, 0.030)]))),
    ("offset, 50 ms", to_adc(np.concatenate([load, offset_fault(1.46, 1.2, 0.050)]))),
    ("60 Hz plus 180 Hz", to_adc(sine(0.48, 28) + sine(0.18, 28, hertz=180))),
    ("60 Hz part alone", to_adc(sine(0.48, 28))),
]

os.makedirs("tests", exist_ok=True)
for number, (name, line) in enumerate(cases, start=1):
    events = run_relay(line)
    np.savetxt(f"tests/case{number}_samples.txt", line, fmt="%d")
    with open(f"tests/case{number}_events.txt", "w") as f:
        for k, code in events:
            f.write(f"{k} {code}\n")
    print(f"{number:2}  {name:26} {len(line):6} samples  events: {events}")
