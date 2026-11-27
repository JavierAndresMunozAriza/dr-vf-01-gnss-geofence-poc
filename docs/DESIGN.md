# Design notes

## Structure

The application logic never touches hardware directly. Four adapters isolate the board and the RTOS, so the decisions (geofence, alert colors, the state machine, the demo route) are pure C that builds and is tested on a PC.

```mermaid
flowchart LR
    M[main.c<br/>loop every 250 ms] --> F[app_fsm.c<br/>state machine]
    M --> G[geofence.c<br/>engine]
    M --> S[fence_square.c<br/>fence around the first fix]
    M --> A[alert_color.c<br/>distance to color]
    M --> D[demo_route.c<br/>simulated walk]
    M --> X[geofence_bench.c<br/>timing benchmark]
    M --> N[gnss.h adapter]
    M --> L[rgb_led.c]
    M --> B[button.c]
    M --> T[timing.c]
    N --> R[(nRF9151 modem GNSS<br/>gnss_nrf91.c)]
    L --> P[(PWM LED)]
    B --> I[(Button 1, sw0)]
    T --> K[(Zephyr kernel)]
```

Pure C, host-tested: `geofence`, `alert_color`, `app_fsm`, `fence_square`, `demo_route`, `bench_polygon`. Hardware-bound, checked on the board: `gnss_nrf91`, `rgb_led`, `button`, `timing`, `main`.

The GNSS adapter has a POSIX-style interface (`gnss_open`, `gnss_read`, `gnss_write`, `gnss_ioctl`, `gnss_test`, `gnss_close`). The Thingy backend reads the receiver that runs inside the modem firmware through the `nrf_modem` library; a different board only has to provide another backend.

## State machine

The transition function is pure (`app_fsm_next`), so its 25 combinations of state and event are tested on the host.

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

## The fence and the alert

- The first fix with a reported accuracy of 50 m or better defines the fence: a square of 60 m (30 m from the center to each side) centered on that position. Less accurate fixes are ignored.
- Every later fix is checked with `geofence_check()` and the distance to the nearest edge drives the LED.

| Situation | LED |
| :--- | :--- |
| Searching, no fix yet | Blinking blue |
| Fixes arrive but are less accurate than 50 m | Blinking cyan (the hint stays for 3 s) |
| Inside, 20 m or more from the edge | Steady green |
| Inside, closer than 20 m | Steady, shifting linearly from green toward red |
| Outside the fence | Blinking red |
| Fix lost (no fix for 10 s) | Blinking magenta, chosen so it is not mistaken for "outside" |
| GNSS failed | Blinking red (fail-safe) |
| Demo mode | A simulated walk with the same colors, started with Button 1, so the alert can be shown indoors |

## Build variants

| Variant | Kconfig option | Purpose |
| :--- | :--- | :--- |
| Normal | none | The proof of concept |
| `bench` | `DRVF_GEOFENCE_BENCHMARK` | Times `geofence_check()` on polygons of 4 to 1024 vertices, in batches of calls |
| `cold` | `DRVF_GNSS_COLD_START` | Deletes the stored GNSS data at every boot, to measure the time to first fix from a cold start |

## Timing

The kernel cycle counter runs at 32,768 Hz on this board (30.5 µs per tick), so one call to `geofence_check()` can only be read as a multiple of that. The benchmark times batches of calls and divides. The result is linear in the number of vertices, so the 50 ms target of requirement RF-02 is reached near 830 vertices (see the report).

## Limits

- The engine uses `double` and allocates its vertex array on the heap. A fixed-point, allocation-free version is not implemented.
- Polygons that cross longitude ±180° are not supported, and the distance is no longer accurate beyond 85° of latitude (`fence_square_vertices` refuses such a center).
- The boolean point-in-polygon functions cannot tell "outside" from "invalid input"; the application uses `geofence_check()`, which reports errors separately.
- A point exactly on the boundary follows a half-open rule; do not rely on its result.
- The loop wakes every 250 ms. A real collar sleeps and wakes on an interrupt; this proof of concept skips that on purpose.
- Only the GNSS of the nRF9151 is implemented. LoRa, the IMU and deep sleep are designs of the final board, not code.
