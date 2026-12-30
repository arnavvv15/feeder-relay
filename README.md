# Feeder Protection Relay in VHDL

A feeder is a power line that supplies customers. A protection relay watches its current, detects faults and opens a breaker. Many faults are brief, such as a branch touching a line, so the relay then tries closing the breaker again.

This project builds that logic twice: first as a Python model, then in VHDL for a Zynq-7000 FPGA (Zybo Z7). The model's event list is the answer key, and the VHDL matches it sample for sample.

**Status:** complete in simulation. The VHDL matches the Python model on all 12 test cases, and the design meets timing at 100 MHz after implementation in Vivado. Nothing has run on a physical FPGA yet.

![Python model response to a permanent 1.46 A fault](docs/results.png)

*Python model with a generated 1.46 A fault. The relay trips, recloses after 1, 2 and 4 seconds, then locks out on the fourth trip.*

![Vivado waveform of the full VHDL relay](docs/relay_wave.png)

*The VHDL relay in Vivado with the same samples. `sample` is the current, `bucket` is the trip timer, and `state` is the recloser. When the relay opens the breaker, the testbench sends zero current. Simulation time is compressed: one second of samples takes 384 µs.*

## How it works

```mermaid
flowchart LR
    A[Current samples] --> B[Offset removal]
    B --> C[Sum of squares]
    C --> D[Instant trip]
    C --> E[Inverse-time trip]
    D --> F[Recloser]
    E --> F
    F --> G[Event FIFO]
    F --> H[Breaker]
```

| Block | What it does | VHDL |
|---|---|---|
| Offset removal | Subtracts 2048 so the samples swing above and below zero | Tested |
| Sum of squares | Adds the squares of the last 32 samples, one 60 Hz cycle, using a running total | Tested |
| Instant trip | Trips when the current stays above 1.7 A for 40 samples in a row | Tested |
| Inverse-time trip | Trips faster for larger faults, following the IEC standard inverse curve | Tested |
| Recloser | Recloses after 1, 2 and 4 seconds, then locks out on the fourth trip | Tested |
| Event FIFO | Stores each event with its sample number | Tested |

### Design choices

- **No square root.** RMS current normally needs one. The relay compares the sum of squares with a squared limit instead, which gives the same decision.
- **No divider.** The trip curve is stored in two 256-entry lookup tables. A fine table covers the steep part of the curve just above pickup.
- **Samples, not clock cycles.** Every timer counts samples at 1920 Hz, so simulation doesn't have to wait in real time.

## Python model results

Trip times are counted from the start of the fault, without noise.

| Current | IEC curve | Model | Action |
|---|---|---|---|
| 0.26 A | No trip | No trip | Normal load |
| 0.80 A | 1.48 s | 1.51 s | Inverse-time trip |
| 1.46 A | 0.65 s | 0.65 s | Inverse-time trip |
| 2.00 A | Not used | 0.03 s | Instant trip |

Settings: pickup 0.5 A, time multiplier 0.1, instant limit 1.7 A.

## VHDL against the Python model

The closed-loop testbench `tb_feeder_relay` plays all 47,040 samples into the VHDL and compares each logged event with `events.txt`. Every event happens on the same sample.

| Event | Python | VHDL | Seconds after the fault |
|---|---|---|---|
| Trip 1 | 2213 | 2213 | 0.65 |
| Breaker closes, try 1 | 4133 | 4133 | 1.65 |
| Trip 2 | 5384 | 5384 | 2.30 |
| Breaker closes, try 2 | 9224 | 9224 | 4.30 |
| Trip 3 | 10478 | 10478 | 4.96 |
| Breaker closes, try 3 | 18158 | 18158 | 8.96 |
| Trip 4 | 19413 | 19413 | 9.61 |
| Lockout | 19413 | 19413 | 9.61 |

### Twelve test cases

`make_tests.py` generates each signal and its answer key. `tb_all_cases` plays all 12 into the VHDL and compares every event. All 39 events match on the same sample.

| Case | Signal | Events | Result |
|---|---|---|---|
| 1 | Normal load for 10 s | 0 | No trip |
| 2 | Sum of squares exactly at pickup | 0 | No trip |
| 3 | One bad sample at full scale | 0 | No trip |
| 4 | 0.80 A fault that stays | 8 | Four trips, then lockout |
| 5 | 1.46 A fault that stays | 8 | Four trips, then lockout |
| 6 | 2.00 A fault that stays | 8 | Four instant trips, then lockout |
| 7 | 1.46 A fault with noise | 8 | Four trips, then lockout |
| 8 | 1.46 A fault that clears, with noise | 3 | One trip, one reclose, back to normal after 10 s |
| 9 | 1.46 A fault, 30 ms decaying offset | 1 | Inverse-time trip at 0.64 s |
| 10 | 1.46 A fault, 50 ms decaying offset | 2 | Instant trip by mistake (see below) |
| 11 | 0.48 A at 60 Hz plus 0.18 A at 180 Hz | 1 | Inverse-time trip at 27.2 s |
| 12 | 0.48 A at 60 Hz alone | 0 | No trip |

## Known limit: transient overreach

A real fault current often starts shifted to one side and settles over a few cycles. That offset makes the RMS value too high for a short time. The instant trip needs 40 samples in a row above its limit. With a 30 ms offset, a 1.46 A fault stays above it for 39 samples, so it does not trip, but only by one sample. With a 50 ms offset it stays above for 72 samples, and the instant trip operates on a fault that should have been left to the inverse-time trip.

