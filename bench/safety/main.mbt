// Error-input behaviour of moonquant.
//
// Usage: moon run bench/safety --release --target <t> -- [case ...]
// One line per case:   CASE <id> <outcome>
// Outcomes: "ok <value>" or "QlError: <message>" (caught, recoverable).
// The out-of-range raw-index cases abort the process on purpose, so they only
// run when named explicitly (run.sh runs each in its own process).

///|
fn attempt(f : () -> String raise) -> String {
  try f() catch {
    @base.Requirement(m) => "QlError.Requirement: \{m}"
    @base.Failure(m) => "QlError.Failure: \{m}"
    @base.Postcondition(m) => "QlError.Postcondition: \{m}"
    @base.Assertion(m) => "QlError.Assertion: \{m}"
    e => "other error: \{e}"
  } noraise {
    s => s
  }
}

///|
fn num(x : Double) -> String {
  "ok \{x}"
}

///|
fn[T] link_handle(
  node_of : (T) -> @observe.Node,
  target : T,
) -> @observe.Handle[T] raise {
  let handle : @observe.Handle[T] = @observe.Handle::new(node_of)
  handle.link_to(Some(target))
  handle
}

///|
fn dc365() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn case_bs_ok() -> String raise {
  num(
    @formulas.black_formula(@valuation.Call, 100.0, 100.0, 0.2, discount=0.99),
  )
}

///|
/// Singular values of [[2, 1], [1, 3]] read from a temporary SVD object.
/// They sum to 5 (the matrix is symmetric positive definite).
fn case_svd_temporary() -> String raise {
  let m = @linalg.Matrix::new(2, 2)
  m.set((0, 0), 2.0)
  m.set((0, 1), 1.0)
  m.set((1, 0), 1.0)
  m.set((1, 1), 3.0)
  let sv = @linalg.SVD::new(m).singularValues()
  num(sv[0] + sv[1])
}

///|
fn case_neg_vol() -> String raise {
  num(@formulas.black_formula(@valuation.Call, 100.0, 100.0, -0.2))
}

///|
fn case_neg_strike() -> String raise {
  num(@formulas.black_formula(@valuation.Call, -100.0, 100.0, 0.2))
}

///|
fn case_nan_forward() -> String raise {
  num(@formulas.black_formula(@valuation.Call, 100.0, 0.0 / 0.0, 0.2))
}

///|
fn case_iv_below_intrinsic() -> String raise {
  // forward 120, strike 100, call price 5 < discounted intrinsic value 20
  num(
    @formulas.black_formula_implied_std_dev(@valuation.Call, 100.0, 120.0, 5.0),
  )
}

///|
fn case_invalid_date() -> String raise {
  let d = @time.Date::new(2026, 2, 30)
  "ok \{d}"
}

///|
fn case_serial_out_of_range() -> String raise {
  let d = @time.Date::from_serial(-5)
  "ok \{d}"
}

///|
fn case_add_days_overflow() -> String raise {
  let d = @time.Date::new(2026, 1, 15).add_days(2_000_000_000)
  "ok \{d}"
}

///|
fn case_curve_empty() -> String raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  let curve = @piecewise.PiecewiseYieldCurve::new(
    today,
    helpers,
    dc365(),
    traits=Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  let ts : &@yield.YieldTermStructure = curve
  num(@yield.YieldTermStructure::discount(ts, today.add_days(365)))
}

///|
fn one_helper_curve() -> &@yield.YieldTermStructure raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let depo = @helpers.DepositRateHelper::new(
    @quotes.Value(0.03385),
    @time.Period::new(6, @time.Months),
    2,
    calendar,
    @time.ModifiedFollowing,
    true,
    @daycounters.Actual360::new().to_day_counter(),
  )
  let helpers : Array[&@termstructures.BootstrapHelper] = [depo]
  let curve = @piecewise.PiecewiseYieldCurve::new(
    today,
    helpers,
    dc365(),
    traits=Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  let ts : &@yield.YieldTermStructure = curve
  ts
}

///|
fn case_curve_past_max_date() -> String raise {
  let ts = one_helper_curve()
  num(
    @yield.YieldTermStructure::discount(
      ts,
      @time.Date::new(2026, 1, 15).add_days(3650),
    ),
  )
}

///|
fn case_curve_before_reference() -> String raise {
  let ts = one_helper_curve()
  num(
    @yield.YieldTermStructure::discount(
      ts,
      @time.Date::new(2026, 1, 15).add_days(-30),
    ),
  )
}

///|
fn case_expired_option() -> String raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let dc = dc365()
  let rf : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.05, dc,
  )
  let div : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.02, dc,
  )
  let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today, calendar, 0.25, dc,
  )
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    link_handle(c => @observe.Observable::node(c), div),
    link_handle(c => @observe.Observable::node(c), rf),
    link_handle(c => @observe.Observable::node(c), vol),
  )
  // expiry 2025-12-31 is before the evaluation date 2026-01-15
  let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
    @time.Date::new(2025, 12, 31),
  )
  let option = @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
    exercise,
  )
  option.set_pricing_engine(
    @vanilla_analytic.AnalyticEuropeanEngine::new(process),
  )
  num(@valuation.Instrument::npv(option))
}

///|
fn case_matrix_get_checked() -> String raise {
  let m = @linalg.Matrix::new(2, 2)
  num(m.get_checked(5, 5))
}

///|
fn case_array_get_checked() -> String raise {
  let a = @linalg.QlArray::new(3)
  num(a.get_checked(10))
}

// The two raw accessors below index with plain bounds checks.  In MoonBit an
// out-of-range index is a deterministic trap (process exits with an error),
// never a read of neighbouring memory.

///|
fn case_array_raw_oob() -> String raise {
  let a = @linalg.QlArray::new(3)
  num(a.at(1000000))
}

///|
fn case_matrix_raw_oob() -> String raise {
  let m = @linalg.Matrix::new(2, 2)
  num(m.at((1000, 1000)))
}

///|
fn cases() -> Array[(String, () -> String raise)] {
  [
    ("bs_ok", case_bs_ok),
    ("svd_temporary", case_svd_temporary),
    ("neg_vol", case_neg_vol),
    ("neg_strike", case_neg_strike),
    ("nan_forward", case_nan_forward),
    ("iv_below_intrinsic", case_iv_below_intrinsic),
    ("invalid_date", case_invalid_date),
    ("serial_out_of_range", case_serial_out_of_range),
    ("add_days_overflow", case_add_days_overflow),
    ("curve_empty", case_curve_empty),
    ("curve_past_max_date", case_curve_past_max_date),
    ("curve_before_reference", case_curve_before_reference),
    ("expired_option", case_expired_option),
    ("matrix_get_checked", case_matrix_get_checked),
    ("array_get_checked", case_array_get_checked),
  ]
}

///|
fn risky_cases() -> Array[(String, () -> String raise)] {
  [
    ("array_raw_oob", case_array_raw_oob),
    ("matrix_raw_oob", case_matrix_raw_oob),
  ]
}

///|
fn main {
  let args = @env.args()
  let mut ran = false
  for entry in risky_cases() {
    if args.contains(entry.0) {
      ran = true
      println("CASE\t\{entry.0}\t\{attempt(entry.1)}")
    }
  }
  if ran {
    return
  }
  let named = cases().filter(entry => args.contains(entry.0))
  for entry in cases() {
    if named.length() == 0 || args.contains(entry.0) {
      println("CASE\t\{entry.0}\t\{attempt(entry.1)}")
    }
  }
}
