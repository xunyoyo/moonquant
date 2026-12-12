// Port of QuantLib v1.44 Examples/EquityOption/EquityOption.cpp
// (StatPro Italia srl, 2005-2009; see THIRD_PARTY_NOTICES.md).
//
// Prices a 1-year put (S = 36, K = 40, r = 6%, q = 0%, sigma = 20%) with a
// number of engines and prints one table row per method, like the original.
// Rows for engines that moonquant has not ported yet print N/A everywhere;
// see REFERENCE.md next to this file.

///|
/// Fixed-point decimal text of `value` with `digits` decimals, like C++
/// `std::fixed << std::setprecision(digits)`.
fn fixed(value : Double, digits : Int32) -> String {
  let mut scale = 1.0
  for _ in 0..<digits {
    scale = scale * 10.0
  }
  let negative = value < 0.0
  let scaled = ((if negative { -value } else { value }) * scale + 0.5).floor()
  let n = scaled.to_int64()
  let whole = n / scale.to_int64()
  let frac = (n % scale.to_int64()).to_string().pad_start(digits, '0')
  (if negative && n != 0L { "-" } else { "" }) + whole.to_string() + "." + frac
}

///|
/// Left-aligned, space-padded column (C++ `setw(w) << std::left`).
fn cell(text : String, width : Int32) -> String {
  text.pad_end(width, ' ')
}

///|
fn value_cell(value : Double?) -> String {
  match value {
    Some(v) => cell(fixed(v, 6), 14)
    None => cell("N/A", 14)
  }
}

///|
/// One line of the result table; `None` prints as N/A.
struct Row {
  name : String
  european : Double?
  bermudan : Double?
  american : Double?
}

///|
fn Row::format(self : Row) -> String {
  cell(self.name, 35) +
  value_cell(self.european) +
  value_cell(self.bermudan) +
  value_cell(self.american)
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
fn yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  link_handle(c => @observe.Observable::node(c), curve)
}

///|
fn vol_handle(
  curve : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  link_handle(c => @observe.Observable::node(c), curve)
}

///|
fn npv(option : @options.VanillaOption) -> Double raise {
  @valuation.Instrument::npv(option)
}

// Inputs of the example (EquityOption.cpp lines 59-66).

///|
let underlying : Double = 36.0

///|
let strike : Double = 40.0

///|
let dividend_yield : Double = 0.00

///|
let risk_free_rate : Double = 0.06

///|
let volatility : Double = 0.20

///|
fn main {
  try {
    println("")
    let maturity = @time.Date::new(1999, 5, 17)
    println("Option type = \{@valuation.Put}")
    println("Maturity = \{maturity}")
    println("Underlying price = 36")
    println("Strike = 40")
    println("Risk-free interest rate = \{@base.rate(risk_free_rate)}")
    println("Dividend yield = \{@base.rate(dividend_yield)}")
    println("Volatility = \{@base.volatility(volatility)}")
    println("")
    println("")

    // write column headings
    println(
      cell("Method", 35) +
      cell("European", 14) +
      cell("Bermudan", 14) +
      cell("American", 14),
    )
    for row in compute_rows() {
      println(row.format())
    }
  } catch {
    e => {
      println("error: \{e}")
      panic()
    }
  } noraise {
    _ => ()
  }
}

