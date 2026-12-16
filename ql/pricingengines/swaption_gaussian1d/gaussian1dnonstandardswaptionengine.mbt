// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1dnonstandardswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/gaussian1dnonstandardswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// One-factor Gaussian model engine for nonstandard swaptions.
pub struct Gaussian1dNonstandardSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    &@gaussian.Gaussian1dModel,
    NonstandardSwaptionArguments,
    @valuation.InstrumentResults,
  ]
  priv basket : BasketGeneratingEngineBase
  priv integration_points : Int32
  priv std_devs : Double
  priv extrapolate_payoff : Bool
  priv flat_payoff_extrapolation : Bool
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv oas : @observe.Handle[&@quotes.Quote]
  priv probabilities : Probabilities
}

///|
/// Creates an engine from a Gaussian 1D model.
pub fn Gaussian1dNonstandardSwaptionEngine::new(
  model : &@gaussian.Gaussian1dModel,
  integration_points~ : Int32 = 64,
  std_devs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  oas? : @observe.Handle[&@quotes.Quote],
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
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
    NonstandardSwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model,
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
  let basket = BasketGeneratingEngineBase::new(model, oas, discount_curve)
  {
    base,
    basket,
    integration_points,
    std_devs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    discount_curve,
    oas,
    probabilities,
  }
}

///|
/// Creates an engine from a Gaussian 1D model handle.
pub fn Gaussian1dNonstandardSwaptionEngine::with_handle(
  model : @observe.Handle[&@gaussian.Gaussian1dModel],
  integration_points~ : Int32 = 64,
  std_devs~ : Double = 7.0,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
  oas? : @observe.Handle[&@quotes.Quote],
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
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
    NonstandardSwaptionArguments::new(),
    @valuation.InstrumentResults::new(),
    model~,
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
  let basket = BasketGeneratingEngineBase::with_handle(
    model, oas, discount_curve,
  )
  {
    base,
    basket,
    integration_points,
    std_devs,
    extrapolate_payoff,
    flat_payoff_extrapolation,
    discount_curve,
    oas,
    probabilities,
  }
}

///|
pub impl @observe.Observable for Gaussian1dNonstandardSwaptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl NonstandardSwaptionEngine for Gaussian1dNonstandardSwaptionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl BasketGeneratingEngine for Gaussian1dNonstandardSwaptionEngine with fn basket_generating_engine_base(
  self,
) {
  self.basket
}

///|
pub impl BasketGeneratingEngine for Gaussian1dNonstandardSwaptionEngine with fn underlying_npv(
  self,
  expiry : @time.Date,
  y : Double,
) raise {
  let arguments = self.base.get_arguments()
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("underlying non standard swap not set")
  }
  let arguments = arguments.swap_arguments
  let fixed_index = first_date_on_or_after(arguments.fixed_reset_dates, expiry)
  let floating_index = first_date_on_or_after(
    arguments.floating_reset_dates,
    expiry,
  )
  let model = self.base.model().get()
  let mut npv = 0.0
  for index in fixed_index..<arguments.fixed_reset_dates.length() {
    let spread_discount = self.oas_spread_discount(
      model,
      expiry,
      arguments.fixed_pay_dates[index],
    )
    npv -= arguments.fixed_coupons[index] *
      model.zerobond_date(
        arguments.fixed_pay_dates[index],
        reference_date=expiry,
        y~,
        yts=self.discount_curve,
      ) *
      spread_discount
  }
  let floating_leg = @swaps.NonstandardSwap::floatingLeg(swap)
  let overnight_coupons : Array[@coupons_swaps.OvernightIndexedCoupon?] = Array::make(
    floating_leg.length(),
    None,
  )
  for index in 0..<floating_leg.length() {
    overnight_coupons[index] = @coupons_swaps.as_overnight_indexed_coupon(
      floating_leg[index],
    )
  }
  let forwarding_term_structure = @indexes.IborIndex::forwarding_term_structure(
    @swaps.NonstandardSwap::iborIndex(swap),
  )
  let forwarding_curve = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  if !forwarding_term_structure.empty() {
    forwarding_curve.link_to(Some(forwarding_term_structure.get()))
  }
  for index in floating_index..<arguments.floating_reset_dates.length() {
    let amount = if arguments.floating_is_redemption_flow[index] {
      arguments.floating_coupons[index]
    } else {
      let coupon = overnight_coupons[index]
      let floating_rate = match coupon {
        Some(coupon) =>
          model.compounded_rate(
            coupon,
            reference_date=expiry,
            y~,
            yts=forwarding_curve,
          )
        None =>
          model.forward_rate(
            arguments.floating_fixing_dates[index],
            reference_date=expiry,
            y~,
            ibor_index=@swaps.NonstandardSwap::iborIndex(swap),
          )
      }
      (
        arguments.floating_gearings[index] * floating_rate +
        arguments.floating_spreads[index]
      ) *
      arguments.floating_accrual_times[index] *
      arguments.floating_nominal[index]
    }
    let spread_discount = self.oas_spread_discount(
      model,
      expiry,
      arguments.floating_pay_dates[index],
    )
    npv += amount *
      model.zerobond_date(
        arguments.floating_pay_dates[index],
        reference_date=expiry,
        y~,
        yts=self.discount_curve,
      ) *
      spread_discount
  }
  let sign = if @swaps.NonstandardSwap::type_(swap) == @swapbase.Payer {
    1.0
  } else {
    -1.0
  }
  sign * npv
}

