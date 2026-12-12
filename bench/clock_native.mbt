// native: CPU time of the benchmarking thread (CLOCK_THREAD_CPUTIME_ID).
// Used instead of wall time because the benchmark host is shared and CPU
// throttled by other jobs; see bench/README.md.

///|
extern "c" fn thread_cpu_ns() -> Int64 = "mq_thread_cpu_ns"

///|
struct Stamp {
  ns : Int64
}

///|
fn clock_name() -> String {
  "thread-cpu"
}

///|
fn clock_start() -> Stamp {
  { ns: thread_cpu_ns(), }
}

///|
/// Microseconds elapsed since `s`.
fn clock_elapsed_us(s : Stamp) -> Double {
  (thread_cpu_ns() - s.ns).to_double() / 1000.0
}
