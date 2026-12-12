// Ported from QuantLib v1.44 ql/pricingengines/futures/discountingperpetualfuturesengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/futures/discountingperpetualfuturesengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Hiroto Ogawa

///|
#derive(Eq)
pub(all) enum InterpolationType {
  PiecewiseConstant
  Linear
  CubicSpline
}

///|
pub struct DiscountingPerpetualFuturesEngine {
  priv core_ : @valuation.GenericEngine[
    @options.PerpetualFuturesArguments,
    @valuation.InstrumentResults,
  ]
  priv domestic_discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv foreign_discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv asset_spot_ : @observe.Handle[&@quotes.Quote]
  priv funding_times_ : Array[Double]
  priv funding_rates_ : Array[Double]
  priv interest_rate_diffs_ : Array[Double]
  priv funding_interp_type_ : InterpolationType
  priv max_t_ : Double
}

///|
pub fn DiscountingPerpetualFuturesEngine::new(
  domestic_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  foreign_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  asset_spot : @observe.Handle[&@quotes.Quote],
  funding_times : Array[Double],
  funding_rates : Array[Double],
  interest_rate_diffs : Array[Double],
  funding_interp_type~ : InterpolationType = PiecewiseConstant,
  max_t~ : Double = 60.0,
) -> Self raise @base.QlError {
  @base.ql_require(funding_times.length() > 0, "fundingTimes is empty")
  @base.ql_require(funding_rates.length() > 0, "fundingRates is empty")
  @base.ql_require(
    interest_rate_diffs.length() > 0,
    "interestRateDiffs is empty",
  )
  @base.ql_require(
    funding_times.length() == funding_rates.length(),
    "fundingTimes and fundingRates must have the same size.",
  )
  @base.ql_require(
    funding_times.length() == interest_rate_diffs.length(),
    "fundingTimes and interestRateDiffs must have the same size.",
  )
  let core = @valuation.GenericEngine::new(
    @options.PerpetualFuturesArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  @observe.Node::register_with_observables(
    @observe.Observable::node(core),
    @observe.Observable::node(domestic_discount_curve),
  )
  @observe.Node::register_with_observables(
    @observe.Observable::node(core),
    @observe.Observable::node(foreign_discount_curve),
  )
  @observe.Node::register_with_observables(
    @observe.Observable::node(core),
    @observe.Observable::node(asset_spot),
  )
  {
    core_: core,
    domestic_discount_curve_: domestic_discount_curve,
    foreign_discount_curve_: foreign_discount_curve,
    asset_spot_: asset_spot,
    funding_times_: funding_times.copy(),
    funding_rates_: funding_rates.copy(),
    interest_rate_diffs_: interest_rate_diffs.copy(),
    funding_interp_type_: funding_interp_type,
    max_t_: max_t,
  }
}

///|
pub fn DiscountingPerpetualFuturesEngine::domesticDiscountCurve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.domestic_discount_curve_
}

///|
pub fn DiscountingPerpetualFuturesEngine::foreignDiscountCurve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.foreign_discount_curve_
}

///|
pub fn DiscountingPerpetualFuturesEngine::assetSpot(
  self : Self,
) -> @observe.Handle[&@quotes.Quote] {
  self.asset_spot_
}

///|
pub fn DiscountingPerpetualFuturesEngine::fundingTimes(
  self : Self,
) -> Array[Double] {
  self.funding_times_.copy()
}

///|
pub fn DiscountingPerpetualFuturesEngine::fundingRates(
  self : Self,
) -> Array[Double] {
  self.funding_rates_.copy()
}

///|
pub fn DiscountingPerpetualFuturesEngine::interestRateDiffs(
  self : Self,
) -> Array[Double] {
  self.interest_rate_diffs_.copy()
}

///|
fn DiscountingPerpetualFuturesEngine::select_interpolation(
  self : Self,
  times : Array[Double],
  values : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  match self.funding_interp_type_ {
    PiecewiseConstant =>
      @interpolations.BackwardFlatInterpolation::new(times, values)
    Linear => @interpolations.LinearInterpolation::new(times, values)
    CubicSpline => @interpolations.CubicNaturalSpline::new(times, values)
  }
}

