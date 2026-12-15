// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1dfloatfloatswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1dfloatfloatswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2015 Peter Caspers

///|
/// One-factor Gaussian model engine for float-float swaptions.
pub struct Gaussian1dFloatFloatSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    &@gaussian.Gaussian1dModel,
    FloatFloatSwaptionArguments,
    @valuation.InstrumentResults,
  ]
  priv basket_base : BasketGeneratingEngineBase
  priv integration_points : Int32
  priv std_devs : Double
  priv extrapolate_payoff : Bool
  priv flat_payoff_extrapolation : Bool
  priv oas : @observe.Handle[&@quotes.Quote]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv include_todays_exercise : Bool
  priv probabilities : Probabilities
  priv mut rebated_exercise : @valuation.RebatedExercise?
}

///|
/// Creates an engine using a Gaussian 1D model.
pub fn Gaussian1dFloatFloatSwaptionEngine::new(
  model : &@gaussian.Gaussian1dModel,
  integration_points~ : Int32 = 64,
  std_devs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  oas? : @observe.Handle[&@quotes.Quote],
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  include_todays_exercise~ : Bool = false,
  probabilities~ : Probabilities = None,
) -> Self raise @base.QlError {
  let oas = match oas {
    Some(value) => value
    None => @observe.Handle::new(quote => @observe.Observable::node(quote))
  }
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  let base = @framework.GenericModelEngine::from_model(
    FloatFloatSwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
  )
  let basket_base = BasketGeneratingEngineBase::new(model, oas, discount_curve)
  if !oas.empty() {
    @observe.Node::register_with(
      @observe.Observable::node(base),
      @observe.Observable::node(oas),
    )
  }
  if !discount_curve.empty() {
    @observe.Node::register_with(
      @observe.Observable::node(base),
      @observe.Observable::node(discount_curve),
    )
  }
  {
    base,
    basket_base,
    integration_points,
    std_devs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    oas,
    discount_curve,
    include_todays_exercise,
    probabilities,
    rebated_exercise: None,
  }
}

///|
/// Creates an engine using a Gaussian 1D model handle.
pub fn Gaussian1dFloatFloatSwaptionEngine::with_handle(
  model : @observe.Handle[&@gaussian.Gaussian1dModel],
  integration_points~ : Int32 = 64,
  std_devs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  oas? : @observe.Handle[&@quotes.Quote],
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  include_todays_exercise~ : Bool = false,
  probabilities~ : Probabilities = None,
) -> Self raise @base.QlError {
  let oas = match oas {
    Some(value) => value
    None => @observe.Handle::new(quote => @observe.Observable::node(quote))
  }
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  let base = @framework.GenericModelEngine::new(
    FloatFloatSwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model~,
  )
  let basket_base = BasketGeneratingEngineBase::with_handle(
    model, oas, discount_curve,
  )
  if !oas.empty() {
    @observe.Node::register_with(
      @observe.Observable::node(base),
      @observe.Observable::node(oas),
    )
  }
  if !discount_curve.empty() {
    @observe.Node::register_with(
      @observe.Observable::node(base),
      @observe.Observable::node(discount_curve),
    )
  }
  {
    base,
    basket_base,
    integration_points,
    std_devs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    oas,
    discount_curve,
    include_todays_exercise,
    probabilities,
    rebated_exercise: None,
  }
}

///|
pub fn Gaussian1dFloatFloatSwaptionEngine::discountingCurve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  if self.discount_curve.empty() {
    @models.TermStructureConsistentModel::term_structure(
      self.base.model().get(),
    )
  } else {
    self.discount_curve
  }
}

///|
pub impl @observe.Observable for Gaussian1dFloatFloatSwaptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl FloatFloatSwaptionEngine for Gaussian1dFloatFloatSwaptionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl BasketGeneratingEngine for Gaussian1dFloatFloatSwaptionEngine with fn basket_generating_engine_base(
  self,
) {
  self.basket_base
}

///|
pub impl BasketGeneratingEngine for Gaussian1dFloatFloatSwaptionEngine with fn underlying_npv(
  self,
  expiry,
  y,
) raise {
  self.npvs(expiry, y, true, false).1
}

///|
pub impl BasketGeneratingEngine for Gaussian1dFloatFloatSwaptionEngine with fn underlying_type(
  self,
) raise {
  match self.base.get_arguments().swap {
    Some(swap) => @swaps.FloatFloatSwap::type_(swap)
    None => @base.ql_fail("underlying float-float swap not set")
  }
}

