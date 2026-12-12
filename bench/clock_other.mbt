// js / wasm-gc: only the monotonic wall clock of the host is available.

///|
struct Stamp {
  ts : @cbench.Timestamp
}

///|
fn clock_name() -> String {
  "wall"
}

///|
fn clock_start() -> Stamp {
  { ts: @cbench.monotonic_clock_start(), }
}

///|
/// Microseconds elapsed since `s`.
fn clock_elapsed_us(s : Stamp) -> Double {
  @cbench.monotonic_clock_end(s.ts)
}
