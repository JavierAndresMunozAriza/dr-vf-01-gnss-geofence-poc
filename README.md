# DR-VF-01 GNSS Geofence PoC

[![CI](https://github.com/JavierAndresMunozAriza/dr-vf-01-gnss-geofence-poc/actions/workflows/ci.yml/badge.svg)](https://github.com/JavierAndresMunozAriza/dr-vf-01-gnss-geofence-poc/actions/workflows/ci.yml)
[![RTOS](https://img.shields.io/badge/RTOS-Zephyr-orange.svg)](https://zephyrproject.org)
[![SDK](https://img.shields.io/badge/nRF_Connect_SDK-v3.4.1-blue.svg)](https://docs.nordicsemi.com)
[![Board](https://img.shields.io/badge/board-Thingy:91_X_(nRF9151)-lightgrey.svg)](https://www.nordicsemi.com/Products/Development-hardware/Nordic-Thingy-91-X)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)

**A Zephyr firmware that builds a virtual fence around the first GNSS fix and shows on the RGB LED how close the device is to its edge, on the Nordic Thingy:91 X. It ships with an Engineering Report of measured results, whose figures are recomputed from the evidence by a script.**

This is step 2 of [DR-VF-01](https://github.com/JavierAndresMunozAriza/Proyecto-DR-VF-01), a virtual-fencing collar for cattle. It replaces the simulated route of [dr-vf-01-geofence-alert-demo](https://github.com/JavierAndresMunozAriza/dr-vf-01-geofence-alert-demo) with the real GNSS receiver of the nRF9151, adds an explicit state machine, and was tested outdoors.

## Highlights

- **Real GNSS.** The first fix with 50 m accuracy or better creates a 60 m square fence around it; every later fix is checked against it.
- **Explicit state machine** (searching, monitoring, fix lost, fault, demo) as a pure function, with all 25 combinations of state and event tested on the host.
- **Fail-safe alert.** A lost signal blinks magenta, so it is never mistaken for "outside the fence" (blinking red).
- **Demo mode.** Button 1 plays a simulated walk, so the alert can be shown indoors without GNSS signal.
- **Measured, not claimed.** An Engineering Report in English and Spanish with acceptance criteria, method, results, a compliance matrix and its limitations. A script recomputes its 125 checks from the raw evidence, and continuous integration runs it on every push.

## Results

Measured on the Thingy:91 X (nRF9151). Source: the [Engineering Report](docs/engineering-report/DR-VF-01_Engineering_Report_PoC_en.pdf) and its evidence.

| Item | Result |
| :--- | :--- |
| `geofence_check()` time | 350 µs with 4 vertices, 15.4 ms with 256, 61.4 ms with 1024; linear, so the 50 ms target (RF-02) is reached near 830 vertices |
| Host tests of the engine | 3,067 checks plus 3,795,130 randomized cases, 0 failures; also clean under ASan and UBSan |
| Distance accuracy | Worst error 0.021 % against the documented 0.2 % limit |
| Time to first fix, cold start | 54, 90 and 136 s (manual stopwatch, partial sky) |
| Position scatter, partial sky | CEP50 between 3.5 and 7.4 m against the 2.5 m target: **not met** in these conditions |
| Open-sky walk | Reported accuracy of 2.0 to 2.6 m over 79 fixes. It is the receiver's own estimate, not an error measured against a reference |
| Firmware footprint | 94,268 B flash (11.6 %) and 19,776 B RAM (9.4 %), measured at the commit of the report |

The report states what was not met and why. These numbers describe this board, not the final PCB of the collar, which uses another MCU, receiver and antenna.

## How it works

```mermaid
stateDiagram-v2
    [*] --> SEARCHING
    SEARCHING --> MONITORING: first accurate fix creates the fence
    MONITORING --> FIX_LOST: no fix for 10 s
    FIX_LOST --> MONITORING: a fix arrives
    SEARCHING --> FAULT: GNSS failed
    MONITORING --> FAULT: GNSS failed
    FIX_LOST --> FAULT: GNSS failed
    SEARCHING --> DEMO: button
    MONITORING --> DEMO: button
    FIX_LOST --> DEMO: button
    FAULT --> DEMO: button
    DEMO --> SEARCHING: button
```

| Situation | LED |
| :--- | :--- |
| Searching, no fix yet | Blinking blue |
| Fixes arrive but are less accurate than 50 m | Blinking cyan |
| Inside, 20 m or more from the edge | Steady green, shifting toward red as the edge gets closer |
| Outside the fence | Blinking red |
| Fix lost | Blinking magenta |

The pure-C modules (geofence engine, alert colors, state machine, fence, demo route) are tested on a PC; the GNSS, LED, button and timing adapters are the only hardware-bound code. Full detail, build variants and limits: [`docs/DESIGN.md`](docs/DESIGN.md).

## Quick start

Host tests need only `gcc`, `make` and `python3`:

```bash
git clone https://github.com/JavierAndresMunozAriza/dr-vf-01-gnss-geofence-poc.git
cd dr-vf-01-gnss-geofence-poc
make test            # unit tests of every pure-C module
make stress          # about 3.8 million randomized cases
make sanitize        # engine tests under AddressSanitizer and UBSan
make report-check    # recompute every figure of the Engineering Report from its evidence
```

Build and flash from an [nRF Connect SDK v3.4.1](https://docs.nordicsemi.com) shell (for example `nrfutil sdk-manager toolchain launch --ncs-version v3.4.1 --shell`). The path of the repository must not contain spaces.

```bash
./build.sh            # build
./build.sh flash      # flash over USB-C (MCUboot)
./build.sh bench      # build that times geofence_check() on 4 to 1024 vertices
./build.sh cold       # build that deletes the stored GNSS data at every boot
```

The log is on the board's serial port (115200 baud, for example `/dev/ttyACM0`). The GNSS needs open sky and a few minutes for a first fix. On Linux the flashing tool may need a udev rule for Nordic's vendor ID, otherwise it fails with "The device has no langid": `SUBSYSTEM=="usb", ATTR{idVendor}=="1915", MODE="0666"`.

## Verification of this snapshot

| Check | Result |
| :--- | :--- |
| Unit tests (`make test`) | All modules pass: color mapping, state machine (25 transitions), benchmark polygons, demo route, square fence, geofence engine (14 tests, 3,067 checks) |
| Randomized and sanitizer tests | 3,795,130 cases, 0 failures, in `make stress` and under `make sanitize` |
| Report figures (`make report-check`) | 125 checks, 0 failed |
| Engineering Report from its sources | Builds in English (21 pages) and Spanish (22 pages) |
| Build, nRF Connect SDK v3.4.1 | The three builds succeed. Application flash and RAM: normal 94,268 B and 19,776 B; benchmark 95,692 B; cold start 94,472 B |

The report measured the firmware of commit `0b19c71` of the original repository. This repository starts from a later snapshot that adds the benchmark and the cold-start build, and its builds reproduce the footprint of the report byte for byte (94,268 B flash and 19,776 B RAM for the normal build, 95,692 B for the benchmark, 94,472 B for the cold start).

## Repository layout

```
src/main.c           Main loop: GNSS fixes, state machine, LED, demo
src/geofence/        Pure-C engine and its host tests
src/app/             State machine (pure function) and its tests
src/fence/           Square fence around a point
src/alert/           Distance to color mapping
src/demo/            Simulated walk of the demo mode
src/bench/           Benchmark of geofence_check() on regular polygons
src/gnss/            nRF9151 backend of the GNSS adapter
src/led, button, timing/   Hardware adapters
include/             Public headers
docs/                Design notes and the compiled Engineering Report (PDF)
report/              LaTeX sources of the report and its evidence
.github/workflows/   Continuous integration
```

## Related

- [DR-VF-01](https://github.com/JavierAndresMunozAriza/Proyecto-DR-VF-01): the whole project (custom ESP32-S3 PCB, requirements, reports).
- [dr-vf-01-geofence-alert-demo](https://github.com/JavierAndresMunozAriza/dr-vf-01-geofence-alert-demo): step 1, the simulated route.

## License

MIT, see [LICENSE](./LICENSE). Author: [Javier Andres Muñoz Ariza](https://github.com/JavierAndresMunozAriza), Electronic Engineering, Universidad Nacional de Colombia.