///|
pub impl BasketGeneratingEngine for Gaussian1dNonstandardSwaptionEngine with fn underlying_type(
  self,
) raise {
  let swap = match self.base.get_arguments().swap {
    Some(swap) => swap
    None => @base.ql_fail("underlying non standard swap not set")
  }
  @swaps.NonstandardSwap::type_(swap)
}

///|
pub impl BasketGeneratingEngine for Gaussian1dNonstandardSwaptionEngine with fn underlying_last_date(
  self,
) raise {
  let arguments = self.base.get_arguments().swap_arguments
  arguments.fixed_pay_dates[arguments.fixed_pay_dates.length() - 1]
}

///|
pub impl BasketGeneratingEngine for Gaussian1dNonstandardSwaptionEngine with fn initial_guess(
  self,
  expiry : @time.Date,
) raise {
  let arguments = self.base.get_arguments().swap_arguments
  let fixed_index = first_date_on_or_after(arguments.fixed_reset_dates, expiry)
  let mut nominal_sum = 0.0
  let mut weighted_rate = 0.0
  let mut nonzero_periods = 0.0
  for index in fixed_index..<arguments.fixed_reset_dates.length() {
    let nominal = arguments.fixed_nominal[index]
    nominal_sum += nominal
    let fixed_rate = arguments.fixed_rate[index]
    let rate = if fixed_rate > -1.0e-12 && fixed_rate < 1.0e-12 {
      0.03
    } else {
      fixed_rate
    }
    weighted_rate += nominal * rate
    if nominal > 1.0e-8 {
      nonzero_periods += 1.0
    }
  }
  @base.ql_require(
    nominal_sum > 0.0,
    "sum of nominals on fixed leg must be positive",
  )
  let model = self.base.model().get()
  let term_structure = @models.TermStructureConsistentModel::term_structure(
    model,
  ).get()
  let last_date = arguments.fixed_pay_dates[arguments.fixed_pay_dates.length() -
    1]
  let maturity = @curvebase.TermStructure::time_from_reference(
      term_structure, last_date,
    ) -
    @curvebase.TermStructure::time_from_reference(term_structure, expiry)
  let result = @linear_algebra.QlArray::new(3)
  result[0] = nominal_sum / nonzero_periods
  result[1] = maturity
  result[2] = weighted_rate / nominal_sum
  result
}

