// NOTE: Stole from https://github.com/nicolausYes/easing-functions
// NOTE: Odin has official ease AND tween support under math/core:ease
// How cool is that? Maybe I will use their version later when I have time to migrate
package main

import "core:math"

Directional_Ease :: union { // nil mean constant, no ease
    Ease,
    Reversed_Ease,
}

Ease :: enum u8 {
    In_Sine,
    Out_Sine,
    In_Out_Sine,
    In_Quad,
    Out_Quad,
    In_Out_Quad,
    In_Cubic,
    Out_Cubic,
    In_Out_Cubic,
    In_Quart,
    Out_Quart,
    In_Out_Quart,
    In_Quint,
    Out_Quint,
    In_Out_Quint,
    In_Expo,
    Out_Expo,
    In_Out_Expo,
    In_Circ,
    Out_Circ,
    In_Out_Circ,
    In_Back,
    Out_Back,
    In_Out_Back,
    In_Elastic,
    Out_Elastic,
    In_Out_Elastic,
    In_Bounce,
    Out_Bounce,
    In_Out_Bounce,
}

Reversed_Ease :: enum u8 {
    Reversed_In_Sine,
    Reversed_Out_Sine,
    Reversed_In_Out_Sine,
    Reversed_In_Quad,
    Reversed_Out_Quad,
    Reversed_In_Out_Quad,
    Reversed_In_Cubic,
    Reversed_Out_Cubic,
    Reversed_In_Out_Cubic,
    Reversed_In_Quart,
    Reversed_Out_Quart,
    Reversed_In_Out_Quart,
    Reversed_In_Quint,
    Reversed_Out_Quint,
    Reversed_In_Out_Quint,
    Reversed_In_Expo,
    Reversed_Out_Expo,
    Reversed_In_Out_Expo,
    Reversed_In_Circ,
    Reversed_Out_Circ,
    Reversed_In_Out_Circ,
    Reversed_In_Back,
    Reversed_Out_Back,
    Reversed_In_Out_Back,
    Reversed_In_Elastic,
    Reversed_Out_Elastic,
    Reversed_In_Out_Elastic,
    Reversed_In_Bounce,
    Reversed_Out_Bounce,
    Reversed_In_Out_Bounce,
}

Easing_Proc :: proc(t : f32) -> f32

@(rodata)
easing_functions : [Ease]Easing_Proc = {
    .In_Sine       = ease_in_sine,
    .Out_Sine      = ease_out_sine,
    .In_Out_Sine   = ease_in_out_sine,
    .In_Quad       = ease_in_quad,
    .Out_Quad      = ease_out_quad,
    .In_Out_Quad   = ease_in_out_quad,
    .In_Cubic      = ease_in_cubic,
    .Out_Cubic     = ease_out_cubic,
    .In_Out_Cubic  = ease_in_out_cubic,
    .In_Quart      = ease_in_quart,
    .Out_Quart     = ease_out_quart,
    .In_Out_Quart  = ease_in_out_quart,
    .In_Quint      = ease_in_quint,
    .Out_Quint     = ease_out_quint,
    .In_Out_Quint  = ease_in_out_quint,
    .In_Expo       = ease_in_expo,
    .Out_Expo      = ease_out_expo,
    .In_Out_Expo   = ease_in_out_expo,
    .In_Circ       = ease_in_circ,
    .Out_Circ      = ease_out_circ,
    .In_Out_Circ   = ease_in_out_circ,
    .In_Back       = ease_in_back,
    .Out_Back      = ease_out_back,
    .In_Out_Back   = ease_in_out_back,
    .In_Elastic    = ease_in_elastic,
    .Out_Elastic   = ease_out_elastic,
    .In_Out_Elastic= ease_in_out_elastic,
    .In_Bounce     = ease_in_bounce,
    .Out_Bounce    = ease_out_bounce,
    .In_Out_Bounce = ease_in_out_bounce,
}

ease_sample :: proc(ease : Directional_Ease, time : f32, max : f32) -> f32 {
    switch variant in ease {
        case Ease:
            return easing_functions[variant](time) * max
        case Reversed_Ease:
            return easing_functions[Ease(variant)](1 - time) * max
        case nil:
            return max
    }
    panic("Unreachable")
}

ease_in_sine :: proc(t : f32) -> f32 {
    return 1 - math.cos(t * math.PI * 0.5)
}

ease_out_sine :: proc(t : f32) -> f32 {
    t := t - 1
    return 1 + math.sin(1.5707963 * t)
}

ease_in_out_sine :: proc(t : f32) -> f32 {
    return 0.5 * (1 + math.sin(3.1415926 * (t - 0.5)))
}

