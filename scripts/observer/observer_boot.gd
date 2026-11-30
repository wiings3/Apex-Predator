class_name ObserverBoot
extends RefCounted
## Drives WorldInit through GENERATE and POPULATE only and stops exactly at the start
## of WARMUP (tick 0). WorldInit.advance() keeps working until its time budget runs out,
## so it would also run a machine-speed-dependent number of warmup ticks; the observer
## instead shows the world from its founding, deterministically.


static func step(init: WorldInit, budget_ms: float) -> int:
	var t_end = Time.get_ticks_usec() + int(budget_ms * 1000.0)
	while Time.get_ticks_usec() < t_end:
		match init.state:
			WorldInit.GENERATE:
				init._generate_one()
			WorldInit.POPULATE:
				init._populate()
			_:
				break
	return init.state
