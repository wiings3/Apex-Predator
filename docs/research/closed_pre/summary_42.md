# Natural History research run: seed 42

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: legacy (3 scalar genes); config hash d8e4b82f32f41edd; revision e5a0929921 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 882.0 s; generation 1311 ms; final living 4001; archive records 14032
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 204 | 198 | 220 | 267 | 326 | 410 | 536 | 693 | 880 | 984 |
| zebra | 90 | 103 | 85 | 88 | 75 | 64 | 56 | 55 | 55 | 46 | 34 |
| wildebeest | 120 | 97 | 104 | 84 | 70 | 61 | 67 | 65 | 71 | 66 | 56 |
| buffalo | 50 | 67 | 61 | 66 | 54 | 53 | 48 | 42 | 45 | 36 | 27 |
| warthog | 50 | 51 | 48 | 63 | 64 | 77 | 93 | 113 | 145 | 179 | 220 |
| oryx | 34 | 43 | 36 | 44 | 48 | 44 | 47 | 45 | 54 | 52 | 58 |
| ibex | 34 | 54 | 62 | 67 | 83 | 85 | 125 | 134 | 192 | 253 | 315 |
| hippo | 30 | 41 | 41 | 41 | 49 | 47 | 46 | 50 | 52 | 53 | 53 |
| elephant | 24 | 24 | 32 | 30 | 27 | 26 | 29 | 23 | 20 | 20 | 19 |
| giraffe | 30 | 32 | 41 | 39 | 49 | 47 | 47 | 53 | 56 | 51 | 51 |
| baboon | 44 | 31 | 26 | 22 | 18 | 17 | 17 | 14 | 11 | 11 | 12 |
| colobus | 44 | 58 | 51 | 68 | 67 | 71 | 76 | 78 | 86 | 86 | 92 |
| ostrich | 24 | 43 | 57 | 95 | 134 | 188 | 289 | 492 | 874 | 1342 | 1578 |
| lion | 18 | 17 | 16 | 9 | 6 | 5 | 4 | 5 | 3 | 3 | 2 |
| leopard | 12 | 13 | 6 | 4 | 3 | 2 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 7 | 4 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 26 | 18 | 14 | 11 | 8 | 8 | 8 | 6 | 6 | 4 |
| wilddog | 16 | 18 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 26 | 33 | 27 | 21 | 19 | 12 | 5 | 0 | 0 | 0 |
| croc | 32 | 45 | 30 | 36 | 31 | 22 | 20 | 18 | 16 | 11 | 15 |
| monitor | 16 | 9 | 4 | 3 | 2 | 1 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1589 | 1352 | 1226 | 1285 | 1012 | 711 | 653 | 639 | 521 | 347 |
| catfish | 50 | 41 | 40 | 41 | 59 | 84 | 100 | 120 | 108 | 96 | 89 |
| turtle | 30 | 12 | 13 | 13 | 10 | 6 | 6 | 6 | 5 | 4 | 4 |
| frog | 90 | 12 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| heron | 30 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 21 | 21 | 30 | 28 | 29 | 30 | 23 | 21 | 19 | 14 |
| flamingo | 50 | 49 | 43 | 56 | 34 | 25 | 17 | 13 | 8 | 8 | 9 |
| vulture | 22 | 27 | 25 | 29 | 28 | 24 | 25 | 23 | 16 | 18 | 18 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- gazelle above 4x founders for 2 consecutive years (year 10: 984 vs 200 founders)
- ibex above 4x founders for 2 consecutive years (year 9: 253 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 5: 188 vs 24 founders)
- wilddog below 10% of founders by year 2 (1 of 16)
- fish above 4x founders for 2 consecutive years (year 2: 1352 vs 300 founders)
- catfish: no kills and no carrion eaten in year 8 despite 95 viable breeders
- frog below 10% of founders by year 2 (3 of 90)
- heron below 10% of founders by year 2 (0 of 30)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 880 | 984 | 234 | 130 | 0 | 0 | 0.651 | 303.0 | old 93, starvation 17, predation 14 | plants 93%, milk 8% |
| zebra | 46 | 34 | 1 | 13 | 0 | 0 | 0.051 | 426.0 | old 8, starvation 5 | plants 97%, milk 3% |
| wildebeest | 66 | 56 | 5 | 15 | 0 | 0 | 0.219 | 455.549987792969 | old 9, starvation 3, predation 2 | plants 96%, milk 4% |
| buffalo | 36 | 27 | 1 | 10 | 0 | 0 | 0.088 | 524.0 | old 6, starvation 4 | plants 95%, milk 5% |
| warthog | 179 | 220 | 65 | 24 | 0 | 0 | 0.772 | 284.0 | old 15, thirst 5, disease 3 | plants 90%, milk 10% |
| oryx | 52 | 58 | 10 | 4 | 0 | 0 | 0.517 | 336.0 | old 2, disease 2 | plants 92%, milk 8% |
| ibex | 253 | 315 | 81 | 19 | 0 | 0 | 0.856 | 434.0 | old 13, predation 3, disease 3 | plants 87%, milk 13% |
| hippo | 53 | 53 | 3 | 3 | 0 | 0 | 0.224 | 900.909484863281 | old 3 | plants 94%, milk 6% |
| elephant | 20 | 19 | 1 | 2 | 0 | 0 | 0.235 | 1229.5029296875 | old 2 | plants 92%, milk 8% |
| giraffe | 51 | 51 | 4 | 4 | 0 | 0 | 0.257 | 781.017181396484 | old 4 | plants 94%, milk 6% |
| baboon | 11 | 12 | 1 | 0 | 0 | 0 | 0.2 | - |  | plants 74%, elephant 14%, zebra 6% |
| colobus | 86 | 92 | 12 | 6 | 0 | 0 | 0.397 | 434.0 | old 5, disease 1 | plants 92%, milk 8% |
| ostrich | 1342 | 1578 | 284 | 48 | 0 | 0 | 0.903 | 28.7249755859375 | thirst 21, starvation 17, disease 4 | plants 81%, milk 20% |
| lion | 3 | 2 | 0 | 1 | 0 | 0 | 0.0 | 217.174987792969 | starvation 1 | gazelle 43%, ostrich 22%, oryx 19% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 6 | 4 | 0 | 2 | 0 | 0 | 0.0 | 562.0 | old 2 | gazelle 46%, buffalo 15%, ostrich 14% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| croc | 11 | 15 | 6 | 2 | 0 | 0 | 1.5 | 937.899475097656 | predation 1, starvation 1 | fish 21%, milk 20%, gazelle 15% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 521 | 347 | 105 | 279 | 0 | 0 | 1.071 | 62.5999755859375 | predation 120, starvation 114, old 40 | aquatic 100% |
| catfish | 96 | 89 | 12 | 19 | 0 | 0 | 0.332 | 307.0 | old 18, disease 1 | aquatic 100% |
| turtle | 4 | 4 | 0 | 0 | 0 | 0 | 0.0 | - |  | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 19 | 14 | 0 | 5 | 0 | 0 | 0.0 | 566.0 | starvation 4, old 1 | ostrich 24%, fish 23%, milk 14% |
| flamingo | 8 | 9 | 1 | 0 | 0 | 0 | 0.25 | - |  | filter 87%, milk 13% |
| vulture | 18 | 18 | 0 | 0 | 0 | 0 | 0.0 | - |  | gazelle 31%, ostrich 17%, milk 10% |

