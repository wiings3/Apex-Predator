# Natural History research run: seed 7

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: legacy (3 scalar genes); config hash d8e4b82f32f41edd; revision 138ab168c8 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 1024.3 s; generation 3000 ms; final living 4000; archive records 14916
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 164 | 171 | 206 | 256 | 330 | 433 | 551 | 720 | 907 | 776 |
| zebra | 90 | 94 | 75 | 83 | 84 | 90 | 100 | 109 | 124 | 105 | 95 |
| wildebeest | 120 | 98 | 116 | 104 | 125 | 112 | 121 | 114 | 125 | 109 | 91 |
| buffalo | 50 | 57 | 42 | 46 | 42 | 33 | 29 | 29 | 26 | 24 | 15 |
| warthog | 50 | 50 | 40 | 53 | 59 | 83 | 116 | 139 | 207 | 257 | 272 |
| oryx | 34 | 49 | 42 | 52 | 53 | 62 | 68 | 87 | 97 | 114 | 119 |
| ibex | 34 | 55 | 75 | 90 | 128 | 160 | 228 | 285 | 384 | 477 | 423 |
| hippo | 30 | 43 | 41 | 39 | 49 | 51 | 52 | 50 | 54 | 54 | 53 |
| elephant | 24 | 24 | 32 | 30 | 29 | 26 | 31 | 32 | 31 | 30 | 29 |
| giraffe | 30 | 28 | 36 | 32 | 32 | 29 | 22 | 23 | 21 | 17 | 16 |
| baboon | 44 | 24 | 24 | 26 | 21 | 20 | 19 | 16 | 15 | 11 | 7 |
| colobus | 44 | 55 | 54 | 63 | 66 | 73 | 71 | 70 | 83 | 85 | 101 |
| ostrich | 24 | 36 | 49 | 58 | 85 | 90 | 144 | 268 | 408 | 617 | 752 |
| lion | 18 | 23 | 19 | 8 | 5 | 4 | 3 | 1 | 1 | 0 | 0 |
| leopard | 12 | 11 | 7 | 2 | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 13 | 5 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 35 | 30 | 27 | 12 | 8 | 1 | 1 | 1 | 1 | 0 |
| wilddog | 16 | 13 | 2 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 20 | 32 | 49 | 56 | 65 | 51 | 51 | 43 | 48 | 51 |
| croc | 32 | 41 | 24 | 46 | 22 | 28 | 21 | 21 | 13 | 9 | 5 |
| monitor | 16 | 27 | 15 | 23 | 11 | 3 | 1 | 0 | 0 | 0 | 0 |
| fish | 300 | 903 | 1213 | 1207 | 1174 | 1230 | 1351 | 1509 | 1373 | 866 | 904 |
| catfish | 50 | 64 | 71 | 49 | 55 | 64 | 71 | 64 | 72 | 74 | 85 |
| turtle | 30 | 30 | 34 | 33 | 37 | 41 | 47 | 47 | 61 | 63 | 64 |
| frog | 90 | 19 | 20 | 3 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| heron | 30 | 3 | 3 | 3 | 1 | 1 | 1 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 19 | 17 | 23 | 21 | 24 | 27 | 28 | 34 | 36 | 40 |
| flamingo | 50 | 71 | 53 | 69 | 51 | 53 | 61 | 56 | 73 | 73 | 74 |
| vulture | 22 | 33 | 28 | 24 | 27 | 26 | 26 | 24 | 26 | 27 | 28 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- warthog above 4x founders for 2 consecutive years (year 9: 257 vs 50 founders)
- ibex above 4x founders for 2 consecutive years (year 6: 228 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 7: 268 vs 24 founders)
- fish above 4x founders for 2 consecutive years (year 3: 1207 vs 300 founders)
- catfish: no kills and no carrion eaten in year 10 despite 61 viable breeders
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 907 | 776 | 139 | 270 | 0 | 0 | 0.368 | 213.125 | starvation 142, old 88, predation 14 | plants 95%, milk 5% |
| zebra | 105 | 95 | 14 | 24 | 0 | 0 | 0.346 | 376.325012207031 | starvation 13, old 7, thirst 4 | plants 94%, milk 6% |
| wildebeest | 109 | 91 | 8 | 26 | 0 | 0 | 0.224 | 371.599975585938 | starvation 16, old 6, thirst 4 | plants 97%, milk 3% |
| buffalo | 24 | 15 | 1 | 10 | 0 | 0 | 0.176 | 500.5 | starvation 6, old 4 | plants 99%, milk 1% |
| warthog | 257 | 272 | 46 | 31 | 0 | 0 | 0.411 | 303.0 | old 24, thirst 4, starvation 2 | plants 95%, milk 5% |
| oryx | 114 | 119 | 15 | 10 | 0 | 0 | 0.361 | 469.0 | old 10 | plants 95%, milk 5% |
| ibex | 477 | 423 | 85 | 139 | 0 | 0 | 0.547 | 164.775024414062 | starvation 103, old 20, thirst 8 | plants 93%, milk 7% |
| hippo | 54 | 53 | 6 | 7 | 0 | 0 | 0.434 | 831.398376464844 | old 7 | plants 92%, milk 8% |
| elephant | 30 | 29 | 1 | 2 | 0 | 0 | 0.133 | 1195.68786621094 | old 2 | plants 90%, milk 10% |
| giraffe | 17 | 16 | 0 | 1 | 0 | 0 | 0.0 | 495.0 | old 1 | plants 96%, milk 4% |
| baboon | 11 | 7 | 1 | 5 | 0 | 0 | 0.75 | 429.0 | old 3, thirst 2 | plants 72%, gazelle 11%, baboon 5% |
| colobus | 85 | 101 | 19 | 3 | 0 | 0 | 0.628 | 432.0 | old 3 | plants 92%, milk 8% |
| ostrich | 617 | 752 | 147 | 12 | 0 | 0 | 0.848 | 28.8499755859375 | starvation 5, thirst 4, old 3 | plants 92%, milk 9% |
| lion | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 1 | 0 | 0 | 1 | 0 | 0 | - | 577.0 | old 1 | gazelle 52%, warthog 48% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 48 | 51 | 32 | 29 | 0 | 0 | 2.087 | 126.299987792969 | starvation 23, old 3, orphaned 3 | jackal 20%, plants 19%, wildebeest 16% |
| croc | 9 | 5 | 0 | 4 | 0 | 0 | 0.0 | 1128.66931152344 | old 4 | fish 40%, gazelle 31%, ibex 9% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 866 | 904 | 420 | 382 | 0 | 0 | 1.384 | 113.025024414062 | predation 140, old 135, starvation 92 | aquatic 100% |
| catfish | 74 | 85 | 37 | 26 | 0 | 0 | 1.088 | 30.5250244140625 | predation 19, old 7 | aquatic 100% |
| turtle | 63 | 64 | 4 | 3 | 0 | 0 | 0.27 | 1219.52600097656 | old 3 | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 36 | 40 | 6 | 2 | 0 | 0 | 0.404 | 800.865264892578 | old 2 | gazelle 37%, warthog 18%, fish 12% |
| flamingo | 73 | 74 | 3 | 2 | 0 | 0 | 0.094 | 629.654197692871 | predation 1, old 1 | filter 99%, milk 1% |
| vulture | 27 | 28 | 3 | 2 | 0 | 0 | 0.288 | 318.450012207031 | starvation 2 | gazelle 19%, ibex 16%, warthog 15% |

