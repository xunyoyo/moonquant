// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1dswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1dswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Probability results available from the Gaussian 1D swaption engine.
#derive(Eq)
pub(all) enum Probabilities {
  None
  Naive
  Digital
}

///|
/// One-factor Gaussian model swaption engine.
pub struct Gaussian1dSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    &@gaussian.Gaussian1dModel,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv integration_points : Int32
  priv std_devs : Double
  priv extrapolate_payoff : Bool
  priv flat_payoff_extrapolation : Bool
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv probabilities : Probabilities
}

///|
/// Creates an engine from a Gaussian 1D model and observes the optional discount curve.
pub fn Gaussian1dSwaptionEngine::new(
  model : &@gaussian.Gaussian1dModel,
  integration_points~ : Int32 = 64,
  std_devs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  probabilities~ : Probabilities = None,
) -> Self raise @base.QlError {
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
  )
  if !discount_curve.empty() {
    @observe.Node::register_with(
      @observe.Observable::node(base),
      @observe.Observable::node(discount_curve),
    )
  }
  {
    base,
    integration_points,
    std_devs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    discount_curve,
    probabilities,
  }
}

///|
/// Creates an engine from a Gaussian 1D model handle.
pub fn Gaussian1dSwaptionEngine::with_handle(
  model : @observe.Handle[&@gaussian.Gaussian1dModel],
  integration_points~ : Int32 = 64,
  std_devs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  probabilities~ : Probabilities = None,
) -> Self raise @base.QlError {
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  let base = @framework.GenericModelEngine::new(
    @rates_options.SwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model~,
  )
  if !discount_curve.empty() {
    @observe.Node::register_with(
      @observe.Observable::node(base),
      @observe.Observable::node(discount_curve),
    )
  }
  {
    base,
    integration_points,
    std_devs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    discount_curve,
    probabilities,
  }
}

///|
pub impl @observe.Observable for Gaussian1dSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for Gaussian1dSwaptionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
fn first_date_on_or_after(
  dates : Array[@time.Date],
  date : @time.Date,
) -> Int32 {
  let mut low = 0
  let mut high = dates.length()
  while low < high {
    let middle = low + (high - low) / 2
    if dates[middle] < date {
      low = middle + 1
    } else {
      high = middle
    }
  }
  low
}

///|
fn first_date_after(dates : Array[@time.Date], date : @time.Date) -> Int32 {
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
fn interpolate_and_integrate(
  z : @linear_algebra.QlArray,
  values : @linear_algebra.QlArray,
  model_grid : @linear_algebra.QlArray,
  extrapolate_payoff : Bool,
  flat_payoff_extrapolation : Bool,
  option_type : @valuation.OptionType,
) -> Double raise @base.QlError {
  let z_values = z.iter().collect()
  let interpolated_values = @linear_algebra.QlArray::new(model_grid.length())
  let payoff0 = @interpolations.CubicInterpolation::new(
    z_values,
    values.iter().collect(),
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    left_condition_value=0.0,
    right_condition=@interpolations.Lagrange,
    right_condition_value=0.0,
  )
  for index in 0..<model_grid.length() {
    interpolated_values[index] = payoff0.call(
      model_grid[index],
      allow_extrapolation=true,
    )
  }
  let payoff1 = @interpolations.CubicInterpolation::new(
    z_values,
    interpolated_values.iter().collect(),
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    left_condition_value=0.0,
    right_condition=@interpolations.Lagrange,
    right_condition_value=0.0,
  )
  let a = payoff1.a_coefficients()
  let b = payoff1.b_coefficients()
  let c = payoff1.c_coefficients()
  let mut price = 0.0
  for index in 0..<(z.length() - 1) {
    price += @gaussian.gaussian_shifted_polynomial_integral(
      0.0,
      c[index],
      b[index],
      a[index],
      interpolated_values[index],
      z[index],
      z[index],
      z[index + 1],
    )
  }
  if extrapolate_payoff {
    let last = z.length() - 1
    if flat_payoff_extrapolation {
      price += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        interpolated_values[last - 1],
        z[last - 1],
        z[last],
        100.0,
      )
      price += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        interpolated_values[0],
        z[0],
        -100.0,
        z[0],
      )
    } else if option_type == @valuation.Call {
      price += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        c[last - 1],
        b[last - 1],
        a[last - 1],
        interpolated_values[last - 1],
        z[last - 1],
        z[last],
        100.0,
      )
    } else {
      price += @gaussian.gaussian_shifted_polynomial_integral(
        0.0,
        c[0],
        b[0],
        a[0],
        interpolated_values[0],
        z[0],
        -100.0,
        z[0],
      )
    }
  }
  price
}

