// Port of QuantLib v1.44 Examples/Bonds/Bonds.cpp (Copyright (C) 2008 Florent
// Grenier, QuantLib license). See THIRD_PARTY_NOTICES.md and REFERENCE.md.
//
// Sets up two bootstrapped curves (a bond-implied discounting curve and a
// deposit/swap Euribor forecasting curve), then prices a zero coupon bond, a
// fixed rate bond and a floating rate bond, and finally does the yield <->
// price round trip on the floating rate bond.

///|
/// Everything the C++ example prints, kept as numbers so that tests can assert
/// on them. `None` stands for the "N/A" entries of the zero coupon column.
struct BondColumn {
  npv : Double
  clean_price : Double
  dirty_price : Double
  accrued : Double
  previous_coupon : Double?
  next_coupon : Double?
  yield_ : Double
}

///|
struct BondsResult {
  today : @time.Date
  settlement : @time.Date
  bond_curve_nodes : Array[(@time.Date, Double)]
  depo_swap_curve_nodes : Array[(@time.Date, Double)]
  zero_coupon : BondColumn
  fixed : BondColumn
  floating : BondColumn
  yield_to_clean_price : Double
  clean_price_to_yield : Double
}

///|
fn column(
  bond : &@qlbonds.Bond,
  actual360 : @time.DayCounter,
  with_coupons~ : Bool,
) -> BondColumn raise Error {
  {
    npv: @valuation.Instrument::npv(bond),
    clean_price: bond.clean_price(),
    dirty_price: bond.dirty_price(),
    accrued: bond.accrued_amount(),
    previous_coupon: if with_coupons {
      Some(bond.previous_coupon_rate())
    } else {
      None
    },
    next_coupon: if with_coupons {
      Some(bond.next_coupon_rate())
    } else {
      None
    },
    yield_: bond.yield_rate(actual360, @curvebase.Compounded, @time.Annual),
  }
}

