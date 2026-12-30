import numpy as np
from tables import look_up

def make(amps, count):
    t = np.arange(count) / 1920
    i = np.sqrt(2) * amps * np.sin(2 * np.pi * 60 * t)
    return np.rint(2048 + 400 * i).astype(int)

fault_amps = 1.46
fault_seconds = 12
line = np.concatenate([make(0.26, 960), make(fault_amps, 1920 * fault_seconds), make(0.26, 1920 * 12)])

limit = 32 * 200**2
big_limit = 32 * 680**2
waits = [1, 2, 4]

x = np.zeros(len(line), dtype=int)
state = "CLOSED"
bucket = 0
big_count = 0
tries = 0
timer = 0
events = []

for k in range(len(line)):
    now = round((k - 960) / 1920, 2)

    if state == "CLOSED" or state == "RECLOSE":
        x[k] = line[k] - 2048

    S = np.sum(x[max(0, k-31) : k+1]**2)

    if S > big_limit:
        big_count = big_count + 1
    else:
        big_count = 0

    if S > limit:
        bucket = bucket + look_up(int(S))
    else:
        bucket = 0

    trip = big_count >= 40 or bucket >= 2**24

    if state == "CLOSED":
        if trip:
            print(now, "s: TRIP, breaker opens")
            events.append([k, 1])
            state = "WAIT"
            timer = 0

    elif state == "WAIT":
        timer = timer + 1
        if timer >= 1920 * waits[tries]:
            tries = tries + 1
            print(now, "s: try", tries, "- breaker closes")
            events.append([k, 2])
            state = "RECLOSE"
            timer = 0
            bucket = 0
            big_count = 0

    elif state == "RECLOSE":
        timer = timer + 1
        if S > limit:
            timer = 0
        if trip:
            print(now, "s: TRIP, breaker opens")
            events.append([k, 1])
            timer = 0
            if tries == 3:
                print("LOCKOUT, breaker stays open")
                events.append([k, 3])
                state = "LOCKOUT"
            else:
                state = "WAIT"
        elif timer >= 1920 * 10:
            print(now, "s: healthy for 10 s, back to normal")
            events.append([k, 4])
            state = "CLOSED"
            tries = 0

print("Final state:", state)

np.savetxt("samples.txt", line, fmt="%d")
np.savetxt("events.txt", events, fmt="%d")
print("Saved", len(line), "samples and", len(events), "events")