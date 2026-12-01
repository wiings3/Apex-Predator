# Natural History research run: seed 42

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: legacy_baseline (only mode in this build); genetics: legacy (3 scalar genes); config hash b348fb100f8d74c7; revision e5a0929921 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 471.7 s; generation 2267 ms; final living 4000; archive records 16732
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 195 | 163 | 142 | 126 | 125 | 138 | 180 | 238 | 297 | 363 |
| zebra | 90 | 98 | 84 | 75 | 58 | 52 | 55 | 50 | 47 | 44 | 46 |
| wildebeest | 120 | 97 | 108 | 85 | 80 | 64 | 57 | 56 | 48 | 47 | 37 |
| buffalo | 50 | 65 | 61 | 66 | 55 | 56 | 51 | 49 | 45 | 43 | 40 |
| warthog | 50 | 49 | 39 | 35 | 37 | 38 | 47 | 46 | 52 | 77 | 86 |
| oryx | 34 | 45 | 37 | 40 | 36 | 38 | 42 | 44 | 57 | 50 | 54 |
| ibex | 34 | 56 | 76 | 64 | 95 | 97 | 139 | 166 | 223 | 302 | 371 |
| hippo | 30 | 41 | 38 | 34 | 39 | 37 | 34 | 37 | 36 | 35 | 37 |
| elephant | 24 | 24 | 32 | 29 | 27 | 26 | 30 | 28 | 26 | 29 | 32 |
| giraffe | 30 | 31 | 42 | 39 | 50 | 48 | 49 | 55 | 61 | 56 | 59 |
| baboon | 44 | 24 | 21 | 18 | 20 | 16 | 13 | 8 | 13 | 13 | 11 |
| colobus | 44 | 59 | 49 | 65 | 61 | 64 | 69 | 71 | 75 | 71 | 87 |
| ostrich | 24 | 44 | 70 | 87 | 135 | 177 | 247 | 410 | 689 | 1025 | 1344 |
| lion | 18 | 17 | 15 | 16 | 19 | 13 | 6 | 6 | 5 | 6 | 5 |
| leopard | 12 | 14 | 9 | 5 | 4 | 4 | 2 | 4 | 5 | 3 | 3 |
| cheetah | 12 | 8 | 9 | 8 | 3 | 3 | 4 | 6 | 8 | 8 | 7 |
| hyena | 26 | 28 | 22 | 15 | 17 | 10 | 5 | 17 | 16 | 10 | 6 |
| wilddog | 16 | 17 | 5 | 8 | 9 | 6 | 13 | 4 | 12 | 16 | 5 |
| jackal | 22 | 27 | 27 | 36 | 26 | 19 | 13 | 12 | 6 | 3 | 9 |
| croc | 32 | 45 | 31 | 44 | 28 | 28 | 24 | 18 | 17 | 10 | 12 |
| monitor | 16 | 9 | 4 | 7 | 6 | 4 | 5 | 5 | 7 | 3 | 4 |
| fish | 300 | 1495 | 1223 | 1349 | 1299 | 1261 | 1406 | 1383 | 1641 | 1652 | 1174 |
| catfish | 50 | 47 | 42 | 43 | 53 | 57 | 109 | 140 | 100 | 102 | 101 |
| turtle | 30 | 12 | 10 | 8 | 6 | 5 | 4 | 10 | 6 | 4 | 5 |
| frog | 90 | 14 | 16 | 20 | 8 | 28 | 14 | 17 | 21 | 11 | 7 |
| heron | 30 | 5 | 5 | 1 | 0 | 0 | 0 | 2 | 2 | 2 | 2 |
| fisheagle | 12 | 21 | 20 | 22 | 22 | 23 | 25 | 24 | 36 | 33 | 39 |
| flamingo | 50 | 47 | 40 | 55 | 36 | 39 | 37 | 31 | 48 | 41 | 50 |
| vulture | 22 | 27 | 23 | 22 | 20 | 20 | 16 | 11 | 8 | 7 | 4 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 7: 166 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 5: 177 vs 24 founders)
- wilddog: no kills and no carrion eaten in year 7 despite 4 viable breeders
- fish above 4x founders for 2 consecutive years (year 2: 1223 vs 300 founders)
- catfish: no kills and no carrion eaten in year 9 despite 88 viable breeders
- heron: no kills and no carrion eaten in year 8 despite 2 viable breeders
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 297 | 363 | 121 | 55 | 0 | 0 | 0.901 | 166.650024414062 | predation 27, old 21, thirst 4 | plants 90%, milk 10% |
| zebra | 44 | 46 | 5 | 3 | 0 | 0 | 0.26 | 537.0 | old 3 | plants 95%, milk 5% |
| wildebeest | 47 | 37 | 3 | 13 | 0 | 0 | 0.196 | 268.075012207031 | predation 4, starvation 4, thirst 4 | plants 96%, milk 4% |
| buffalo | 43 | 40 | 5 | 8 | 0 | 0 | 0.441 | 539.0 | old 5, starvation 3 | plants 93%, milk 7% |
| warthog | 77 | 86 | 19 | 10 | 0 | 0 | 0.628 | 310.0 | old 8, predation 2 | plants 93%, milk 7% |
| oryx | 50 | 54 | 18 | 14 | 0 | 0 | 0.8 | 74.0 | predation 8, old 6 | plants 90%, milk 10% |
| ibex | 302 | 371 | 85 | 16 | 0 | 0 | 0.849 | 334.0 | old 10, predation 2, thirst 2 | plants 89%, milk 11% |
| hippo | 35 | 37 | 2 | 0 | 0 | 0 | 0.162 | - |  | plants 95%, milk 5% |
| elephant | 29 | 32 | 5 | 2 | 0 | 0 | 0.448 | 1149.55224609375 | starvation 1, thirst 1 | plants 81%, milk 19% |
| giraffe | 56 | 59 | 5 | 2 | 0 | 0 | 0.255 | 533.0 | old 2 | plants 95%, milk 5% |
| baboon | 13 | 11 | 3 | 5 | 0 | 0 | 0.837 | 309.319000244141 | starvation 2, thirst 2, old 1 | plants 70%, baboon 10%, giraffe 8% |
| colobus | 71 | 87 | 21 | 5 | 0 | 0 | 0.869 | 576.52201461792 | old 5 | plants 86%, milk 14% |
| ostrich | 1025 | 1344 | 400 | 81 | 0 | 0 | 1.605 | 32.6749877929688 | predation 37, starvation 20, thirst 12 | plants 76%, milk 24% |
| lion | 6 | 5 | 0 | 1 | 0 | 0 | 0.0 | 54.0750122070312 | orphaned 1 | wildebeest 64%, gazelle 27%, lion 5% |
| leopard | 3 | 3 | 0 | 4 | 4 | 0 | 0.0 | 189.296936035156 | starvation 4 | leopard 100% |
| cheetah | 8 | 7 | 0 | 1 | 0 | 0 | 0.0 | 297.429595947266 | starvation 1 | ostrich 100% |
| hyena | 10 | 6 | 0 | 4 | 0 | 0 | 0.0 | 545.0 | starvation 2, old 2 | hyena 23%, oryx 17%, wilddog 17% |
| wilddog | 16 | 5 | 0 | 11 | 0 | 0 | 0.0 | 39.7000122070312 | starvation 6, orphaned 5 | gazelle 54%, oryx 28%, warthog 10% |
| jackal | 3 | 9 | 3 | 1 | 4 | 0 | 1.565 | 236.0 | old 1 | plants 42%, ostrich 22%, milk 12% |
| croc | 10 | 12 | 5 | 3 | 0 | 0 | 1.25 | 6.3499755859375 | predation 2, old 1 | fish 44%, ostrich 15%, croc 13% |
| monitor | 3 | 4 | 6 | 5 | 0 | 0 | 14.4 | 42.8250122070312 | orphaned 3, starvation 2 | leopard 39%, hyena 20%, milk 16% |
| fish | 1652 | 1174 | 601 | 1079 | 0 | 0 | 2.051 | 45.3250122070312 | predation 506, starvation 484, old 76 | aquatic 100% |
| catfish | 102 | 101 | 15 | 16 | 0 | 0 | 0.386 | 289.0 | old 12, starvation 3, disease 1 | aquatic 100% |
| turtle | 4 | 5 | 3 | 2 | 0 | 0 | 3.0 | 1332.93334960938 | old 2 | aquatic 100% |
| frog | 11 | 7 | 7 | 15 | 4 | 0 | 1.0 | 41.5940856933594 | predation 11, old 4 | insects 100% |
| heron | 2 | 2 | 0 | 8 | 8 | 0 | 0.0 | 195.474090576172 | starvation 8 | frog 100% |
| fisheagle | 33 | 39 | 6 | 0 | 0 | 0 | 0.474 | - |  | fish 72%, ostrich 12%, buffalo 8% |
| flamingo | 41 | 50 | 13 | 4 | 0 | 0 | 0.612 | 749.854309082031 | old 3, predation 1 | filter 86%, milk 14% |
| vulture | 7 | 4 | 0 | 3 | 0 | 0 | 0.0 | 793.86701965332 | old 3 | ostrich 31%, buffalo 26%, warthog 13% |