///|
pub impl @observe.Observable for DiscountingPerpetualFuturesEngine with fn node(
  self,
) {
  @observe.Observable::node(self.core_)
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingPerpetualFuturesEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core_)
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingPerpetualFuturesEngine with fn calculate(
  self,
) raise {
  let domestic_handle = self.domestic_discount_curve_
  let foreign_handle = self.foreign_discount_curve_
  let spot_handle = self.asset_spot_
  @base.ql_require(
    !domestic_handle.empty(),
    "domestic discounting term structure handle is empty",
  )
  @base.ql_require(
    !foreign_handle.empty(),
    "foreign discounting term structure handle is empty",
  )
  @base.ql_require(!spot_handle.empty(), "asset spot handle is empty")
  let domestic_curve = domestic_handle.get()
  let foreign_curve = foreign_handle.get()
  let arguments = @valuation.GenericEngine::get_arguments(self.core_)
  let results = @valuation.GenericEngine::get_results(self.core_)
  results.set_values(value=0.0)
  @base.ql_require(
    arguments.payoff_type is Some(@options.Linear | @options.Inverse),
    "Only Linear and Inverse payoffs are supported in DiscountingPerpetualFuturesEngine",
  )
  let payoff_type = arguments.payoff_type.unwrap()
  let (effective_domestic_curve, effective_foreign_curve) = match payoff_type {
    @options.Linear => (domestic_curve, foreign_curve)
    @options.Inverse => (foreign_curve, domestic_curve)
    _ => @base.ql_fail("unsupported payoff type")
  }
  let funding_frequency = arguments.funding_frequency.unwrap()
  let reference_date = @observe.Settings::current().evaluation_date().unwrap()
  let day_counter = arguments.day_counter.unwrap()
  let calendar = arguments.calendar.unwrap()
  let funding_rate_interp = self.select_interpolation(
    self.funding_times_,
    self.funding_rates_,
  )
  funding_rate_interp.enable_extrapolation()
  @base.ql_require(
    funding_rate_interp.call(funding_rate_interp.x_max()) > 0.0,
    "fundingRate at max time is negative. Because the last funding rate is flatly extrapolated, integral diverges.",
  )
  let interest_rate_diff_interp = self.select_interpolation(
    self.funding_times_,
    self.interest_rate_diffs_,
  )
  interest_rate_diff_interp.enable_extrapolation()
  let mut factor = 0.0
  if funding_frequency.length() > 0 {
    let time_grid : Array[Double] = []
    let mut grid_time = 0.0
    while grid_time < self.max_t_ {
      time_grid.push(grid_time)
      let date = @daycounters.year_fraction_to_date(
        day_counter, reference_date, grid_time,
      )
      let start_of_year = @time.Date::new(date.year(), 1, 1)
      let end_of_year = @time.Date::new(date.year() + 1, 1, 1)
      let days_in_year = day_counter
        .day_count(start_of_year, end_of_year)
        .to_double()
      match funding_frequency.units() {
        @time.Years => grid_time += funding_frequency.length().to_double()
        @time.Months =>
          grid_time += funding_frequency.length().to_double() / 12.0
        @time.Weeks | @time.Days => {
          let next_date = calendar.advance(
            date,
            funding_frequency.length(),
            funding_frequency.units(),
          )
          grid_time = day_counter.year_fraction(reference_date, next_date)
        }
        @time.Hours =>
          grid_time += funding_frequency.length().to_double() /
            days_in_year /
            24.0
        @time.Minutes =>
          grid_time += funding_frequency.length().to_double() /
            days_in_year /
            1440.0
        @time.Seconds =>
          grid_time += funding_frequency.length().to_double() /
            days_in_year /
            86400.0
        @time.Milliseconds =>
          grid_time += funding_frequency.length().to_double() /
            days_in_year /
            86400000.0
        @time.Microseconds =>
          grid_time += funding_frequency.length().to_double() /
            days_in_year /
            86400000000.0
      }
    }
    let funding_rate_grid : Array[Double] = []
    let interest_rate_diff_grid : Array[Double] = []
    for time in time_grid {
      funding_rate_grid.push(funding_rate_interp.call(time))
      interest_rate_diff_grid.push(interest_rate_diff_interp.call(time))
    }
    if arguments.funding_type is Some(@options.FundingWithCurrentSpot) {
      let mut ratio = 1.0
      for i in 0..<(time_grid.length() - 1) {
        let time = time_grid[i]
        let next_time = time_grid[i + 1]
        ratio = effective_foreign_curve.discount_time(next_time) /
          effective_foreign_curve.discount_time(time) /
          effective_domestic_curve.discount_time(next_time) *
          effective_domestic_curve.discount_time(time)
        funding_rate_grid[i] *= ratio
        interest_rate_diff_grid[i] *= ratio
      }
      let last_index = time_grid.length() - 1
      funding_rate_grid[last_index] *= ratio
      interest_rate_diff_grid[last_index] *= ratio
    }
    let product_ir_diff = fn(index : Int32) {
      let mut product = 1.0
      for j in 0..<=index {
        product /= 1.0 + funding_rate_grid[j]
      }
      product
    }
    let mut sum = 0.0
    for i in 0..<(time_grid.length() - 1) {
      let time = time_grid[i]
      sum += product_ir_diff(i) *
        (funding_rate_grid[i] - interest_rate_diff_grid[i]) *
        effective_foreign_curve.discount_time(time) /
        effective_domestic_curve.discount_time(time)
    }
    let last_index = time_grid.length() - 1
    let last_time = time_grid[last_index]
    let product_ir_diff_last = product_ir_diff(last_index)
    let funding_rate_last = funding_rate_grid[last_index]
    let interest_rate_diff_last = interest_rate_diff_grid[last_index]
    let domestic_rate_last = effective_domestic_curve
      .forward_rate_times(
        last_time,
        last_time,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    let foreign_rate_last = effective_foreign_curve
      .forward_rate_times(
        last_time,
        last_time,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    let last_term = product_ir_diff_last *
      (funding_rate_last - interest_rate_diff_last) *
      effective_foreign_curve.discount_time(last_time) /
      effective_domestic_curve.discount_time(last_time)
    let time_step = (time_grid[last_index] - time_grid[0]) /
      (time_grid.length() - 1).to_double()
    let tail_ratio = 1.0 /
      (1.0 + funding_rate_last) *
      @math.exp(-time_step * (foreign_rate_last - domestic_rate_last))
    sum += last_term / (1.0 - tail_ratio)
    factor = sum
  } else {
    let integrator = @integrals.TrapezoidIntegral::new(
      1.0e-6,
      30,
      @integrals.Default::new(),
    )
    let funding_rate_x_max = funding_rate_interp.x_max()
    let exp_ir_diff = fn(time : Double) raise {
      if time < funding_rate_x_max {
        @math.exp(
          -@integrals.Integrator::integrate(
            integrator,
            fn(x) raise { funding_rate_interp.call(x) },
            0.0,
            time,
          ),
        )
      } else {
        @math.exp(
          -@integrals.Integrator::integrate(
            integrator,
            fn(x) raise { funding_rate_interp.call(x) },
            0.0,
            funding_rate_x_max,
          ) -
          funding_rate_interp.call(funding_rate_x_max) *
          (time - funding_rate_x_max),
        )
      }
    }
    let integrand = fn(time : Double) raise {
      (funding_rate_interp.call(time) - interest_rate_diff_interp.call(time)) *
      exp_ir_diff(time) *
      effective_foreign_curve.discount_time(time) /
      effective_domestic_curve.discount_time(time)
    }
    factor = @integrals.Integrator::integrate(
      integrator,
      integrand,
      0.0,
      self.max_t_,
    )
    let funding_rate_last = funding_rate_interp.call(self.max_t_)
    let interest_rate_diff_last = interest_rate_diff_interp.call(self.max_t_)
    let exp_ir_diff_last = exp_ir_diff(self.max_t_)
    let domestic_rate_last = effective_domestic_curve
      .forward_rate_times(
        self.max_t_,
        self.max_t_,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    let foreign_rate_last = effective_foreign_curve
      .forward_rate_times(
        self.max_t_,
        self.max_t_,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    let tail_ratio = funding_rate_last + foreign_rate_last - domestic_rate_last
    factor += (funding_rate_last - interest_rate_diff_last) *
      exp_ir_diff_last *
      effective_foreign_curve.discount_time(self.max_t_) /
      effective_domestic_curve.discount_time(self.max_t_) /
      tail_ratio
  }
  let spot = spot_handle.get()
  let spot_value = @quotes.Quote::value(spot)
  match payoff_type {
    @options.Linear => results.set_values(value=spot_value * factor)
    @options.Inverse => results.set_values(value=spot_value / factor)
    _ => @base.ql_fail("unsupported payoff type")
  }
}

///|
pub impl @options.PerpetualFuturesEngine for DiscountingPerpetualFuturesEngine with fn core(
  self,
) {
  self.core_
}
