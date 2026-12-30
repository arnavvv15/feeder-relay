# Two studies: how harmonics start the timer, and how an offset fools the instant trip.
import os
import numpy as np
import matplotlib.pyplot as plt

RATE = 1920
CPA = 400
BLUE, ORANGE, GRAY = "#257de0", "#f47230", "#666666"

def style(ax, title):
    ax.set_title(title, loc="left", fontsize=11, color="#191919")
    ax.spines[["top", "right"]].set_visible(False)
    ax.spines[["left", "bottom"]].set_color("#bbbbbb")
    ax.tick_params(colors=GRAY)

os.makedirs("docs", exist_ok=True)

# Study 1: 60 Hz plus its third harmonic, 180 Hz
t = np.arange(32) / RATE
x = np.sqrt(2) * (0.48 * np.sin(2 * np.pi * 60 * t) + 0.18 * np.sin(2 * np.pi * 180 * t))
total = np.sqrt(np.mean(x**2))
parts = np.sqrt(2) * np.abs(np.fft.rfft(x)) / 32
print(f"Total {total:.3f} A, 60 Hz part {parts[1]:.3f} A, 180 Hz part {parts[3]:.3f} A")

fig, (left, right) = plt.subplots(1, 2, figsize=(10, 3.6))
left.plot(t * 1000, x, color=BLUE, linewidth=2, marker="o", markersize=4)
style(left, "One cycle of current (A)")
left.set_xlabel("Milliseconds", color=GRAY)
names = ["60 Hz", "180 Hz", "Total"]
values = [parts[1], parts[3], total]
bars = right.bar(names, values, color=BLUE, width=0.5)
right.bar_label(bars, [f"{v:.3f} A" for v in values], label_type="center", color="white")
right.axhline(0.5, color=ORANGE, linewidth=2)
right.text(1, 0.515, "Pickup 0.500 A", color=GRAY, fontsize=9, ha="center")
style(right, "RMS current (A)")
right.set_ylim(0, 0.65)
fig.tight_layout()
fig.savefig("docs/harmonics.png", dpi=150)

# Study 2: a 1.46 A fault that starts shifted, with two decay times
LIMIT = 32 * 680**2
fig, axes = plt.subplots(2, 1, figsize=(10, 5.4), sharex=True)
t = np.arange(240) / RATE
for tau, color in [(0.050, ORANGE), (0.030, BLUE)]:
    peak = np.sqrt(2) * 1.46
    fault = peak * np.cos(2 * np.pi * 60 * t) - peak * np.exp(-t / tau)
    adc = np.rint(CPA * fault).astype(int)
    S = np.array([np.sum(adc[max(0, k - 31) : k + 1] ** 2) for k in range(len(adc))])
    run = longest = 0
    for value in S:
        run = run + 1 if value > LIMIT else 0
        longest = max(longest, run)
    print(f"Offset {tau * 1000:.0f} ms: {longest} samples in a row above the instant limit")
    label = f"{tau * 1000:.0f} ms offset: {longest} in a row"
    axes[0].plot(t * 1000, fault, color=color, linewidth=1.8, label=label)
    axes[1].plot(t * 1000, S / 1e6, color=color, linewidth=2, label=label)
axes[1].axhline(LIMIT / 1e6, color=GRAY, linewidth=1.5, linestyle="--")
axes[1].text(124, LIMIT / 1e6 + 0.8, "Instant limit", color=GRAY, fontsize=9, ha="right")
style(axes[0], "Current (A)")
style(axes[1], "S (millions). The relay trips after 40 samples in a row above the limit")
axes[1].set_xlabel("Milliseconds after the fault starts", color=GRAY)
axes[1].legend(frameon=False, loc="lower right")
fig.tight_layout()
fig.savefig("docs/offset_fault.png", dpi=150)
print("Saved docs/harmonics.png and docs/offset_fault.png")
