# Draws docs/results.png from samples.txt, events.txt and the lookup tables.
import os
import numpy as np
import matplotlib.pyplot as plt
from tables import look_up

RATE = 1920          # samples per second
FAULT_START = 960    # sample where the fault begins
LIMIT = 1280000      # pickup limit for S
FULL = 2**24         # the bucket trips when it reaches this

x = np.loadtxt("samples.txt", dtype=int) - 2048
events = np.loadtxt("events.txt", dtype=int)
time = (np.arange(len(x)) - FAULT_START) / RATE

# While the breaker is open, the relay sees zero current
open_times = []
opened = None
for k, code in events:
    if code == 1:
        opened = k
    if code == 2:
        x[opened + 1 : k + 1] = 0
        open_times.append([time[opened], time[k]])
        opened = None
if opened is not None:
    x[opened + 1 :] = 0
    open_times.append([time[opened], time[-1]])

# Rebuild the trip timer the same way relay.py does
bucket = 0
timer = np.zeros(len(x))
for k in range(len(x)):
    S = int(np.sum(x[max(0, k - 31) : k + 1] ** 2))
    bucket = bucket + look_up(S) if S > LIMIT else 0
    timer[k] = min(100, 100 * bucket / FULL)

fig, (top, bottom) = plt.subplots(2, 1, figsize=(10, 5.6), sharex=True)
for ax in (top, bottom):
    for a, b in open_times:
        ax.axvspan(a, b, color="#efefef", linewidth=0)
    ax.spines[["top", "right"]].set_visible(False)
    ax.spines[["left", "bottom"]].set_color("#bbbbbb")
    ax.tick_params(colors="#666666")

top.plot(time, x / 400, color="#257de0", linewidth=0.8)
top.set_title("Current seen by the relay (A)", loc="left", fontsize=11, color="#191919")
top.set_ylim(-2.6, 3.4)
for a, b in open_times[:-1]:
    top.text((a + b) / 2, 2.6, f"open {b - a:.0f} s", ha="center", fontsize=9, color="#666666")
top.text(10.35, 2.6, "lockout", ha="center", fontsize=9, color="#666666")

bottom.plot(time, timer, color="#257de0", linewidth=2)
bottom.set_title("Trip timer (% full, trips at 100)", loc="left", fontsize=11, color="#191919")
bottom.set_ylim(0, 128)
bottom.set_yticks([0, 50, 100])
for k in events[events[:, 1] == 1][:, 0]:
    bottom.text(time[k], 108, f"{time[k]:.2f} s", ha="center", fontsize=9, color="#191919")
bottom.set_xlabel("Seconds after the fault starts (gray = breaker open)", color="#666666")
bottom.set_xlim(-0.5, 11)

fig.tight_layout()
os.makedirs("docs", exist_ok=True)
fig.savefig("docs/results.png", dpi=150)
print("Saved docs/results.png")
