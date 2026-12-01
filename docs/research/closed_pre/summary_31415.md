# Natural History research run: seed 31415

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: legacy (3 scalar genes); config hash d8e4b82f32f41edd; revision e5a0929921 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 957.4 s; generation 1790 ms; final living 4003; archive records 20742
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 155 | 136 | 150 | 165 | 183 | 228 | 280 | 336 | 434 | 486 |
| zebra | 90 | 91 | 73 | 85 | 68 | 70 | 62 | 59 | 57 | 51 | 49 |
| wildebeest | 120 | 87 | 70 | 54 | 49 | 32 | 37 | 33 | 34 | 36 | 33 |
| buffalo | 50 | 66 | 56 | 68 | 64 | 55 | 51 | 43 | 46 | 46 | 39 |
| warthog | 50 | 65 | 43 | 27 | 27 | 27 | 24 | 22 | 27 | 34 | 48 |
| oryx | 34 | 41 | 33 | 33 | 25 | 26 | 28 | 30 | 33 | 30 | 36 |
| ibex | 34 | 54 | 68 | 85 | 117 | 145 | 205 | 265 | 338 | 461 | 567 |
| hippo | 30 | 38 | 38 | 36 | 41 | 38 | 37 | 38 | 41 | 35 | 35 |
| elephant | 24 | 24 | 32 | 31 | 31 | 27 | 32 | 34 | 33 | 35 | 34 |
| giraffe | 30 | 30 | 39 | 37 | 46 | 45 | 43 | 47 | 50 | 46 | 44 |
| baboon | 44 | 23 | 23 | 18 | 14 | 13 | 10 | 7 | 8 | 7 | 8 |
| colobus | 44 | 60 | 55 | 63 | 71 | 78 | 86 | 90 | 109 | 108 | 129 |
| ostrich | 24 | 51 | 72 | 95 | 109 | 128 | 166 | 261 | 380 | 576 | 676 |
| lion | 18 | 32 | 27 | 23 | 16 | 10 | 10 | 7 | 3 | 2 | 2 |
| leopard | 12 | 6 | 4 | 2 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 9 | 6 | 3 | 2 | 1 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 34 | 35 | 33 | 23 | 17 | 14 | 9 | 8 | 7 | 5 |
| wilddog | 16 | 15 | 18 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 17 | 16 | 6 | 4 | 1 | 1 | 0 | 0 | 0 | 0 |
| croc | 32 | 38 | 34 | 34 | 34 | 34 | 26 | 23 | 18 | 14 | 12 |
| monitor | 16 | 10 | 3 | 3 | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1800 | 2060 | 2821 | 2892 | 2881 | 2731 | 2512 | 2163 | 1700 | 1396 |
| catfish | 50 | 44 | 42 | 47 | 50 | 58 | 85 | 120 | 171 | 236 | 258 |
| turtle | 30 | 20 | 16 | 12 | 7 | 6 | 6 | 6 | 6 | 5 | 4 |
| frog | 90 | 24 | 20 | 11 | 7 | 4 | 0 | 0 | 0 | 0 | 0 |
| heron | 30 | 2 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 20 | 20 | 26 | 25 | 26 | 25 | 28 | 29 | 26 | 24 |
| flamingo | 50 | 62 | 46 | 62 | 57 | 63 | 69 | 64 | 86 | 89 | 94 |
| vulture | 22 | 24 | 20 | 24 | 28 | 23 | 24 | 22 | 23 | 26 | 24 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 6: 205 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 5: 128 vs 24 founders)
- fish above 4x founders for 2 consecutive years (year 2: 2060 vs 300 founders)
- catfish above 4x founders for 2 consecutive years (year 10: 258 vs 50 founders)
- heron below 10% of founders by year 1 (2 of 30)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 434 | 486 | 104 | 52 | 0 | 0 | 0.576 | 314.0 | old 41, predation 5, disease 5 | plants 93%, milk 7% |
| zebra | 51 | 49 | 8 | 10 | 0 | 0 | 0.397 | 398.0 | old 5, thirst 3, predation 2 | plants 91%, milk 9% |
| wildebeest | 36 | 33 | 0 | 3 | 0 | 0 | 0.0 | 378.0 | old 2, predation 1 | plants 100% |
| buffalo | 46 | 39 | 6 | 13 | 0 | 0 | 0.323 | 422.849975585938 | old 5, thirst 4, starvation 3 | plants 92%, milk 8% |
| warthog | 34 | 48 | 21 | 7 | 0 | 0 | 1.44 | 17.75 | thirst 4, old 3 | plants 86%, milk 14% |
| oryx | 30 | 36 | 9 | 3 | 0 | 0 | 0.74 | 548.0 | old 3 | plants 90%, milk 10% |
| ibex | 461 | 567 | 131 | 25 | 0 | 0 | 0.801 | 422.0 | old 20, predation 3, thirst 1 | plants 89%, milk 12% |
| hippo | 35 | 35 | 4 | 4 | 0 | 0 | 0.302 | 912.861083984375 | predation 2, old 2 | plants 92%, milk 8% |
| elephant | 35 | 34 | 3 | 4 | 0 | 0 | 0.279 | 1198.94384765625 | old 4 | plants 90%, milk 10% |
| giraffe | 46 | 44 | 1 | 3 | 0 | 0 | 0.082 | 651.017333984375 | old 3 | plants 99%, milk 1% |
| baboon | 7 | 8 | 3 | 2 | 0 | 0 | 0.8 | 451.0 | thirst 1, old 1 | plants 61%, milk 18%, elephant 16% |
| colobus | 108 | 129 | 25 | 4 | 0 | 0 | 0.622 | 644.17041015625 | old 3, disease 1 | plants 90%, milk 10% |
| ostrich | 576 | 676 | 113 | 13 | 0 | 0 | 0.694 | 53.7000122070312 | thirst 5, predation 3, disease 3 | plants 90%, milk 10% |
| lion | 2 | 2 | 0 | 0 | 0 | 0 | 0.0 | - |  | hippo 48%, zebra 35%, oryx 9% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 7 | 5 | 0 | 2 | 0 | 0 | 0.0 | 449.0 | starvation 1, old 1 | zebra 26%, ibex 14%, hyena 14% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| croc | 14 | 12 | 0 | 2 | 0 | 0 | 0.0 | 1284.07977294922 | starvation 2 | fish 68%, gazelle 14%, ibex 9% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1700 | 1396 | 506 | 810 | 0 | 0 | 0.942 | 98.8250122070312 | predation 439, old 239, starvation 110 | aquatic 100% |
| catfish | 236 | 258 | 53 | 31 | 0 | 0 | 0.532 | 246.0 | old 15, starvation 13, predation 2 | aquatic 98%, fish 2% |
| turtle | 5 | 4 | 0 | 1 | 0 | 0 | 0.0 | 1279.36840820312 | predation 1 | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 26 | 24 | 3 | 5 | 0 | 0 | 0.434 | 554.0 | old 5 | fish 51%, gazelle 26%, croc 5% |
| flamingo | 89 | 94 | 6 | 1 | 0 | 0 | 0.132 | 1025.18530273438 | old 1 | filter 96%, milk 5% |
| vulture | 26 | 24 | 4 | 6 | 0 | 0 | 0.4 | 763.788421630859 | starvation 3, old 3 | gazelle 34%, ostrich 13%, milk 12% |

