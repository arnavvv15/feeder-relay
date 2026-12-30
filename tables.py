def step(A):
    M = (A / 256) ** 0.5
    t = 0.1 * 0.14 / (M**0.02 - 1)
    return round(2**24 / (1920 * t))

fine = []
for a in range(256):
    fine.append(step(256 + a + 0.5))

coarse = []
for a in range(256):
    if a < 32:
        coarse.append(0)
    else:
        coarse.append(step(16 * a + 8))

def look_up(S):
    A = (S * 13422) >> 26
    if A < 512:
        return fine[A - 256]
    return coarse[min(A >> 4, 255)]

for amps in [0.6, 0.8, 1.46, 2.0]:
    S = round(32 * (amps * 400)**2)
    add = look_up(S)
    print(amps, "A: add", add, "- full in", round(2**24 / add / 1920, 2), "s")