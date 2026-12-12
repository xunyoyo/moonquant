// Scenarios 1-2: closed-form Black formula and implied standard deviation.
//
// Input grid (identical in bench/python/*.py), i = 0, 1, 2, ...
//   forward  = 85.0  + (i % 301) * 0.1       strike = 100.0
//   vol      = 0.15  + (i % 91)  * 0.005
//   expiry t = 0.25  + (i % 8)   * 0.25      stddev = vol * sqrt(t)
//   discount = 1 / (1 + 0.03 * t)                type = Call if i even else Put

///|
struct FormulaInputs {
  n : Int32
  kinds : Array[@valuation.OptionType]
  fwd : Array[Double]
  stddev : Array[Double]
  disc : Array[Double]
}

///|
fn formula_inputs(n : Int32) -> FormulaInputs {
  let kinds = Array::makei(n, i => {
    if i % 2 == 0 {
      @valuation.Call
    } else {
      @valuation.Put
    }
  })
  let fwd = Array::makei(n, i => 85.0 + (i % 301).to_double() * 0.1)
  let stddev = Array::makei(n, i => {
    let vol = 0.15 + (i % 91).to_double() * 0.005
    let t = 0.25 + (i % 8).to_double() * 0.25
    vol * t.sqrt()
  })
  let disc = Array::makei(n, i => {
    let t = 0.25 + (i % 8).to_double() * 0.25
    1.0 / (1.0 + 0.03 * t)
  })
  { n, kinds, fwd, stddev, disc, }
}

///|
fn scenario_bs_formula() -> Scenario raise {
  let n = 1_000_000
  let inp = formula_inputs(n)
  {
    name: "bs_formula",
    units: n,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for i in 0..<n {
        s = s +
          @formulas.black_formula(
            inp.kinds[i],
            100.0,
            inp.fwd[i],
            inp.stddev[i],
            discount=inp.disc[i],
          )
      }
      s
    },
  }
}

///|
fn scenario_implied_vol() -> Scenario raise {
  let n = 100_000
  let inp = formula_inputs(n)
  let prices = Array::makei(n, i => {
    @formulas.black_formula(
      inp.kinds[i],
      100.0,
      inp.fwd[i],
      inp.stddev[i],
      discount=inp.disc[i],
    )
  })
  {
    name: "implied_vol",
    units: n,
    reps: 15,
    run: () => {
      let mut s = 0.0
      for i in 0..<n {
        s = s +
          @formulas.black_formula_implied_std_dev(
            inp.kinds[i],
            100.0,
            inp.fwd[i],
            prices[i],
            discount=inp.disc[i],
            accuracy=1.0e-10,
            max_iterations=100,
          )
      }
      s
    },
  }
}
