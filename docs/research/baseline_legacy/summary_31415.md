# Natural History research run: seed 31415

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: legacy_baseline (only mode in this build); genetics: legacy (3 scalar genes); config hash b348fb100f8d74c7; revision e5a0929921 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 530.5 s; generation 1842 ms; final living 4006; archive records 21203
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 159 | 142 | 142 | 156 | 163 | 163 | 204 | 251 | 319 | 404 |
| zebra | 90 | 94 | 76 | 80 | 72 | 71 | 74 | 62 | 59 | 58 | 55 |
| wildebeest | 120 | 86 | 70 | 54 | 51 | 40 | 38 | 32 | 37 | 36 | 33 |
| buffalo | 50 | 66 | 62 | 66 | 59 | 55 | 45 | 42 | 36 | 30 | 24 |
| warthog | 50 | 63 | 55 | 61 | 57 | 52 | 65 | 69 | 112 | 136 | 166 |
| oryx | 34 | 40 | 33 | 28 | 23 | 15 | 6 | 13 | 10 | 10 | 7 |
| ibex | 34 | 52 | 72 | 89 | 129 | 161 | 213 | 258 | 336 | 439 | 529 |
| hippo | 30 | 38 | 36 | 34 | 41 | 39 | 41 | 47 | 44 | 45 | 44 |
| elephant | 24 | 22 | 31 | 31 | 29 | 27 | 32 | 28 | 28 | 31 | 32 |
| giraffe | 30 | 29 | 36 | 33 | 44 | 40 | 42 | 38 | 37 | 34 | 28 |
| baboon | 44 | 21 | 22 | 17 | 15 | 16 | 10 | 10 | 14 | 13 | 12 |
| colobus | 44 | 63 | 57 | 64 | 71 | 73 | 86 | 84 | 99 | 100 | 119 |
| ostrich | 24 | 50 | 72 | 79 | 75 | 82 | 92 | 126 | 168 | 224 | 371 |
| lion | 18 | 29 | 26 | 23 | 18 | 17 | 15 | 12 | 7 | 7 | 7 |
| leopard | 12 | 6 | 3 | 7 | 5 | 4 | 3 | 3 | 3 | 3 | 2 |
| cheetah | 12 | 14 | 8 | 5 | 3 | 3 | 5 | 3 | 4 | 4 | 3 |
| hyena | 26 | 40 | 37 | 41 | 34 | 28 | 27 | 24 | 27 | 16 | 8 |
| wilddog | 16 | 12 | 7 | 0 | 10 | 16 | 10 | 7 | 0 | 0 | 20 |
| jackal | 22 | 20 | 12 | 10 | 7 | 8 | 3 | 2 | 6 | 11 | 4 |
| croc | 32 | 39 | 26 | 24 | 22 | 21 | 21 | 15 | 14 | 10 | 9 |
| monitor | 16 | 9 | 2 | 6 | 5 | 2 | 5 | 6 | 3 | 8 | 3 |
| fish | 300 | 1765 | 1932 | 2364 | 2839 | 2849 | 2818 | 2738 | 2504 | 2249 | 1831 |
| catfish | 50 | 47 | 50 | 39 | 43 | 43 | 43 | 50 | 56 | 67 | 90 |
| turtle | 30 | 19 | 15 | 11 | 8 | 10 | 10 | 10 | 10 | 8 | 8 |
| frog | 90 | 23 | 22 | 28 | 23 | 11 | 26 | 19 | 20 | 22 | 53 |
| heron | 30 | 6 | 2 | 1 | 4 | 0 | 2 | 4 | 0 | 2 | 2 |
| fisheagle | 12 | 17 | 16 | 22 | 22 | 21 | 16 | 14 | 11 | 11 | 11 |
| flamingo | 50 | 62 | 45 | 63 | 54 | 55 | 60 | 56 | 82 | 82 | 110 |
| vulture | 22 | 24 | 22 | 18 | 21 | 21 | 24 | 24 | 22 | 24 | 21 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 6: 213 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 8: 168 vs 24 founders)
- fish above 4x founders for 2 consecutive years (year 2: 1932 vs 300 founders)
- heron below 10% of founders by year 2 (2 of 30)
- heron: no kills and no carrion eaten in year 9 despite 2 viable breeders
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 319 | 404 | 123 | 38 | 0 | 0 | 0.838 | 283.325012207031 | old 30, disease 4, predation 3 | plants 90%, milk 10% |
| zebra | 58 | 55 | 4 | 7 | 0 | 0 | 0.197 | 409.0 | old 7 | plants 95%, milk 5% |
| wildebeest | 36 | 33 | 4 | 7 | 0 | 0 | 0.267 | 273.450012207031 | predation 4, starvation 1, thirst 1 | plants 95%, milk 5% |
| buffalo | 30 | 24 | 3 | 9 | 0 | 0 | 0.293 | 504.549987792969 | old 5, predation 2, starvation 2 | plants 97%, milk 3% |
| warthog | 136 | 166 | 47 | 17 | 0 | 0 | 0.874 | 316.0 | old 10, predation 6, disease 1 | plants 90%, milk 10% |
| oryx | 10 | 7 | 0 | 3 | 0 | 0 | 0.0 | 407.521026611328 | old 2, disease 1 | plants 100% |
| ibex | 439 | 529 | 140 | 50 | 0 | 0 | 0.913 | 215.375 | predation 23, old 20, thirst 3 | plants 88%, milk 13% |
| hippo | 45 | 44 | 4 | 5 | 0 | 0 | 0.298 | 968.859191894531 | old 4, disease 1 | plants 90%, milk 10% |
| elephant | 31 | 32 | 5 | 4 | 0 | 0 | 0.417 | 1149.92816162109 | old 4 | plants 85%, milk 15% |
| giraffe | 34 | 28 | 0 | 6 | 0 | 0 | 0.0 | 678.017333984375 | old 6 | plants 100% |
| baboon | 13 | 12 | 1 | 2 | 0 | 0 | 0.203 | 708.636642456055 | predation 1, old 1 | plants 86%, ibex 10%, giraffe 3% |
| colobus | 100 | 119 | 22 | 3 | 0 | 0 | 0.638 | 565.0 | old 3 | plants 87%, milk 13% |
| ostrich | 224 | 371 | 166 | 19 | 0 | 0 | 2.59 | 31.4500122070312 | starvation 10, thirst 6, disease 2 | plants 75%, milk 25% |
| lion | 7 | 7 | 3 | 3 | 0 | 0 | 0.766 | 28.875 | thirst 3 | wildebeest 29%, milk 25%, warthog 17% |
| leopard | 3 | 2 | 0 | 1 | 0 | 0 | 0.0 | 426.0 | old 1 | gazelle 25%, buffalo 23%, ibex 22% |
| cheetah | 4 | 3 | 3 | 6 | 2 | 0 | 1.5 | 142.136352539062 | starvation 4, thirst 2 | ibex 69%, jackal 12%, milk 12% |
| hyena | 16 | 8 | 0 | 8 | 0 | 0 | 0.0 | 237.549987792969 | starvation 8 | buffalo 50%, hyena 30%, ostrich 10% |
| wilddog | 0 | 20 | 14 | 0 | 6 | 0 | 11.2 | - |  | ibex 51%, milk 49% |
| jackal | 11 | 4 | 3 | 10 | 0 | 0 | 1.091 | 25.9000244140625 | thirst 5, predation 2, old 2 | plants 46%, jackal 16%, hippo 15% |
| croc | 10 | 9 | 0 | 1 | 0 | 0 | 0.0 | 1280.63201904297 | starvation 1 | fish 73%, catfish 9%, ibex 7% |
| monitor | 8 | 3 | 0 | 5 | 0 | 0 | - | 50.25 | starvation 5 | warthog 43%, monitor 35%, colobus 11% |
| fish | 2249 | 1831 | 738 | 1156 | 0 | 0 | 1.12 | 91.0499877929688 | starvation 423, predation 417, old 286 | aquatic 100% |
| catfish | 67 | 90 | 32 | 9 | 0 | 0 | 1.174 | 332.0 | predation 4, old 4, disease 1 | aquatic 88%, fish 12% |
| turtle | 8 | 8 | 0 | 0 | 0 | 0 | 0.0 | - |  | aquatic 100% |
| frog | 22 | 53 | 38 | 7 | 0 | 0 | 3.738 | 170.0 | old 5, predation 2 | insects 100% |
| heron | 2 | 2 | 0 | 14 | 14 | 0 | 0.0 | 123.379364013672 | starvation 14 |  |
| fisheagle | 11 | 11 | 0 | 0 | 0 | 0 | 0.0 | - |  | fish 86%, ostrich 4%, giraffe 4% |
| flamingo | 82 | 110 | 31 | 3 | 0 | 0 | 0.74 | 876.846801757812 | old 3 | filter 84%, milk 16% |
| vulture | 24 | 21 | 2 | 5 | 0 | 0 | 0.247 | 929.89794921875 | old 3, predation 1, starvation 1 | ibex 22%, gazelle 16%, warthog 12% |