///|
fn compute() -> BondsResult raise Error {
  let calendar_impl : &@time.CalendarImpl = @calendars.TARGET::new()
  let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
  let settlement_date = @time.Date::new(2008, 9, 18)
  let settlement_days = 3
  let todays_date = calendar.advance(
    settlement_date,
    -settlement_days,
    @time.Days,
  )
  @observe.Settings::set(evaluation_date=Some(todays_date))

  // ---- BUILDING THE DISCOUNTING BOND CURVE ----
  let redemption = 100.0
  let issue_dates = [
    @time.Date::new(2005, 3, 15),
    @time.Date::new(2005, 6, 15),
    @time.Date::new(2006, 6, 30),
    @time.Date::new(2002, 11, 15),
    @time.Date::new(1987, 5, 15),
  ]
  let maturities = [
    @time.Date::new(2010, 8, 31),
    @time.Date::new(2011, 8, 31),
    @time.Date::new(2013, 8, 31),
    @time.Date::new(2018, 8, 15),
    @time.Date::new(2038, 5, 15),
  ]
  let coupon_rates = [0.02375, 0.04625, 0.03125, 0.04000, 0.04500]
  let market_quotes = [100.390625, 106.21875, 100.59375, 101.6875, 102.140625]
  let actual_actual_bond = @daycounters.ActualActual::new(@daycounters.Bond).to_day_counter()
  let bond_helpers : Array[&@termstructures.BootstrapHelper] = []
  for i in 0..<5 {
    let quote = @quotes.SimpleQuote::new(Some(market_quotes[i]))
    let schedule = @schedules.Schedule::new(
      issue_dates[i],
      maturities[i],
      @time.Period::from_frequency(@time.Semiannual),
      calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
    )
    bond_helpers.push(
      @helpers.FixedRateBondHelper::new(
        @quotes.quote_handle(quote),
        settlement_days,
        100.0,
        schedule,
        [coupon_rates[i]],
        actual_actual_bond,
        payment_convention=@time.Unadjusted,
        redemption~,
        issue_date=issue_dates[i],
      ),
    )
  }
  let term_structure_day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let bond_discounting_term_structure = @piecewise.PiecewiseYieldCurve::new(
    todays_date,
    bond_helpers,
    term_structure_day_counter,
    traits=Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )

  // ---- BUILDING THE EURIBOR FORECASTING CURVE ----
  let actual360 = @daycounters.Actual360::new().to_day_counter()
  let fixing_days = 2
  let d6m = @helpers.DepositRateHelper::new(
    @quotes.Value(0.03385),
    @time.Period::new(6, @time.Months),
    fixing_days,
    calendar,
    @time.ModifiedFollowing,
    true,
    actual360,
  )
  let thirty360_european = @daycounters.Thirty360::new(@daycounters.European).to_day_counter()
  let euribor_6m_for_swaps = @ibor.Euribor6M::new().as_ibor_index()
  let depo_swap_instruments : Array[&@termstructures.BootstrapHelper] = [d6m]
  for
    pair in [(2, 0.0295), (3, 0.0323), (5, 0.0359), (10, 0.0412), (15, 0.0433)] {
    let (years, rate) = pair
    depo_swap_instruments.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(rate),
        @time.Period::new(years, @time.Years),
        calendar,
        @time.Annual,
        @time.Unadjusted,
        thirty360_european,
        euribor_6m_for_swaps,
      ),
    )
  }
  let spot_date = calendar.advance(todays_date, fixing_days, @time.Days)
  let depo_swap_term_structure = @piecewise.PiecewiseYieldCurve::new(
    spot_date,
    depo_swap_instruments,
    term_structure_day_counter,
    traits=Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )

  // ---- PRICING ----
  let discounting_term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let forecasting_term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let face_amount = 100.0
  let bond_engine = @qlbonds.DiscountingBondEngine::new(
    discount_curve=discounting_term_structure,
  )

  // Zero coupon bond
  let zero_coupon_bond : &@qlbonds.Bond = @qlbonds.ZeroCouponBond::new(
    settlement_days,
    calendar,
    face_amount,
    @time.Date::new(2013, 8, 15),
    payment_convention=@time.Following,
    redemption=116.92,
    issue_date=@time.Date::new(2003, 8, 15),
  )
  @qlbonds.set_bond_pricing_engine(zero_coupon_bond, bond_engine)

  // Fixed 4.5% bond
  let fixed_bond_schedule = @schedules.Schedule::new(
    @time.Date::new(2007, 5, 15),
    @time.Date::new(2017, 5, 15),
    @time.Period::from_frequency(@time.Annual),
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let fixed_rate_bond : &@qlbonds.Bond = @qlbonds.FixedRateBond::new(
    settlement_days,
    face_amount,
    fixed_bond_schedule,
    [0.045],
    actual_actual_bond,
    payment_convention=@time.ModifiedFollowing,
    redemption=100.0,
    issue_date=@time.Date::new(2007, 5, 15),
  )
  @qlbonds.set_bond_pricing_engine(fixed_rate_bond, bond_engine)

  // Floating rate bond (6M Euribor + 0.1%)
  let euribor_6m = @ibor.Euribor::new(
    @time.Period::new(6, @time.Months),
    forwarding=forecasting_term_structure,
  ).as_ibor_index()
  @curvebase.Index::add_fixing(euribor_6m, @time.Date::new(2007, 10, 18), 0.026)
  @curvebase.Index::add_fixing(euribor_6m, @time.Date::new(2008, 4, 17), 0.028)
  let floating_bond_schedule = @schedules.Schedule::new(
    @time.Date::new(2005, 10, 21),
    @time.Date::new(2010, 10, 21),
    @time.Period::from_frequency(@time.Semiannual),
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Backward,
    true,
  )
  let floating_rate_bond : &@qlbonds.Bond = @qlbonds.FloatingRateBond::new(
    settlement_days,
    face_amount,
    floating_bond_schedule,
    euribor_6m,
    actual360,
    payment_convention=@time.ModifiedFollowing,
    fixing_days=2,
    gearings=[1.0],
    spreads=[0.001],
    caps=[],
    floors=[],
    in_arrears=false,
    redemption=100.0,
    issue_date=@time.Date::new(2005, 10, 21),
  )
  @qlbonds.set_bond_pricing_engine(floating_rate_bond, bond_engine)

  // Coupon pricer with zero optionlet volatility
  let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  vol.link_to(
    Some(
      @optionlet.ConstantOptionletVolatility::with_settlement_days(
        settlement_days,
        calendar,
        @time.ModifiedFollowing,
        0.0,
        term_structure_day_counter,
      ),
    ),
  )
  let pricer = @coupons_swaps.BlackIborCouponPricer::new(volatility=vol)
  @coupons_swaps.setCouponPricer(floating_rate_bond.cashflows(), pricer)

  forecasting_term_structure.link_to(Some(depo_swap_term_structure))
  discounting_term_structure.link_to(Some(bond_discounting_term_structure))

  let zero_coupon = column(zero_coupon_bond, actual360, with_coupons=false)
  let fixed = column(fixed_rate_bond, actual360, with_coupons=true)
  let floating = column(floating_rate_bond, actual360, with_coupons=true)

  // Other computations (floating rate bond)
  let floating_yield = floating_rate_bond.yield_rate(
    actual360,
    @curvebase.Compounded,
    @time.Annual,
  )
  let yield_to_clean_price = floating_rate_bond.clean_price_with_rate(
    floating_yield,
    actual360,
    @curvebase.Compounded,
    @time.Annual,
    settlement_date~,
  )
  let clean_price_to_yield = floating_rate_bond.yield_from_price(
    @qlbonds.BondPrice::new(floating_rate_bond.clean_price(), @qlbonds.Clean),
    actual360,
    @curvebase.Compounded,
    @time.Annual,
    settlement_date~,
  )
  {
    today: todays_date,
    settlement: settlement_date,
    bond_curve_nodes: bond_discounting_term_structure.nodes(),
    depo_swap_curve_nodes: depo_swap_term_structure.nodes(),
    zero_coupon,
    fixed,
    floating,
    yield_to_clean_price,
    clean_price_to_yield,
  }
}

