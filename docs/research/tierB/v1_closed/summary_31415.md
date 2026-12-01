# Natural History research run: seed 31415

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: v1; config hash 6b3607c5bea640d8; revision bc7bff589f (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 2523.8 s; generation 3532 ms; final living 4001; archive records 20165
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 191 | 180 | 183 | 167 | 181 | 216 | 265 | 320 | 378 | 395 |
| zebra | 90 | 115 | 95 | 97 | 96 | 92 | 94 | 82 | 69 | 59 | 54 |
| wildebeest | 120 | 104 | 123 | 105 | 118 | 93 | 97 | 91 | 90 | 89 | 72 |
| buffalo | 50 | 57 | 49 | 57 | 56 | 43 | 38 | 32 | 25 | 20 | 21 |
| warthog | 50 | 72 | 60 | 80 | 86 | 95 | 149 | 174 | 240 | 295 | 325 |
| oryx | 34 | 40 | 34 | 45 | 48 | 53 | 53 | 66 | 64 | 89 | 80 |
| ibex | 34 | 47 | 56 | 72 | 92 | 106 | 145 | 185 | 254 | 348 | 416 |
| hippo | 30 | 40 | 43 | 43 | 52 | 55 | 57 | 58 | 64 | 68 | 64 |
| elephant | 24 | 24 | 35 | 34 | 32 | 30 | 34 | 33 | 31 | 34 | 35 |
| giraffe | 30 | 30 | 42 | 40 | 48 | 42 | 45 | 41 | 50 | 47 | 47 |
| baboon | 44 | 15 | 10 | 8 | 7 | 5 | 2 | 1 | 1 | 1 | 1 |
| colobus | 44 | 61 | 56 | 65 | 66 | 75 | 87 | 85 | 104 | 103 | 127 |
| ostrich | 24 | 50 | 66 | 115 | 149 | 187 | 280 | 388 | 547 | 714 | 768 |
| lion | 18 | 16 | 13 | 11 | 9 | 12 | 3 | 3 | 3 | 3 | 3 |
| leopard | 12 | 10 | 7 | 5 | 3 | 2 | 1 | 1 | 1 | 0 | 0 |
| cheetah | 12 | 15 | 10 | 11 | 8 | 7 | 6 | 9 | 6 | 4 | 3 |
| hyena | 26 | 26 | 33 | 33 | 30 | 24 | 21 | 14 | 12 | 8 | 6 |
| wilddog | 16 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 21 | 15 | 17 | 16 | 11 | 11 | 9 | 16 | 26 | 26 |
| croc | 32 | 43 | 30 | 38 | 35 | 34 | 27 | 17 | 13 | 12 | 16 |
| monitor | 16 | 9 | 3 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1931 | 2384 | 2728 | 2675 | 2622 | 2405 | 2191 | 1803 | 1443 | 1271 |
| catfish | 50 | 48 | 57 | 39 | 36 | 36 | 49 | 52 | 68 | 61 | 55 |
| turtle | 30 | 40 | 37 | 36 | 36 | 36 | 40 | 43 | 42 | 53 | 48 |
| frog | 90 | 17 | 16 | 12 | 15 | 25 | 16 | 41 | 29 | 23 | 46 |
| heron | 30 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 19 | 16 | 21 | 21 | 25 | 27 | 24 | 35 | 25 | 28 |
| flamingo | 50 | 65 | 63 | 74 | 69 | 83 | 68 | 69 | 86 | 71 | 68 |
| vulture | 22 | 30 | 29 | 29 | 30 | 29 | 26 | 28 | 29 | 29 | 26 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- warthog above 4x founders for 2 consecutive years (year 9: 295 vs 50 founders)
- ibex above 4x founders for 2 consecutive years (year 7: 185 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 4: 149 vs 24 founders)
- wilddog below 10% of founders by year 2 (0 of 16)
- fish above 4x founders for 2 consecutive years (year 2: 2384 vs 300 founders)
- catfish: no kills and no carrion eaten in year 10 despite 48 viable breeders
- heron below 10% of founders by year 2 (0 of 30)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 378 | 395 | 64 | 47 | 0 | 0 | 0.409 | 313.0 | old 40, predation 5, disease 2 | plants 95%, milk 5% |
| zebra | 59 | 54 | 11 | 16 | 0 | 0 | 0.532 | 391.349975585938 | starvation 9, thirst 3, old 3 | plants 90%, milk 10% |
| wildebeest | 89 | 72 | 3 | 20 | 0 | 0 | 0.083 | 366.099975585938 | starvation 11, old 5, thirst 4 | plants 98%, milk 2% |
| buffalo | 20 | 21 | 4 | 3 | 0 | 0 | 0.397 | 563.838989257812 | old 3 | plants 92%, milk 8% |
| warthog | 295 | 325 | 65 | 35 | 0 | 0 | 0.559 | 307.0 | old 30, disease 4, starvation 1 | plants 94%, milk 7% |
| oryx | 89 | 80 | 3 | 12 | 0 | 0 | 0.098 | 466.0 | old 12 | plants 96%, milk 4% |
| ibex | 348 | 416 | 84 | 16 | 0 | 0 | 0.688 | 426.0 | old 16 | plants 90%, milk 10% |
| hippo | 68 | 64 | 3 | 7 | 0 | 0 | 0.129 | 805.673629760742 | old 7 | plants 92%, milk 8% |
| elephant | 34 | 35 | 3 | 2 | 0 | 0 | 0.217 | 1384.54254150391 | old 2 | plants 88%, milk 12% |
| giraffe | 47 | 47 | 1 | 1 | 0 | 0 | 0.048 | 629.383003234863 | old 1 | plants 98%, milk 2% |
| baboon | 1 | 1 | 0 | 0 | 0 | 0 | 0.0 | - |  | plants 100% |
| colobus | 103 | 127 | 31 | 7 | 0 | 0 | 0.812 | 536.0 | old 5, disease 2 | plants 88%, milk 12% |
| ostrich | 714 | 768 | 119 | 65 | 0 | 0 | 0.522 | 36.5250244140625 | predation 34, starvation 14, thirst 8 | plants 92%, milk 8% |
| lion | 3 | 3 | 0 | 0 | 0 | 0 | 0.0 | - |  | ostrich 57%, zebra 40%, gazelle 3% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 4 | 3 | 0 | 1 | 0 | 0 | 0.0 | 388.0 | old 1 | ostrich 73%, gazelle 27% |
| hyena | 8 | 6 | 2 | 4 | 0 | 0 | 1.043 | 166.625 | starvation 3, old 1 | oryx 35%, ostrich 27%, milk 18% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 26 | 26 | 6 | 6 | 0 | 0 | 0.766 | 234.0 | starvation 3, old 3 | ostrich 58%, plants 19%, warthog 12% |
| croc | 12 | 16 | 10 | 6 | 0 | 0 | 2.0 | 8.75 | predation 4, starvation 1, old 1 | fish 47%, milk 25%, croc 20% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1443 | 1271 | 509 | 681 | 0 | 0 | 0.962 | 123.0 | predation 394, old 250, disease 22 | aquatic 100% |
| catfish | 61 | 55 | 8 | 14 | 0 | 0 | 0.348 | 334.0 | old 10, predation 4 | aquatic 100% |
| turtle | 53 | 48 | 0 | 5 | 0 | 0 | 0.0 | 1179.45037841797 | old 5 | aquatic 100% |
| frog | 23 | 46 | 34 | 11 | 0 | 0 | 5.368 | 176.0 | old 10, starvation 1 | insects 100% |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 25 | 28 | 10 | 7 | 0 | 0 | 1.212 | 108.849975585938 | starvation 6, old 1 | fish 77%, milk 11%, catfish 3% |
| flamingo | 71 | 68 | 2 | 5 | 0 | 0 | 0.066 | 732.225814819336 | old 5 | filter 98%, milk 2% |
| vulture | 29 | 26 | 1 | 4 | 0 | 0 | 0.119 | 795.608535766602 | old 3, starvation 1 | ostrich 28%, gazelle 21%, warthog 16% |