///|
/// Prices every row of the table, in the order of the original example.
fn compute_rows() -> Array[Row] raise {
  let rows : Array[Row] = []
  fn record(
    name : String,
    european : Double?,
    bermudan : Double?,
    american : Double?,
  ) -> Unit {
    rows.push({ name, european, bermudan, american, })
  }

  // set up dates
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let todays_date = @time.Date::new(1998, 5, 15)
  let settlement_date = @time.Date::new(1998, 5, 17)
  @observe.Settings::set(evaluation_date=Some(todays_date))

  // our options
  let option_type = @valuation.Put
  let maturity = @time.Date::new(1999, 5, 17)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()

  let exercise_dates : Array[@time.Date] = []
  for i in 1..<=4 {
    exercise_dates.push(
      settlement_date.add_period(@time.Period::new(3 * i, @time.Months)),
    )
  }

  let european_exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
    maturity,
  )
  let bermudan_exercise : &@valuation.Exercise = @valuation.BermudanExercise::new(
    exercise_dates,
  )
  let american_exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
    settlement_date, maturity,
  )

  let underlying_h = @quotes.make_quote_handle(underlying)

  // bootstrap the yield/dividend/vol curves
  let flat_term_structure = yield_handle(
    @yield.FlatForward::with_rate(settlement_date, risk_free_rate, day_counter),
  )
  let flat_dividend_ts = yield_handle(
    @yield.FlatForward::with_rate(settlement_date, dividend_yield, day_counter),
  )
  let flat_vol_ts = vol_handle(
    @equityfx.BlackConstantVol::new(
      settlement_date, calendar, volatility, day_counter,
    ),
  )
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  let bsm_process = @equity.GeneralizedBlackScholesProcess::new(
    underlying_h, flat_dividend_ts, flat_term_structure, flat_vol_ts,
  )

  // options
  let european_option = @options.VanillaOption::new(payoff, european_exercise)
  let bermudan_option = @options.VanillaOption::new(payoff, bermudan_exercise)
  let american_option = @options.VanillaOption::new(payoff, american_exercise)

  // Analytic formulas:

  // Black-Scholes for European
  european_option.set_pricing_engine(
    @vanilla_analytic.AnalyticEuropeanEngine::new(bsm_process),
  )
  record("Black-Scholes", Some(npv(european_option)), None, None)

  // Vasicek rates model for European
  let a = 0.3
  let b = 0.3
  let sigma_r = 0.15
  let risk_premium = 0.0
  let correlation = 0.5
  let vasicek_process = @onefactormodels.Vasicek::new(
    r0=risk_free_rate,
    a~,
    b~,
    sigma=sigma_r,
    lambda=risk_premium,
  )
  european_option.set_pricing_engine(
    @vanilla_analytic.AnalyticBlackVasicekEngine::new(
      bsm_process, vasicek_process, correlation,
    ),
  )
  record("Black Vasicek Model", Some(npv(european_option)), None, None)

  // semi-analytic Heston for European
  let heston_process = @heston.HestonProcess::new(
    flat_term_structure,
    flat_dividend_ts,
    underlying_h,
    volatility * volatility,
    1.0,
    volatility * volatility,
    0.001,
    0.0,
  )
  let heston_model = @equity_models.HestonModel::new(heston_process)
  european_option.set_pricing_engine(
    @heston_engine.AnalyticHestonEngine::new(heston_model),
  )
  record("Heston semi-analytic", Some(npv(european_option)), None, None)

  // semi-analytic Bates for European
  let bates_process = @heston.BatesProcess::new(
    flat_term_structure,
    flat_dividend_ts,
    underlying_h,
    volatility * volatility,
    1.0,
    volatility * volatility,
    0.001,
    0.0,
    1.0e-14,
    1.0e-14,
    1.0e-14,
  )
  let bates_model = @equity_models.BatesModel::new(bates_process)
  european_option.set_pricing_engine(
    @heston_engine.BatesEngine::new(bates_model),
  )
  record("Bates semi-analytic", Some(npv(european_option)), None, None)

  // Barone-Adesi and Whaley approximation for American
  american_option.set_pricing_engine(
    @vanilla_american_approx.BaroneAdesiWhaleyApproximationEngine::new(
      bsm_process,
    ),
  )
  record("Barone-Adesi/Whaley", None, None, Some(npv(american_option)))

  // Bjerksund and Stensland approximation for American
  american_option.set_pricing_engine(
    @vanilla_american_approx.BjerksundStenslandApproximationEngine::new(
      bsm_process,
    ),
  )
  record("Bjerksund/Stensland", None, None, Some(npv(american_option)))

  // QD+ fixed-point engine for American: QdFpAmericanEngine is not ported.
  record("QD+ fixed-point (fast)", None, None, None)
  record("QD+ fixed-point (accurate)", None, None, None)
  record("QD+ fixed-point (high precision)", None, None, None)

  // Integral
  european_option.set_pricing_engine(
    @vanilla_analytic.IntegralEngine::new(bsm_process),
  )
  record("Integral", Some(npv(european_option)), None, None)

  // Finite differences
  let mut time_steps = 801
  let fd_engine = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
    bsm_process,
    t_grid=time_steps,
    x_grid=time_steps - 1,
  )
  european_option.set_pricing_engine(fd_engine)
  bermudan_option.set_pricing_engine(fd_engine)
  american_option.set_pricing_engine(fd_engine)
  record(
    "Finite differences",
    Some(npv(european_option)),
    Some(npv(bermudan_option)),
    Some(npv(american_option)),
  )

  // Binomial methods
  fn binomial_row(
    name : String,
    tree : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError,
  ) -> Unit raise {
    let engine = @vanilla_pde_lattice.BinomialVanillaEngine::new(
      bsm_process, time_steps, tree,
    )
    european_option.set_pricing_engine(engine)
    bermudan_option.set_pricing_engine(engine)
    american_option.set_pricing_engine(engine)
    record(
      name,
      Some(npv(european_option)),
      Some(npv(bermudan_option)),
      Some(npv(american_option)),
    )
  }

  binomial_row("Binomial Jarrow-Rudd", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.JarrowRudd::new(
      p, t, n, k,
    )
    tree
  })
  binomial_row("Binomial Cox-Ross-Rubinstein", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.CoxRossRubinstein::new(
      p, t, n, k,
    )
    tree
  })
  binomial_row("Additive equiprobabilities", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.AdditiveEQPBinomialTree::new(
      p, t, n, k,
    )
    tree
  })
  binomial_row("Binomial Trigeorgis", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.Trigeorgis::new(
      p, t, n, k,
    )
    tree
  })
  binomial_row("Binomial Tian", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.Tian::new(
      p, t, n, k,
    )
    tree
  })
  binomial_row("Binomial Leisen-Reimer", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.LeisenReimer::new(
      p, t, n, k,
    )
    tree
  })
  binomial_row("Binomial Joshi", (p, t, n, k) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.Joshi4::new(
      p, t, n, k,
    )
    tree
  })

  // Monte Carlo Method: MC (crude)
  time_steps = 1
  let mc_seed : UInt64 = 42
  let mc_engine1 = @vanilla_mc.MakeMCEuropeanEngine::new(bsm_process)
    .with_steps(time_steps)
    .with_absolute_tolerance(0.02)
    .with_seed(mc_seed)
    .operator()
  european_option.set_pricing_engine(mc_engine1)
  record("MC (crude)", Some(npv(european_option)), None, None)

  // Monte Carlo Method: QMC (Sobol)
  let n_samples = 32768 // 2^15
  let mc_engine2 = @vanilla_mc.MakeMCEuropeanEngine::new(bsm_process)
    .with_low_discrepancy()
    .with_steps(time_steps)
    .with_samples(n_samples)
    .operator()
  european_option.set_pricing_engine(mc_engine2)
  record("QMC (Sobol)", Some(npv(european_option)), None, None)

  // Monte Carlo Method: MC (Longstaff Schwartz)
  let mc_engine3 = @vanilla_mc.MakeMCAmericanEngine::new(bsm_process)
    .withSteps(100)
    .withAntitheticVariate()
    .withCalibrationSamples(4096)
    .withAbsoluteTolerance(0.02)
    .withSeed(mc_seed)
    .operator()
  american_option.set_pricing_engine(mc_engine3)
  record("MC (Longstaff Schwartz)", None, None, Some(npv(american_option)))
  rows
}
