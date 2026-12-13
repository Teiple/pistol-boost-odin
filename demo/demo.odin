package demo

import "core:fmt"
import "core:time"
import "core:math/rand"
import "core:os"

NUM_PARTICLES  :: 100_000
NUM_ITERATIONS :: 1000
REPEATS        :: 10

Particle :: struct {
    pos_x, pos_y: f32,
    vel_x, vel_y: f32,
    life: f32,
    color: [4]f32,
}

update_aos :: proc(p: []Particle, dt: f32) {
    for &x in p {
        x.vel_y -= 10*dt
        x.pos_x += x.vel_x*dt
        x.pos_y += x.vel_y*dt
        x.life  -= dt
    }
}

update_soa_combined :: proc(p: #soa[]Particle, dt: f32) {
    for &x in p {
        x.vel_y -= 10*dt
        x.pos_x += x.vel_x*dt
        x.pos_y += x.vel_y*dt
        x.life  -= dt
    }
}

// C: split loops, each `for &x` — keeps type guarantee, no bounds checks
update_soa_split_ptr :: proc(p: #soa[]Particle, dt: f32) {
    for &x in p { x.vel_y -= 10*dt }
    for &x in p { x.pos_x += x.vel_x*dt }
    for &x in p { x.pos_y += x.vel_y*dt }
    for &x in p { x.life  -= dt }
}

init_aos :: proc(p: []Particle) {
    for i in 0..<len(p) {
        p[i].pos_x = rand.float32_range(-100, 100)
        p[i].pos_y = rand.float32_range(-100, 100)
        p[i].vel_x = rand.float32_range(-10, 10)
        p[i].vel_y = rand.float32_range(-10, 10)
        p[i].life  = 1.0
    }
}
init_soa :: proc(p: #soa[]Particle) {
    for i in 0..<len(p) {
        p.pos_x[i] = rand.float32_range(-100, 100)
        p.pos_y[i] = rand.float32_range(-100, 100)
        p.vel_x[i] = rand.float32_range(-10, 10)
        p.vel_y[i] = rand.float32_range(-10, 10)
        p.life[i]  = 1.0
    }
}

bench :: proc(name: string, p: #soa[]Particle, update: proc(#soa[]Particle, f32), dt: f32) {
    best := time.Duration(max(i64))
    for _ in 0..<REPEATS {
        start := time.tick_now()
        for _ in 0..<NUM_ITERATIONS { update(p, dt) }
        t := time.tick_since(start)
        if t < best { best = t }
    }
    fmt.printf("%-28s: %v (best of %d)\n", name, best, REPEATS)
}

main :: proc() {
    if len(os.args) < 2 { fmt.println("usage: demo <A|B|C>"); return }
    dt := f32(1.0/60.0)

    switch os.args[1] {
    case "A":
        p := make([]Particle, NUM_PARTICLES)
        defer delete(p)
        init_aos(p)
        best := time.Duration(max(i64))
        for _ in 0..<REPEATS {
            start := time.tick_now()
            for _ in 0..<NUM_ITERATIONS { update_aos(p, dt) }
            t := time.tick_since(start)
            if t < best { best = t }
        }
        fmt.printf("A: AoS, one loop             : %v (best of %d)\n", best, REPEATS)

    case "B":
        p := make(#soa[dynamic]Particle, NUM_PARTICLES)
        defer delete(p)
        init_soa(p[:])
        bench("B: SoA, combined loop", p[:], update_soa_combined, dt)

    case "C":
        p := make(#soa[dynamic]Particle, NUM_PARTICLES)
        defer delete(p)
        init_soa(p[:])
        bench("C: SoA, split (for &x)", p[:], update_soa_split_ptr, dt)
    }
}