///|
fn Gaussian1dNonstandardSwaptionEngine::oas_spread_discount(
  self : Self,
  model : &@gaussian.Gaussian1dModel,
  start : @time.Date,
  end : @time.Date,
) -> Double raise @base.QlError {
  if self.oas.empty() {
    1.0
  } else {
    let spread = self.oas.get().value()
    let term_structure = @models.TermStructureConsistentModel::term_structure(
      model,
    ).get()
    let year_fraction = @time.DayCounter::year_fraction(
      @curvebase.TermStructure::day_counter(term_structure),
      start,
      end,
    )
    @math.exp(-spread * year_fraction)
  }
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dNonstandardSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dNonstandardSwaptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for Gaussian1dNonstandardSwaptionEngine with fn publish_self(
  self,
) {
  publish_basket_generating_engine(self)
}

///|
/// Prices the swaption by backward induction over its exercise dates.
pub fn Gaussian1dNonstandardSwaptionEngine::calculate(
  self : Self,
) -> Unit raise {
  let arguments = self.base.get_arguments()
  let results = self.base.get_results()
  @base.ql_require(
    arguments.settlement_method != Some(@rates_options.ParYieldCurve),
    "cash settled (ParYieldCurve) swaptions not priced with Gaussian1dNonstandardSwaptionEngine",
  )
  let model_handle = self.base.model()
  @base.ql_require(!model_handle.empty(), "no model specified")
  let model = model_handle.get()
  let term_structure = @models.TermStructureConsistentModel::term_structure(
    model,
  ).get()
  let settlement = @curvebase.TermStructure::reference_date(term_structure)
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("exercise not set")
  }
  let rebated_exercise = exercise.as_rebated_exercise()
  let exercise_dates = @valuation.Exercise::dates(exercise)
  let last_index = exercise_dates.length() - 1
  if exercise_dates[last_index] <= settlement {
    results.set_values(value=0.0)
    return
  }
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("underlying non standard swap not set")
  }
  let swap_arguments = arguments.swap_arguments
  let fixed_reset_dates = swap_arguments.fixed_reset_dates
  let floating_reset_dates = swap_arguments.floating_reset_dates
  let fixed_pay_dates = swap_arguments.fixed_pay_dates
  let floating_pay_dates = swap_arguments.floating_pay_dates
  let fixed_coupons = swap_arguments.fixed_coupons
  let floating_coupons = swap_arguments.floating_coupons
  let floating_leg = @swaps.NonstandardSwap::floatingLeg(swap)
  let overnight_coupons : Array[@coupons_swaps.OvernightIndexedCoupon?] = Array::make(
    floating_leg.length(),
    None,
  )
  for leg_index in 0..<floating_leg.length() {
    overnight_coupons[leg_index] = @coupons_swaps.as_overnight_indexed_coupon(
      floating_leg[leg_index],
    )
  }
  let forwarding_handle = @indexes.IborIndex::forwarding_term_structure(
    @swaps.NonstandardSwap::iborIndex(swap),
  )
  let forwarding_curve = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  if !forwarding_handle.empty() {
    forwarding_curve.link_to(Some(forwarding_handle.get()))
  }
  let option_type = if swap_arguments.type_ == @swapbase.Payer {
    @valuation.Call
  } else {
    @valuation.Put
  }
  let state_count = 2 * self.integration_points + 1
  let z = model.y_grid(self.std_devs, self.integration_points)
  let mut npv0 = @linear_algebra.QlArray::new(state_count)
  let mut npv1 = @linear_algebra.QlArray::new(state_count)
  let mut p = @linear_algebra.QlArray::new(state_count)
  let min_alive = first_date_after(exercise_dates.to_array(), settlement)
  let probability_npv0 : Array[@linear_algebra.QlArray] = []
  let probability_npv1 : Array[@linear_algebra.QlArray] = []
  if self.probabilities != None {
    for _ in 0..<(last_index - min_alive + 2) {
      probability_npv0.push(@linear_algebra.QlArray::new(state_count))
      probability_npv1.push(@linear_algebra.QlArray::new(state_count))
    }
  }
  let mut expiry1_time : Double? = None
  let mut index = last_index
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
    let fixed_index = first_date_on_or_after(fixed_reset_dates, expiry)
    let floating_index = first_date_on_or_after(floating_reset_dates, expiry)
    let state_limit = if expiry > settlement { state_count } else { 1 }
    for state_index in 0..<state_limit {
      let state = if expiry > settlement { z[state_index] } else { 0.0 }
      let mut price = 0.0
      if expiry1_time is Some(previous_time) {
        let grid = model.y_grid(
          self.std_devs,
          self.integration_points,
          maturity=previous_time,
          time=expiry_time,
          y=state,
        )
        price = interpolate_and_integrate(
            z,
            npv1,
            grid,
            self.extrapolate_payoff,
            self.flat_payoff_extrapolation,
            option_type,
          ) *
          (if self.oas.empty() {
            1.0
          } else {
            @math.exp(-self.oas.get().value() * (previous_time - expiry_time))
          })
      }
      npv0[state_index] = price
      if self.probabilities != None {
        for probability_index in 0..<probability_npv0.length() {
          let mut probability_price = 0.0
          if expiry1_time is Some(previous_time) {
            let grid = model.y_grid(
              self.std_devs,
              self.integration_points,
              maturity=previous_time,
              time=expiry_time,
              y=state,
            )
            probability_price = interpolate_and_integrate(
                z,
                probability_npv1[probability_index],
                grid,
                self.extrapolate_payoff,
                self.flat_payoff_extrapolation,
                option_type,
              ) *
              (if self.oas.empty() {
                1.0
              } else {
                @math.exp(
                  -self.oas.get().value() * (previous_time - expiry_time),
                )
              })
          }
          probability_npv0[probability_index][state_index] = probability_price
        }
      }
      if expiry > settlement {
        let mut floating_npv = 0.0
        for leg_index in floating_index..<floating_coupons.length() {
          let amount = if swap_arguments.floating_is_redemption_flow[leg_index] {
            floating_coupons[leg_index]
          } else {
            let floating_rate = match overnight_coupons[leg_index] {
              Some(coupon) =>
                model.compounded_rate(
                  coupon,
                  reference_date=expiry,
                  y=state,
                  yts=forwarding_curve,
                )
              None =>
                model.forward_rate(
                  swap_arguments.floating_fixing_dates[leg_index],
                  reference_date=expiry,
                  y=state,
                  ibor_index=@swaps.NonstandardSwap::iborIndex(swap),
                )
            }
            swap_arguments.floating_nominal[leg_index] *
            swap_arguments.floating_accrual_times[leg_index] *
            (
              swap_arguments.floating_gearings[leg_index] * floating_rate +
              swap_arguments.floating_spreads[leg_index]
            )
          }
          let spread_discount = self.oas_spread_discount(
            model,
            expiry,
            floating_pay_dates[leg_index],
          )
          floating_npv += amount *
            model.zerobond_date(
              floating_pay_dates[leg_index],
              reference_date=expiry,
              y=state,
              yts=self.discount_curve,
            ) *
            spread_discount
        }
        let mut fixed_npv = 0.0
        for leg_index in fixed_index..<fixed_coupons.length() {
          let spread_discount = self.oas_spread_discount(
            model,
            expiry,
            fixed_pay_dates[leg_index],
          )
          fixed_npv += fixed_coupons[leg_index] *
            model.zerobond_date(
              fixed_pay_dates[leg_index],
              reference_date=expiry,
              y=state,
              yts=self.discount_curve,
            ) *
            spread_discount
        }
        let sign = if option_type == @valuation.Call { 1.0 } else { -1.0 }
        let (rebate, rebate_date) = match rebated_exercise {
          Some(rebated) =>
            (rebated.rebate(index), rebated.rebate_payment_date(index))
          None => (0.0, expiry)
        }
        let rebate_discount = self.oas_spread_discount(
          model, expiry, rebate_date,
        )
        let exercise_value = (
            sign * (floating_npv - fixed_npv) +
            rebate *
            model.zerobond_date(
              rebate_date,
              reference_date=expiry,
              y=state,
              yts=self.discount_curve,
            ) *
            rebate_discount
          ) /
          model.numeraire(expiry_time, y=state, yts=self.discount_curve)
        if self.probabilities != None {
          if index == last_index {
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
        let old = probability_npv0[probability_index]
        probability_npv0[probability_index] = probability_npv1[probability_index]
        probability_npv1[probability_index] = old
      }
    }
    expiry1_time = Some(expiry_time)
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