ease_in_quad :: proc(t : f32) -> f32 {
    return t * t
}

ease_out_quad :: proc(t : f32) -> f32 {
    return t * (2 - t)
}

ease_in_out_quad :: proc(t : f32) -> f32 {
    return t < 0.5 ? 2 * t * t : t * (4 - 2 * t) - 1
}

ease_in_cubic :: proc(t : f32) -> f32 {
    return t * t * t
}

ease_out_cubic :: proc(t : f32) -> f32 {
    t := t - 1
    return 1 + t * t * t
}

ease_in_out_cubic :: proc(t : f32) -> f32 {
    if t < 0.5 {
        return 4 * t * t * t
    }
    t := t - 1
    return 1 + t * (2 * t) * (2 * t)   // 1 + 4 t^3
}

ease_in_quart :: proc(t : f32) -> f32 {
    t := t * t
    return t * t
}

ease_out_quart :: proc(t : f32) -> f32 {
    t := t - 1
    t = t * t
    return 1 - t * t
}

ease_in_out_quart :: proc(t : f32) -> f32 {
    if t < 0.5 {
        t := t * t
        return 8 * t * t
    }
    t := t - 1
    t = t * t
    return 1 - 8 * t * t
}

ease_in_quint :: proc(t : f32) -> f32 {
    t2 := t * t
    return t * t2 * t2
}

ease_out_quint :: proc(t : f32) -> f32 {
    t := t - 1
    t2 := t * t
    return 1 + t * t2 * t2
}

ease_in_out_quint :: proc(t : f32) -> f32 {
    if t < 0.5 {
        t2 := t * t
        return 16 * t * t2 * t2
    }
    t := t - 1
    t2 := t * t
    return 1 + 16 * t * t2 * t2
}

ease_in_expo :: proc(t : f32) -> f32 {
    return (math.pow(2, 8 * t) - 1) / 255
}

ease_out_expo :: proc(t : f32) -> f32 {
    return 1 - math.pow(2, -8 * t)
}

ease_in_out_expo :: proc(t : f32) -> f32 {
    if t < 0.5 {
        return (math.pow(2, 16 * t) - 1) / 510
    }
    return 1 - 0.5 * math.pow(2, -16 * (t - 0.5))
}

ease_in_circ :: proc(t : f32) -> f32 {
    return 1 - math.sqrt(1 - t)
}

ease_out_circ :: proc(t : f32) -> f32 {
    return math.sqrt(t)
}

ease_in_out_circ :: proc(t : f32) -> f32 {
    if t < 0.5 {
        return (1 - math.sqrt(1 - 2 * t)) * 0.5
    }
    return (1 + math.sqrt(2 * t - 1)) * 0.5
}

ease_in_back :: proc(t : f32) -> f32 {
    return t * t * (2.70158 * t - 1.70158)
}

ease_out_back :: proc(t : f32) -> f32 {
    t := t - 1
    return 1 + t * t * (2.70158 * t + 1.70158)
}

ease_in_out_back :: proc(t : f32) -> f32 {
    if t < 0.5 {
        return t * t * (7 * t - 2.5) * 2
    }
    t := t - 1
    return 1 + t * t * 2 * (7 * t + 2.5)
}

ease_in_elastic :: proc(t : f32) -> f32 {
    t2 := t * t
    return t2 * t2 * math.sin(t * math.PI * 4.5)
}

ease_out_elastic :: proc(t : f32) -> f32 {
    t2 := (t - 1) * (t - 1)
    return 1 - t2 * t2 * math.cos(t * math.PI * 4.5)
}

ease_in_out_elastic :: proc(t : f32) -> f32 {
    if t < 0.45 {
        t2 := t * t
        return 8 * t2 * t2 * math.sin(t * math.PI * 9)
    } else if t < 0.55 {
        return 0.5 + 0.75 * math.sin(t * math.PI * 4)
    }
    t2 := (t - 1) * (t - 1)
    return 1 - 8 * t2 * t2 * math.sin(t * math.PI * 9)
}

ease_in_bounce :: proc(t : f32) -> f32 {
    return math.pow(2, 6 * (t - 1)) * math.abs(math.sin(t * math.PI * 3.5))
}

ease_out_bounce :: proc(t : f32) -> f32 {
    return 1 - math.pow(2, -6 * t) * math.abs(math.cos(t * math.PI * 3.5))
}

ease_in_out_bounce :: proc(t : f32) -> f32 {
    if t < 0.5 {
        return 8 * math.pow(2, 8 * (t - 1)) * math.abs(math.sin(t * math.PI * 7))
    }
    return 1 - 8 * math.pow(2, -8 * t) * math.abs(math.sin(t * math.PI * 7))
}