///|
/// Fixed-point formatting with `digits` decimals (half away from zero), like
/// `std::fixed << std::setprecision(digits)`.
fn fixed_str(x : Double, digits : Int32) -> String {
  let mut scale = 1.0
  for _ in 0..<digits {
    scale = scale * 10.0
  }
  let negative = x < 0.0
  let scaled = ((if negative { -x } else { x }) * scale + 0.5).floor()
  let n = scaled.to_int64()
  let s = scale.to_int64()
  let int_part = n / s
  let frac_part = (n % s).to_string()
  let mut frac = frac_part
  while frac.length() < digits {
    frac = "0" + frac
  }
  let sign = if negative && n != 0L { "-" } else { "" }
  if digits == 0 {
    sign + int_part.to_string()
  } else {
    sign + int_part.to_string() + "." + frac
  }
}

///|
/// Right-aligned in a field of `width` characters (`std::setw`).
fn setw(s : String, width : Int32) -> String {
  let mut out = s
  while out.length() < width {
    out = " " + out
  }
  out
}

///|
/// `io::rate`: a fraction printed as a percentage with two decimals.
fn rate_str(r : Double) -> String {
  fixed_str(r * 100.0, 2) + " %"
}

///|
fn opt_rate_str(r : Double?) -> String {
  match r {
    Some(v) => rate_str(v)
    None => "N/A"
  }
}

///|
fn report(r : BondsResult) -> Unit {
  println("")
  println("Today: \{r.today.weekday()}, \{r.today}")
  println("Settlement date: \{r.settlement.weekday()}, \{r.settlement}")
  println("")
  let w0 = 18
  let w1 = 10
  let w2 = 10
  let w3 = 10
  println(
    setw("                 ", w0) +
    setw("ZC", w1) +
    setw("Fixed", w2) +
    setw("Floating", w3),
  )
  let rule = "-".repeat(w0 + w1 + w2 + w3)
  println(rule)
  fn row(label : String, a : String, b : String, c : String) {
    println(setw(label, w0) + setw(a, w1) + setw(b, w2) + setw(c, w3))
  }

  let z = r.zero_coupon
  let f = r.fixed
  let fl = r.floating
  row(
    "Net present value",
    fixed_str(z.npv, 2),
    fixed_str(f.npv, 2),
    fixed_str(fl.npv, 2),
  )
  row(
    "Clean price",
    fixed_str(z.clean_price, 2),
    fixed_str(f.clean_price, 2),
    fixed_str(fl.clean_price, 2),
  )
  row(
    "Dirty price",
    fixed_str(z.dirty_price, 2),
    fixed_str(f.dirty_price, 2),
    fixed_str(fl.dirty_price, 2),
  )
  row(
    "Accrued coupon",
    fixed_str(z.accrued, 2),
    fixed_str(f.accrued, 2),
    fixed_str(fl.accrued, 2),
  )
  row(
    "Previous coupon",
    "N/A",
    opt_rate_str(f.previous_coupon),
    opt_rate_str(fl.previous_coupon),
  )
  row(
    "Next coupon",
    "N/A",
    opt_rate_str(f.next_coupon),
    opt_rate_str(fl.next_coupon),
  )
  row("Yield", rate_str(z.yield_), rate_str(f.yield_), rate_str(fl.yield_))
  println("")
  println("Sample indirect computations (for the floating rate bond): ")
  println(rule)
  println("Yield to Clean Price: \{fixed_str(r.yield_to_clean_price, 2)}")
  println("Clean Price to Yield: \{rate_str(r.clean_price_to_yield)}")
  println("")
}

///|
/// Full-precision dump used for the comparison against QuantLib-Python (see
/// REFERENCE.md). One `key value` pair per line, shortest round-trip doubles.
fn dump(r : BondsResult) -> Unit {
  println("---- full precision (for REFERENCE.md) ----")
  println("today \{r.today.serial_number()}")
  println("settlement \{r.settlement.serial_number()}")
  for node in r.bond_curve_nodes {
    println("bondcurve.node \{node.0.serial_number()} \{node.1}")
  }
  for node in r.depo_swap_curve_nodes {
    println("deposwapcurve.node \{node.0.serial_number()} \{node.1}")
  }
  for
    pair in [
      ("zc", r.zero_coupon),
      ("fixed", r.fixed),
      ("floating", r.floating),
    ] {
    let (name, c) = pair
    println("\{name}.npv \{c.npv}")
    println("\{name}.clean \{c.clean_price}")
    println("\{name}.dirty \{c.dirty_price}")
    println("\{name}.accrued \{c.accrued}")
    if c.previous_coupon is Some(p) {
      println("\{name}.prevcoupon \{p}")
    }
    if c.next_coupon is Some(n) {
      println("\{name}.nextcoupon \{n}")
    }
    println("\{name}.yield \{c.yield_}")
  }
  println("floating.yield_to_clean \{r.yield_to_clean_price}")
  println("floating.clean_to_yield \{r.clean_price_to_yield}")
}

///|
fn main {
  try compute() catch {
    err => {
      println("error: \{err}")
      abort("bonds example failed")
    }
  } noraise {
    r => {
      report(r)
      dump(r)
    }
  }
}