![Offset study](docs/offset_fault.png)

Possible fixes are a higher instant limit, a longer delay, or a filter that removes the offset. Each one trades some speed or sensitivity.

## Harmonic study

Some loads distort the current by adding multiples of 60 Hz. The relay measures true RMS, which includes them. Here the 60 Hz part is 0.480 A, below the 0.500 A pickup, but adding 0.180 A at 180 Hz brings the total to 0.513 A, so the timer starts. Cases 11 and 12 confirm this in the VHDL. The FFT runs in Python only and does not control the relay.

![Harmonic study](docs/harmonics.png)

## FPGA results

Implemented in Vivado 2025.2 for the Zynq-7000 `xc7z010clg400-1` (Zybo Z7-10).

| Result | Value |
|---|---|
| Clock | 100 MHz |
| Worst setup slack | +0.297 ns |
| Failing paths | 0 of 2,286 |
| LUTs | 624 (3.5%) |
| Flip-flops | 1,008 (2.9%) |
| DSPs | 1 |
| Block RAM tiles | 1 |

![Vivado timing summary](docs/timing_summary.png)

The slowest path is the constant multiplication in the inverse-time trip, which goes from the sum of squares to the trip table in one clock. Splitting it over two clocks would leave more slack. Input and output pin timing is not constrained, because the design has not been connected to a board.

## VHDL tests

Each block has its own self-checking testbench.

| Testbench | What it checks | Result |
|---|---|---|
| `tb_offset_removal` | Five values, including the smallest and largest 12-bit inputs | Pass |
| `tb_sum_of_squares` | All 47,040 samples against a direct 32-sample sum | Pass |
| `tb_instant_trip` | A 2.0 A fault trips on its 63rd sample, a 1.46 A fault does not trip, and neither S exactly at the limit nor 39 samples above it is enough | Pass |
| `tb_inverse_trip` | `samples.txt` trips on sample 2213, the same as the Python model. 0.8 A and 0.625 A faults take 2,900 and 6,017 samples, and a break in the fault resets the timer | Pass |
| `tb_recloser` | A permanent fault locks out on the fourth trip, a fault that clears returns to normal, and "healthy" means samples in a row. Uses shortened waits | Pass |
| `tb_event_fifo` | Events come out in order, 20 events into 16 slots keeps the oldest and sets the overflow flag, and reading while writing is safe | Pass |

![Vivado waveform of the instant trip test](docs/instant_trip_wave.png)

*Instant trip test in Vivado. `s` is the sum of squares. The 2.0 A fault trips at 15.3 µs and is then cleared. The 1.46 A fault from 17 to 29 µs does not trip. The last trip, at the right edge, is the 40th sample in a row just above the limit.*

![Vivado waveform of the inverse-time trip test](docs/inverse_trip_wave.png)

*Inverse-time trip test in Vivado. `bucket` is the trip timer, which trips when full. The first ramp is the 1.46 A fault and the slowest is 0.625 A. The fourth ramp is a 0.8 A fault that stops just before the timer fills, so it does not trip.*

## Files

| Path | Contents |
|---|---|
| `relay.py` | Python model of the full relay |
| `tables.py` | Lookup tables for the trip curve |
| `write_tables.py` | Writes the same tables as a VHDL package |
| `relay_tables.vhd` | The generated VHDL package |
| `plot_results.py` | Draws the results plot |
| `make_tests.py` | Makes the 12 test signals and their answer keys |
| `signal_study.py` | Harmonic and offset studies |
| `tests` | Samples and expected events for each case |
| `samples.txt` | Generated 12-bit current samples, one per line |
| `events.txt` | Expected events: sample number, then code |
| `Relay/Relay.xpr` | Vivado project |
| `Relay/Relay.srcs/sources_1/new` | VHDL design files |
| `Relay/Relay.srcs/sim_1/new` | VHDL testbenches |
| `Relay/Relay.srcs/constrs_1/new` | 100 MHz clock constraint |

Event codes: 1 = trip, 2 = breaker closes, 3 = lockout, 4 = healthy for 10 s.

## How to run it

**Python model** (needs NumPy and Matplotlib):

```
py relay.py
py plot_results.py
py make_tests.py
py signal_study.py
```

**VHDL** (Vivado 2025.2):

1. Open `Relay/Relay.xpr`.
2. In `tb_sum_of_squares.vhd`, `tb_inverse_trip.vhd`, `tb_feeder_relay.vhd` and `tb_all_cases.vhd`, change the file paths to match your computer.
3. Under Simulation Sources, right-click a testbench and choose **Set as Top**.
4. Click **Run Simulation**, then **Run Behavioral Simulation**.
5. Type `run all` in the Tcl Console to finish the longer tests.

On Windows 11, Smart App Control can block the simulator that Vivado builds. If the simulate step fails with an empty log, check that first.

## Current limits

- The fault currents are generated in Python, not recorded from a real circuit.
- A long decaying offset can cause an instant trip by mistake, as described above.
- Lockout is cleared only by a full reset. There is no separate operator reset input.
- Input and output pin timing has not been constrained.

## Next step

Build a 12 V model circuit, record real fault currents, and play them through the same VHDL.

---

Arnav Suri, Electrical Engineering, University of Alberta
