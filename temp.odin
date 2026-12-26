package main

// Aim_Result :: struct {
// 	intercept          : bool,
// 	predicted_position : [3]f32,
// 	direction          : [3]f32,
// }

// // llm code
// resolve_projectile_aim :: proc(
// 	from_pos         : [3]f32,
// 	target_pos       : [3]f32,
// 	target_vel       : [3]f32,
// 	target_grounded  : bool,
// 	projectile_speed : f32,
// 	max_distance     : f32,
// ) -> Aim_Result {
// 	MAX_PREDICTION_TIME    :: 2.0
// 	ROOT_SEARCH_STEPS      :: 24
// 	BISECTION_ITERATIONS   :: 8
// 	ROOT_VALUE_TOLERANCE   :: 0.0001
// 	GROUND_VELOCITY_DAMP   :: 0.8

// 	gravity := target_grounded ? [3]f32{0, 0, 0} : [3]f32{0, PHYSICS_GRAVITY, 0}
// 	vel     := target_grounded ? target_vel * (1.0 - GROUND_VELOCITY_DAMP) : target_vel
// 	rel_pos := target_pos - from_pos

// 	max_t := min(MAX_PREDICTION_TIME, max_distance / projectile_speed)
// 	t     := f32(-1.0)

// 	if target_grounded {
// 		a := linalg.length2(vel) - projectile_speed * projectile_speed
// 		b := 2.0 * linalg.dot(rel_pos, vel)
// 		c := linalg.length2(rel_pos)

// 		if abs(a) < 1e-5 {
// 			if abs(b) >= 1e-5 && -c / b > 0 {
// 				t = -c / b
// 			}
// 		} else {
// 			disc := b * b - 4.0 * a * c
// 			if disc >= 0 {
// 				root_d := math.sqrt(disc)
// 				r1 := (-b - root_d) / (2.0 * a)
// 				r2 := (-b + root_d) / (2.0 * a)
// 				if r1 > 0 do t = r1
// 				if r2 > 0 && (t < 0 || r2 < t) do t = r2
// 			}
// 		}
// 	} else {
// 		eval :: proc(rel_pos, vel, gravity : [3]f32, speed, time : f32) -> f32 {
// 			offset := rel_pos + vel * time + 0.5 * gravity * time * time
// 			return linalg.length(offset) - speed * time
// 		}

// 		step      := max_t / ROOT_SEARCH_STEPS
// 		prev_t    := f32(0)
// 		prev_val  := linalg.length(rel_pos)

// 		for i in 1..=ROOT_SEARCH_STEPS {
// 			cur_t   := step * f32(i)
// 			cur_val := eval(rel_pos, vel, gravity, projectile_speed, cur_t)

// 			if cur_val <= 0 && prev_val >= 0 {
// 				lo, hi := prev_t, cur_t
// 				lo_val := prev_val
// 				for _ in 0..<BISECTION_ITERATIONS {
// 					mid     := (lo + hi) * 0.5
// 					mid_val := eval(rel_pos, vel, gravity, projectile_speed, mid)
// 					if abs(mid_val) <= ROOT_VALUE_TOLERANCE {
// 						lo, hi = mid, mid
// 						break
// 					}
// 					if (mid_val > 0) == (lo_val > 0) {
// 						lo, lo_val = mid, mid_val
// 					} else {
// 						hi = mid
// 					}
// 				}
// 				t = (lo + hi) * 0.5
// 				break
// 			}
// 			prev_t, prev_val = cur_t, cur_val
// 		}
// 	}

// 	if t < 0 || t > max_t {
// 		return {
// 			intercept          = false,
// 			predicted_position = target_pos,
// 			direction          = linalg.normalize(rel_pos),
// 		}
// 	}

// 	predicted := target_pos + vel * t + 0.5 * gravity * t * t
// 	return {
// 		intercept          = true,
// 		predicted_position = predicted,
// 		direction          = linalg.normalize(predicted - from_pos),
// 	}
// }