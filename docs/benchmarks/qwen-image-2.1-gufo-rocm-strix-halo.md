# Qwen Image 2.1 benchmark: Gufo/ROCm on Strix Halo

Measured on `bosgamem5` (AMD Strix Halo, Gufo/ROCm, 120 GiB GTT limit) on 2026-12-12. Qwen4-35B-A3B remained
loaded. Each resolution was tested once with 40 generation steps and guidance scale 1. These results are for
the former Gufo deployment, not Qwen Image 2.1 Turbo on sd.cpp.

| Resolution | Backend HTTP time | Denoising | Result   |
| ---------- | ----------------: | --------: | -------- |
| 512×512    |          28.984 s |  19.356 s | HTTP 200 |
| 1024×1024  |         106.729 s | 105.664 s | HTTP 200 |
| 2048×2048  |         848.404 s | 844.200 s | HTTP 200 |

Backend times are from Gufo's HTTP completion logs. The 2048×2048 request took 849.168 s end to end from the client
(14 min 9 s) and returned a verified 2048×2048 PNG. Qwen4 was `ready` before and after the request.