///|
pub impl BasketGeneratingEngine for Gaussian1dFloatFloatSwaptionEngine with fn underlying_last_date(
  self,
) raise {
  let args = self.base.get_arguments().swap_arguments
  let first = args.leg1_pay_dates
  let second = args.leg2_pay_dates
  @base.ql_require(
    first.length() > 0 && second.length() > 0,
    "swap legs must have payment dates",
  )
  let date1 = first[first.length() - 1]
  let date2 = second[second.length() - 1]
  if date2 >= date1 {
    date2
  } else {
    date1
  }
}

///|
pub impl BasketGeneratingEngine for Gaussian1dFloatFloatSwaptionEngine with fn initial_guess(
  self,
  expiry,
) raise {
  let args = self.base.get_arguments().swap_arguments
  let dates = args.leg1_reset_dates
  let start = ff_first_date_after(dates, expiry.sub_days(1))
  @base.ql_require(start < dates.length(), "no leg 1 reset dates after expiry")
  let mut nominal_sum = 0.0
  let mut weighted_maturity = 0.0
  for i in start..<dates.length() {
    nominal_sum += args.nominal1[i]
    weighted_maturity += args.leg1_accrual_times[i] * args.nominal1[i]
  }
  let nominal_average = nominal_sum / (dates.length() - start).to_double()
  weighted_maturity /= nominal_average
  @linear_algebra.QlArray::from_buffer([
    nominal_average, weighted_maturity, 0.03,
  ])
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dFloatFloatSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dFloatFloatSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dFloatFloatSwaptionEngine with fn publish_self(
  self,
) {
  publish_basket_generating_engine(self)
}

///|

///|
pub fn Gaussian1dFloatFloatSwaptionEngine::calculate(self : Self) -> Unit raise {
  let args = self.base.get_arguments()
  @base.ql_require(
    args.settlement_method != Some(@rates_options.ParYieldCurve),
    "cash settled (ParYieldCurve) swaptions not priced with Gaussian1dFloatFloatSwaptionEngine",
  )
  let exercise = match args.exercise {
    Some(value) => value
    None => @base.ql_fail("exercise not set")
  }
  let model = self.base.model().get()
  let curve = @models.TermStructureConsistentModel::term_structure(model).get()
  let settlement = @curvebase.TermStructure::reference_date(curve)
  let dates = @valuation.Exercise::dates(exercise).to_owned()
  if dates[dates.length() - 1] <= settlement {
    @valuation.InstrumentResults::set_values(self.base.get_results(), value=0.0)
    return
  }
  self.rebated_exercise = exercise.as_rebated_exercise()
  let (value, underlying) = self.npvs(
    settlement,
    0.0,
    self.include_todays_exercise,
    true,
  )
  let results = self.base.get_results()
  @valuation.InstrumentResults::set_values(results, value~)
  results.additional_results.set(
    "underlyingValue",
    @valuation.AdditionalResult::Real(underlying),
  )
}

///|
fn ff_first_date_after(dates : Array[@time.Date], date : @time.Date) -> Int32 {
  let mut low = 0
  let mut high = dates.length()
  while low < high {
    let middle = low + (high - low) / 2
    if dates[middle] <= date {
      low = middle + 1
    } else {
      high = middle
    }
  }
  low
}

///|
fn date_index(
  dates : Array[@time.Date],
  date : @time.Date,
) -> Int32 raise @base.QlError {
  for i in 0..<dates.length() {
    if dates[i] == date {
      return i
    }
  }
  @base.ql_fail("date not found in event list")
}

///|
fn Gaussian1dFloatFloatSwaptionEngine::npvs(
  self : Self,
  expiry : @time.Date,
  y : Double,
  include_exercise : Bool,
  consider_probabilities : Bool,
) -> (Double, Double) raise {
  let args = self.base.get_arguments()
  let swap_args = args.swap_arguments
  let exercise = match args.exercise {
    Some(value) => value
    None => @base.ql_fail("exercise not set")
  }
  let model = self.base.model().get()
  let curve = @models.TermStructureConsistentModel::term_structure(model).get()
  let discount_curve = self.discountingCurve()
  let exercise_dates = @valuation.Exercise::dates(exercise).to_owned()
  let events = exercise_dates.copy()
  events.append(swap_args.leg1_fixing_dates)
  events.append(swap_args.leg2_fixing_dates)
  events.sort()
  let unique_events : Array[@time.Date] = []
  for date in events {
    if unique_events.length() == 0 ||
      unique_events[unique_events.length() - 1] != date {
      unique_events.push(date)
    }
  }
  let cutoff = expiry.sub_days(if include_exercise { 1 } else { 0 })
  let first = ff_first_date_after(unique_events, cutoff)
  let active_events = unique_events[first:]
  let no_ex = exercise_dates.length() -
    ff_first_date_after(exercise_dates, cutoff)
  let mut ex_index = no_ex
  let swap_type = match args.swap {
    Some(swap) => @swaps.FloatFloatSwap::type_(swap)
    None => @base.ql_fail("underlying float-float swap not set")
  }
  let option_type = if swap_type == @swapbase.Payer {
    @valuation.Call
  } else {
    @valuation.Put
  }
  let direction = if option_type == @valuation.Call { 1.0 } else { -1.0 }
  let z = model.y_grid(self.std_devs, self.integration_points)
  let size = z.length()
  let mut npv0 = @linear_algebra.QlArray::new(size)
  let mut npv1 = @linear_algebra.QlArray::new(size)
  let mut und0 = @linear_algebra.QlArray::new(size)
  let mut und1 = @linear_algebra.QlArray::new(size)
  let p0 : Array[@linear_algebra.QlArray] = []
  let p1 : Array[@linear_algebra.QlArray] = []
  if consider_probabilities && self.probabilities != None {
    let probability_size = no_ex + 1
    for _p in 0..<probability_size {
      p0.push(@linear_algebra.QlArray::new(size))
      p1.push(@linear_algebra.QlArray::new(size))
    }
  }
  let mut event_index = active_events.length() - 1
  let mut previous_time : Double? = None
  let mut event1_time = 0.0
  let mut done = false
  while !done {
    let event_and_flag = if event_index < 0 {
      done = true
      (expiry, false)
    } else {
      let date = active_events[event_index]
      if date == expiry {
        event_index = -1
        done = true
      }
      (date, true)
    }
    let (event, is_event) = event_and_flag
    let is_exercise = exercise_dates.contains(event)
    let leg1_fix = swap_args.leg1_fixing_dates.contains(event)
    let leg2_fix = swap_args.leg2_fixing_dates.contains(event)
    let event_time = @curvebase.TermStructure::time_from_reference(curve, event).max(
      0.0,
    )
    let number_of_states = if event > expiry { size } else { 1 }
    for k in 0..<number_of_states {
      let state = if event > expiry { z[k] } else { y }
      let mut value = 0.0
      let mut underlying = 0.0
      if previous_time is Some(t) {
        let grid = model.y_grid(
          self.std_devs,
          self.integration_points,
          maturity=t,
          time=event_time,
          y=state,
        )
        let spread_discount = self.rollback_spread_discount(t, event_time)
        value = interpolation_integral(z, npv1, grid, self, option_type) *
          spread_discount
        underlying = interpolation_integral(z, und1, grid, self, option_type) *
          spread_discount
      }
      npv0[k] = value
      und0[k] = underlying
      if p0.length() > 0 {
        for m in 0..<p0.length() {
          if previous_time is Some(t) {
            let grid = model.y_grid(
              self.std_devs,
              self.integration_points,
              maturity=t,
              time=event_time,
              y=if event > expiry { z[k] } else { 0.0 },
            )
            p0[m][k] = interpolation_integral(z, p1[m], grid, self, option_type) *
              self.rollback_spread_discount(t, event_time)
          }
        }
      }
      if is_event && leg1_fix {
        let mut j = date_index(swap_args.leg1_fixing_dates, event)
        let mut same = true
        while same {
          und0[k] -= self.event_coupon_value(1, j, event, event_time, state)
          j += 1
          same = j < swap_args.leg1_fixing_dates.length() &&
            swap_args.leg1_fixing_dates[j] == event
        }
      }
      if is_event && leg2_fix {
        let mut j = date_index(swap_args.leg2_fixing_dates, event)
        let mut same = true
        while same {
          und0[k] += self.event_coupon_value(2, j, event, event_time, state)
          j += 1
          same = j < swap_args.leg2_fixing_dates.length() &&
            swap_args.leg2_fixing_dates[j] == event
        }
      }
      if is_event && is_exercise {
        let index = date_index(exercise_dates, event)
        let (rebate, rebate_date) = match self.rebated_exercise {
          Some(r) => (r.rebate(index), r.rebate_payment_date(index))
          None => (0.0, event)
        }
        let spread_df = self.spread_discount(event, rebate_date)
        let exercise_value = direction * und0[k] +
          rebate *
          model.zerobond_date(rebate_date, reference_date=event) *
          spread_df /
          model.numeraire(event_time, y=state, yts=discount_curve)
        if p0.length() > 0 {
          if ex_index == no_ex {
            p0[p0.length() - 1][k] = if self.probabilities == Naive {
              1.0
            } else {
              1.0 /
              (
                model.zerobond(event_time, yts=discount_curve) *
                model.numeraire(event_time, y=state, yts=discount_curve)
              )
            }
          }
          if exercise_value >= npv0[k] {
            p0[ex_index - 1][k] = if self.probabilities == Naive {
              1.0
            } else {
              1.0 /
              (
                model.zerobond(event_time, yts=discount_curve) *
                model.numeraire(event_time, y=state, yts=discount_curve)
              )
            }
            let probability_upper = no_ex + 1
            for m in ex_index..<probability_upper {
              p0[m][k] = 0.0
            }
          }
        }
        npv0[k] = npv0[k].max(exercise_value)
      }
    }
    if is_exercise {
      ex_index -= 1
    }
    let old_npv0 = npv0
    npv0 = npv1
    npv1 = old_npv0
    let old_und0 = und0
    und0 = und1
    und1 = old_und0
    if p0.length() > 0 {
      for m in 0..<p0.length() {
        let old_probability0 = p0[m]
        p0[m] = p1[m]
        p1[m] = old_probability0
      }
    }
    previous_time = Some(event_time)
    event1_time = event_time
    if event_index >= 0 {
      event_index -= 1
    }
    if done {
      break
    }
  }
  let numeraire = model.numeraire(event1_time, y~, yts=discount_curve)
  if p1.length() > 0 {
    let values : Array[Double] = []
    let probability_numeraire = if self.probabilities == Naive {
      1.0
    } else {
      model.numeraire(0.0, yts=discount_curve)
    }
    for m in 0..<p1.length() {
      values.push(p1[m][0] * probability_numeraire)
    }
    self.base.get_results().additional_results.set(
      "probabilities",
      @valuation.AdditionalResult::Vector(values),
    )
  }
  (npv1[0] * numeraire, und1[0] * numeraire * direction)
}

///|
fn Gaussian1dFloatFloatSwaptionEngine::spread_discount(
  self : Self,
  from : @time.Date,
  to : @time.Date,
) -> Double raise {
  if self.oas.empty() {
    1.0
  } else {
    let spread = @quotes.Quote::value(self.oas.get())
    let curve = @models.TermStructureConsistentModel::term_structure(
      self.base.model().get(),
    ).get()
    @math.exp(
      -spread *
      @curvebase.TermStructure::day_counter(curve).year_fraction(from, to),
    )
  }
}

///|
fn Gaussian1dFloatFloatSwaptionEngine::rollback_spread_discount(
  self : Self,
  previous_time : Double,
  current_time : Double,
) -> Double raise {
  if self.oas.empty() {
    1.0
  } else {
    let spread = @quotes.Quote::value(self.oas.get())
    @math.exp(-spread * (previous_time - current_time))
  }
}

///|
fn Gaussian1dFloatFloatSwaptionEngine::event_coupon_value(
  self : Self,
  leg : Int32,
  index : Int32,
  event : @time.Date,
  event_time : Double,
  y : Double,
) -> Double raise {
  let args = self.base.get_arguments().swap_arguments
  let (
    redemption,
    fixed_amount,
    fixing_date,
    pay_date,
    nominal,
    accrual,
    spread,
    gearing,
    cap,
    floor,
    interest_index,
  ) = if leg == 1 {
    (
      args.leg1_is_redemption_flow[index],
      args.leg1_coupons[index],
      args.leg1_fixing_dates[index],
      args.leg1_pay_dates[index],
      args.nominal1[index],
      args.leg1_accrual_times[index],
      args.leg1_spreads[index],
      args.leg1_gearings[index],
      args.leg1_capped_rates[index],
      args.leg1_floored_rates[index],
      args.index1,
    )
  } else {
    (
      args.leg2_is_redemption_flow[index],
      args.leg2_coupons[index],
      args.leg2_fixing_dates[index],
      args.leg2_pay_dates[index],
      args.nominal2[index],
      args.leg2_accrual_times[index],
      args.leg2_spreads[index],
      args.leg2_gearings[index],
      args.leg2_capped_rates[index],
      args.leg2_floored_rates[index],
      args.index2,
    )
  }
  let amount = if redemption {
    fixed_amount
  } else {
    let index = match interest_index {
      Some(value) => value
      None => @base.ql_fail("swap index not set")
    }
    let model = self.base.model().get()
    let fixing = match index.as_ibor_index() {
      Some(ibor) =>
        model.forward_rate(
          fixing_date,
          reference_date=event,
          y~,
          ibor_index=ibor,
        )
      None =>
        match @coupons_swaps.as_swap_index(index) {
          Some(swap_index) =>
            model.swap_rate(
              fixing_date,
              @indexes.InterestRateIndex::tenor(swap_index),
              reference_date=event,
              y~,
              swap_index~,
            )
          None =>
            match @coupons_swaps.as_swap_spread_index(index) {
              Some(spread_index) => {
                let index1 = spread_index.swapIndex1()
                let index2 = spread_index.swapIndex2()
                spread_index.gearing1() *
                model.swap_rate(
                  fixing_date,
                  @indexes.InterestRateIndex::tenor(index1),
                  reference_date=event,
                  y~,
                  swap_index=index1,
                ) +
                spread_index.gearing2() *
                model.swap_rate(
                  fixing_date,
                  @indexes.InterestRateIndex::tenor(index2),
                  reference_date=event,
                  y~,
                  swap_index=index2,
                )
              }
              None =>
                @base.ql_fail("index must be Ibor, swap, or swap spread index")
            }
        }
    }
    let mut rate = spread + gearing * fixing
    if !@base.is_null(cap) {
      rate = cap.min(rate)
    }
    if !@base.is_null(floor) {
      rate = floor.max(rate)
    }
    rate * nominal * accrual
  }
  let model = self.base.model().get()
  let curve = self.discountingCurve()
  amount *
  model.zerobond_date(pay_date, reference_date=event, y~, yts=curve) /
  model.numeraire(event_time, y~, yts=curve) *
  self.spread_discount(event, pay_date)
}

///|
fn interpolation_integral(
  z : @linear_algebra.QlArray,
  values : @linear_algebra.QlArray,
  grid : @linear_algebra.QlArray,
  engine : Gaussian1dFloatFloatSwaptionEngine,
  option_type : @valuation.OptionType,
) -> Double raise {
  let x = z.iter().collect()
  let interpolation = @interpolations.CubicInterpolation::new(
    x,
    values.iter().collect(),
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    right_condition=@interpolations.Lagrange,
  )
  let interpolated = @linear_algebra.QlArray::new(grid.length())
  for i in 0..<grid.length() {
    interpolated[i] = interpolation.call(grid[i], allow_extrapolation=true)
  }
  let fitted = @interpolations.CubicInterpolation::new(
    x,
    interpolated.iter().collect(),
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    right_condition=@interpolations.Lagrange,
  )
  let a = fitted.a_coefficients()
  let b = fitted.b_coefficients()
  let c = fitted.c_coefficients()
  let mut result = 0.0
  for i in 0..<(z.length() - 1) {
    result += @gaussian.gaussian_shifted_polynomial_integral(
      0.0,
      c[i],
      b[i],
      a[i],
      interpolated[i],
      z[i],
      z[i],
      z[i + 1],
    )
  }
  if engine.extrapolate_payoff {
    if engine.flat_payoff_extrapolation {
      result += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        interpolated[z.length() - 2],
        z[z.length() - 2],
        z[z.length() - 1],
        100.0,
      )
      result += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        interpolated[0],
        z[0],
        -100.0,
        z[0],
      )
    } else if option_type == @valuation.Call {
      let i = z.length() - 2
      result += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        c[i],
        b[i],
        a[i],
        interpolated[i],
        z[i],
        z[i + 1],
        100.0,
      )
    } else {
      result += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        c[0],
        b[0],
        a[0],
        interpolated[0],
        z[0],
        -100.0,
        z[0],
      )
    }
  }
  result
}
