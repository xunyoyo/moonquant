// js: process CPU time (user + system, all threads of the node process,
// including V8 helper threads) from process.cpuUsage().

///|
extern "js" fn cpu_us() -> Double =
  #| () => { const u = process.cpuUsage(); return u.user + u.system }

///|
struct Stamp {
  us : Double
}

///|
fn clock_name() -> String {
  "process-cpu"
}

///|
fn clock_start() -> Stamp {
  { us: cpu_us(), }
}

///|
/// Microseconds elapsed since `s`.
fn clock_elapsed_us(s : Stamp) -> Double {
  cpu_us() - s.us
}
