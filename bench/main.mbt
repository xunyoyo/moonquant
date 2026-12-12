// moonquant benchmark harness.
//
// Usage:  moon run bench --release --target <native|wasm-gc|js> -- [scenario ...]
//
// BENCH_REPS=<n> overrides the number of timed runs (used by driver.py).
//
// Every scenario builds its inputs once (untimed), then runs `run` a few times
// untimed (warm-up, matters for the JIT of the wasm-gc / js back ends) and
// `reps` times timed.  One output line per scenario, tab separated:
//
//   RESULT name units reps median_ms min_ms mean_ms checksum checksum_bits_hex clock samples_ms
//
// clock is thread-cpu on native (CPU time of the benchmarking thread) and wall on
// js / wasm-gc (the only clock those hosts offer).
//
// The checksum is the sum of every value produced by one timed run; the Python
// reference implementations print the same line so that `compare.py` can check
// the numbers before it looks at the times.

///|
struct Scenario {
  name : String
  units : Int32
  reps : Int32
  run : () -> Double raise
}

///|
fn hex64(x : Double) -> String {
  let bits = x.reinterpret_as_uint64()
  let digits : Array[Char] = "0123456789abcdef".iter().collect()
  let buf = StringBuilder()
  for k = 15; k >= 0; k = k - 1 {
    let nibble = ((bits >> (k * 4)) & 15UL).to_int()
    buf.write_char(digits[nibble])
  }
  buf.to_string()
}

///|
fn median_of(sorted : Array[Double]) -> Double {
  let n = sorted.length()
  if n % 2 == 1 {
    sorted[n / 2]
  } else {
    (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0
  }
}

///|
fn run_scenario(sc : Scenario) -> Unit raise {
  let warmup = 2
  let mut checksum = 0.0
  for _ in 0..<warmup {
    checksum = (sc.run)()
  }
  let reps = match @env.get_env_var("BENCH_REPS") {
    Some(s) =>
      try {
        let v = @string.parse_int(s[:])
        if v > 0 {
          v
        } else {
          sc.reps
        }
      } catch {
        _ => sc.reps
      }
    None => sc.reps
  }
  let times : Array[Double] = []
  for _ in 0..<reps {
    let ts = clock_start()
    let c = (sc.run)()
    let us = clock_elapsed_us(ts)
    checksum = c
    times.push(us / 1000.0)
  }
  let mut sum = 0.0
  for t in times {
    sum = sum + t
  }
  let samples = times.map(t => t.to_string()).join(",")
  times.sort()
  println(
    "RESULT\t\{sc.name}\t\{sc.units}\t\{reps}\t\{median_of(times)}\t\{times[0]}\t\{sum / reps.to_double()}\t\{checksum}\t\{hex64(checksum)}\t\{clock_name()}\t\{samples}",
  )
}

///|
fn all_scenarios() -> Array[(String, () -> Scenario raise)] {
  [
    ("bs_formula", scenario_bs_formula),
    ("implied_vol", scenario_implied_vol),
    ("tree_american", scenario_tree_american),
    ("mc_european", scenario_mc_european),
    ("curve_bootstrap", scenario_curve_bootstrap),
    ("curve_lookup", scenario_curve_lookup),
    ("bond_price", scenario_bond_price),
    ("bond_yield", scenario_bond_yield),
    ("date_bizday", scenario_date_bizday),
    ("date_advance", scenario_date_advance),
    ("linalg_svd", scenario_linalg_svd),
    ("linalg_cholesky", scenario_linalg_cholesky),
  ]
}

///|
fn main {
  let args = @env.args()
  let wanted : Array[String] = []
  for a in args {
    for entry in all_scenarios() {
      if entry.0 == a {
        wanted.push(a)
      }
    }
  }
  try {
    for entry in all_scenarios() {
      if wanted.length() == 0 || wanted.contains(entry.0) {
        run_scenario((entry.1)())
      }
    }
  } catch {
    e => {
      println("error: \{e}")
      panic()
    }
  }
}