///|
/// Prices the swaption by backward induction over its exercise dates.
pub fn Gaussian1dSwaptionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  let results = self.base.get_results()
  @base.ql_require(
    arguments.settlement_method != Some(@rates_options.ParYieldCurve),
    "cash settled (ParYieldCurve) swaptions not priced with Gaussian1dSwaptionEngine",
  )
  @base.ql_require(
    arguments.nominal != @base.null(),
    "non-constant nominals are not supported yet",
  )
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("swaption exercise not set")
  }
  let model_handle = self.base.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  let term_structure = @models.TermStructureConsistentModel::term_structure(
    model,
  ).get()
  let settlement = @curvebase.TermStructure::reference_date(term_structure)
  let exercise_dates = @valuation.Exercise::dates(exercise)
  let last_exercise = exercise_dates[exercise_dates.length() - 1]
  if last_exercise <= settlement {
    results.set_values(value=0.0)
    return
  }

  let mut index = exercise_dates.length() - 1
  let min_alive = first_date_after(exercise_dates.to_array(), settlement)
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("swaption underlying swap not set")
  }
  let option_type = if arguments.swap_type == @swapbase.Payer {
    @valuation.Call
  } else {
    @valuation.Put
  }
  let fixed_schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
  let floating_schedule = @swapbase.FixedVsFloatingSwap::floating_schedule(swap)
  let ibor_index = @swapbase.FixedVsFloatingSwap::ibor_index(swap)
  let forwarding_term_structure = @indexes.IborIndex::forwarding_term_structure(
    ibor_index,
  )
  let forwarding_curve = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  if !forwarding_term_structure.empty() {
    forwarding_curve.link_to(Some(forwarding_term_structure.get()))
  }
  let floating_leg = @swapbase.FixedVsFloatingSwap::floating_leg(swap)
  let overnight_coupons : Array[@coupons_swaps.OvernightIndexedCoupon?] = Array::make(
    floating_leg.length(),
    None,
  )
  for leg_index in 0..<floating_leg.length() {
    overnight_coupons[leg_index] = @coupons_swaps.as_overnight_indexed_coupon(
      floating_leg[leg_index],
    )
  }

  let state_size = 2 * self.integration_points + 1
  let mut npv0 = @linear_algebra.QlArray::new(state_size)
  let mut npv1 = @linear_algebra.QlArray::new(state_size)
  let z = model.y_grid(self.std_devs, self.integration_points)
  let probability_npv0 : Array[@linear_algebra.QlArray] = []
  let probability_npv1 : Array[@linear_algebra.QlArray] = []
  if self.probabilities != None {
    for _ in 0..<(index - min_alive + 2) {
      probability_npv0.push(@linear_algebra.QlArray::new(state_size))
      probability_npv1.push(@linear_algebra.QlArray::new(state_size))
    }
  }

  let mut previous_expiry_time : Double? = None
  while index >= min_alive - 1 {
    let expiry = if index == min_alive - 1 {
      settlement
    } else {
      exercise_dates[index]
    }
    let expiry_time = @curvebase.TermStructure::time_from_reference(
      term_structure, expiry,
    )
    let expiry_time = if expiry_time < 0.0 { 0.0 } else { expiry_time }
    let fixed_index = first_date_on_or_after(fixed_schedule.dates(), expiry)
    let floating_index = first_date_on_or_after(
      floating_schedule.dates(),
      expiry,
    )
    let number_of_states = if expiry > settlement { state_size } else { 1 }
    for state_index in 0..<number_of_states {
      let state = if expiry > settlement { z[state_index] } else { 0.0 }
      let mut price = 0.0
      if previous_expiry_time is Some(previous_time) {
        let model_grid = model.y_grid(
          self.std_devs,
          self.integration_points,
          maturity=previous_time,
          time=expiry_time,
          y=state,
        )
        price = interpolate_and_integrate(
          z,
          npv1,
          model_grid,
          self.extrapolate_payoff,
          self.flat_payoff_extrapolation,
          option_type,
        )
      }
      npv0[state_index] = price

      if self.probabilities != None {
        for probability_index in 0..<probability_npv0.length() {
          let mut probability_price = 0.0
          if previous_expiry_time is Some(previous_time) {
            let model_grid = model.y_grid(
              self.std_devs,
              self.integration_points,
              maturity=previous_time,
              time=expiry_time,
              y=state,
            )
            probability_price = interpolate_and_integrate(
              z,
              probability_npv1[probability_index],
              model_grid,
              self.extrapolate_payoff,
              self.flat_payoff_extrapolation,
              option_type,
            )
          }
          probability_npv0[probability_index][state_index] = probability_price
        }
      }

      if expiry > settlement {
        let mut floating_npv = 0.0
        for leg_index in floating_index..<arguments.floating_coupons.length() {
          let rate = match overnight_coupons[leg_index] {
            Some(coupon) =>
              model.compounded_rate(
                coupon,
                reference_date=expiry,
                y=state,
                yts=forwarding_curve,
              )
            None =>
              model.forward_rate(
                arguments.floating_fixing_dates[leg_index],
                reference_date=expiry,
                y=state,
                ibor_index~,
              )
          }
          let discount = model.zerobond_date(
            arguments.floating_pay_dates[leg_index],
            reference_date=expiry,
            y=state,
            yts=self.discount_curve,
          )
          floating_npv += arguments.nominal *
            arguments.floating_accrual_times[leg_index] *
            (arguments.floating_spreads[leg_index] + rate) *
            discount
        }
        let mut fixed_npv = 0.0
        for leg_index in fixed_index..<arguments.fixed_coupons.length() {
          fixed_npv += arguments.fixed_coupons[leg_index] *
            model.zerobond_date(
              arguments.fixed_pay_dates[leg_index],
              reference_date=expiry,
              y=state,
              yts=self.discount_curve,
            )
        }
        let exercise_value = (if option_type == @valuation.Call {
            1.0
          } else {
            -1.0
          }) *
          (floating_npv - fixed_npv) /
          model.numeraire(expiry_time, y=state, yts=self.discount_curve)

        if self.probabilities != None {
          if index == exercise_dates.length() - 1 {
            probability_npv0[probability_npv0.length() - 1][state_index] = if self.probabilities ==
              Naive {
              1.0
            } else {
              1.0 /
              (
                model.zerobond(expiry_time, yts=self.discount_curve) *
                model.numeraire(expiry_time, y=state, yts=self.discount_curve)
              )
            }
          }
          if exercise_value >= npv0[state_index] {
            probability_npv0[index - min_alive][state_index] = if self.probabilities ==
              Naive {
              1.0
            } else {
              1.0 /
              (
                model.zerobond(expiry_time, yts=self.discount_curve) *
                model.numeraire(expiry_time, y=state, yts=self.discount_curve)
              )
            }
            for
              probability_index in (index - min_alive + 1)..<probability_npv0.length() {
              probability_npv0[probability_index][state_index] = 0.0
            }
          }
        }
        npv0[state_index] = if npv0[state_index] > exercise_value {
          npv0[state_index]
        } else {
          exercise_value
        }
      }
    }
    let old_npv0 = npv0
    npv0 = npv1
    npv1 = old_npv0
    if self.probabilities != None {
      for probability_index in 0..<probability_npv0.length() {
        let old_probability_npv0 = probability_npv0[probability_index]
        probability_npv0[probability_index] = probability_npv1[probability_index]
        probability_npv1[probability_index] = old_probability_npv0
      }
    }
    previous_expiry_time = Some(expiry_time)
    index -= 1
  }

  let value = npv1[0] * model.numeraire(0.0, yts=self.discount_curve)
  results.set_values(value~)
  if self.probabilities != None {
    let probabilities = Array::make(probability_npv1.length(), 0.0)
    for probability_index in 0..<probability_npv1.length() {
      probabilities[probability_index] = probability_npv1[probability_index][0] *
        (if self.probabilities == Naive {
          1.0
        } else {
          model.numeraire(0.0, yts=self.discount_curve)
        })
    }
    results.additional_results.set(
      "probabilities",
      @valuation.AdditionalResult::Vector(probabilities),
    )
  }
}
