// Ported from QuantLib v1.44 ql/experimental/basismodels/swaptioncfs.hpp.
// Ported from QuantLib v1.44 ql/experimental/basismodels/swaptioncfs.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Sebastian Schlenkrich

///|
/// Ibor leg cash flows represented as deterministic discounting cash flows.
pub struct IborLegCashFlows {
  priv ref_date_ : @time.Date
  priv float_leg_ : Array[&@core.CashFlow]
  priv float_times_ : Array[Double]
  priv float_weights_ : Array[Double]
}

///|
/// Default constructor from swaptioncfs.hpp:48. The reference date is null.
pub fn IborLegCashFlows::new_empty() -> IborLegCashFlows {
  {
    ref_date_: Default::default(),
    float_leg_: [],
    float_times_: [],
    float_weights_: [],
  }
}

///|
pub fn IborLegCashFlows::new(
  ibor_leg : Array[&@core.CashFlow],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  cont_tenor_spread~ : Bool = true,
) -> IborLegCashFlows raise @base.QlError {
  let ref_date = @curvebase.TermStructure::reference_date(discount_curve.get())
  let float_leg : Array[&@core.CashFlow] = []
  let mut float_idx = 0
  while float_idx + 1 < ibor_leg.length() &&
        ref_date > cashflow_coupon(ibor_leg[float_idx]).accrual_start_date() {
    float_idx += 1
  }
  if ibor_leg.length() > 0 &&
    ref_date <= cashflow_coupon(ibor_leg[float_idx]).accrual_start_date() {
    let first_coupon = cashflow_coupon(ibor_leg[float_idx])
    float_leg.push(
      @core.SimpleCashFlow::new(
        @core.Coupon::nominal(first_coupon),
        @core.Coupon::accrual_start_date(first_coupon),
      ),
    )
    for k in float_idx..<ibor_leg.length() {
      let coupon = cashflow_coupon(ibor_leg[k])
      let start_date = @core.Coupon::accrual_start_date(coupon)
      let end_date = @core.Coupon::accrual_end_date(coupon)
      let accrual_period = @core.Coupon::accrual_period(coupon)
      let libor_forward_rate = @core.Coupon::rate(coupon)
      let disc_forward_rate = (
          @yield.YieldTermStructure::discount(discount_curve.get(), start_date) /
          @yield.YieldTermStructure::discount(discount_curve.get(), end_date) -
          1.0
        ) /
        accrual_period
      let (spread, pay_date) = if cont_tenor_spread {
        (
          (
            (1.0 + accrual_period * libor_forward_rate) /
            (1.0 + accrual_period * disc_forward_rate) -
            1.0
          ) /
          accrual_period,
          start_date,
        )
      } else {
        (libor_forward_rate - disc_forward_rate, @observe.Event::date(coupon))
      }
      float_leg.push(
        @core.FixedRateCoupon::new(
          pay_date,
          @core.Coupon::nominal(coupon),
          spread,
          @core.Coupon::day_counter(coupon),
          start_date,
          end_date,
        ),
      )
    }
    let last_coupon = cashflow_coupon(ibor_leg[ibor_leg.length() - 1])
    float_leg.push(
      @core.SimpleCashFlow::new(
        -1.0 * @core.Coupon::nominal(last_coupon),
        @core.Coupon::accrual_end_date(last_coupon),
      ),
    )
  }
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let float_times : Array[Double] = []
  let float_weights : Array[Double] = []
  for cashflow in float_leg {
    float_times.push(
      day_counter.year_fraction(ref_date, @observe.Event::date(cashflow)),
    )
    float_weights.push(@core.CashFlow::amount(cashflow))
  }
  {
    ref_date_: ref_date,
    float_leg_: float_leg,
    float_times_: float_times,
    float_weights_: float_weights,
  }
}

///|
/// This and the following Ibor leg inspectors return copies per K0033.
pub fn IborLegCashFlows::floatLeg(
  self : IborLegCashFlows,
) -> Array[&@core.CashFlow] {
  self.float_leg_.copy()
}

///|
pub fn IborLegCashFlows::floatTimes(self : IborLegCashFlows) -> Array[Double] {
  self.float_times_.copy()
}

///|
pub fn IborLegCashFlows::floatWeights(self : IborLegCashFlows) -> Array[Double] {
  self.float_weights_.copy()
}

///|
/// Fixed and floating swap cash flows with discounting weights.
pub struct SwapCashFlows {
  priv ibor_leg_cashflows : IborLegCashFlows
  priv fixed_leg_ : Array[&@core.CashFlow]
  priv fixed_times_ : Array[Double]
  priv fixed_weights_ : Array[Double]
  priv annuity_weights_ : Array[Double]
}

///|
/// Default constructor from swaptioncfs.hpp:65. Both legs are empty.
pub fn SwapCashFlows::new_empty() -> SwapCashFlows {
  {
    ibor_leg_cashflows: IborLegCashFlows::new_empty(),
    fixed_leg_: [],
    fixed_times_: [],
    fixed_weights_: [],
    annuity_weights_: [],
  }
}

///|
/// Explicit base conversion for C++ public inheritance between concrete types.
pub fn SwapCashFlows::as_ibor_leg_cash_flows(
  self : SwapCashFlows,
) -> IborLegCashFlows {
  self.ibor_leg_cashflows
}

///|
pub fn SwapCashFlows::new(
  swap : &@swapbase.FixedVsFloatingSwap,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  cont_tenor_spread~ : Bool = true,
) -> SwapCashFlows raise @base.QlError {
  let ibor_leg_cashflows = IborLegCashFlows::new(
    @swapbase.FixedVsFloatingSwap::floating_leg(swap),
    discount_curve,
    cont_tenor_spread~,
  )
  let ref_date = ibor_leg_cashflows.ref_date_
  let fixed_leg : Array[&@core.CashFlow] = []
  for cashflow in @swapbase.FixedVsFloatingSwap::fixed_leg(swap) {
    let coupon = cashflow_coupon(cashflow)
    if @core.Coupon::accrual_start_date(coupon) >= ref_date {
      fixed_leg.push(cashflow)
    }
  }
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let fixed_times : Array[Double] = []
  let fixed_weights : Array[Double] = []
  let annuity_weights : Array[Double] = []
  for cashflow in fixed_leg {
    fixed_times.push(
      day_counter.year_fraction(ref_date, @observe.Event::date(cashflow)),
    )
    fixed_weights.push(@core.CashFlow::amount(cashflow))
    match @core.CashFlow::as_coupon(cashflow) {
      Some(coupon) =>
        annuity_weights.push(
          @core.Coupon::nominal(coupon) * @core.Coupon::accrual_period(coupon),
        )
      None => ()
    }
  }
  {
    ibor_leg_cashflows,
    fixed_leg_: fixed_leg,
    fixed_times_: fixed_times,
    fixed_weights_: fixed_weights,
    annuity_weights_: annuity_weights,
  }
}

///|
/// These swap inspectors return copies per K0033.
pub fn SwapCashFlows::floatLeg(self : SwapCashFlows) -> Array[&@core.CashFlow] {
  self.ibor_leg_cashflows.floatLeg()
}

///|
pub fn SwapCashFlows::floatTimes(self : SwapCashFlows) -> Array[Double] {
  self.ibor_leg_cashflows.floatTimes()
}

///|
pub fn SwapCashFlows::floatWeights(self : SwapCashFlows) -> Array[Double] {
  self.ibor_leg_cashflows.floatWeights()
}

///|
pub fn SwapCashFlows::fixedLeg(self : SwapCashFlows) -> Array[&@core.CashFlow] {
  self.fixed_leg_.copy()
}

///|
pub fn SwapCashFlows::fixedTimes(self : SwapCashFlows) -> Array[Double] {
  self.fixed_times_.copy()
}

///|
pub fn SwapCashFlows::fixedWeights(self : SwapCashFlows) -> Array[Double] {
  self.fixed_weights_.copy()
}

///|
pub fn SwapCashFlows::annuityWeights(self : SwapCashFlows) -> Array[Double] {
  self.annuity_weights_.copy()
}

///|
/// Swaption cash flows with times for future exercise dates.
pub struct SwaptionCashFlows {
  priv swap_cashflows : SwapCashFlows
  priv swaption_ : @rates_options.Swaption?
  priv exercise_times_ : Array[Double]
}

///|
/// Default constructor from swaptioncfs.hpp:84. The swaption pointer is null.
pub fn SwaptionCashFlows::new_empty() -> SwaptionCashFlows {
  {
    swap_cashflows: SwapCashFlows::new_empty(),
    swaption_: None,
    exercise_times_: [],
  }
}

///|
/// Explicit base conversion for C++ public inheritance between concrete types.
pub fn SwaptionCashFlows::as_swap_cash_flows(
  self : SwaptionCashFlows,
) -> SwapCashFlows {
  self.swap_cashflows
}

///|
pub fn SwaptionCashFlows::as_ibor_leg_cash_flows(
  self : SwaptionCashFlows,
) -> IborLegCashFlows {
  self.swap_cashflows.as_ibor_leg_cash_flows()
}

///|
pub fn SwaptionCashFlows::new(
  swaption : @rates_options.Swaption,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  cont_tenor_spread~ : Bool = true,
) -> SwaptionCashFlows raise @base.QlError {
  let swap_cashflows = SwapCashFlows::new(
    @rates_options.Swaption::underlying(swaption),
    discount_curve,
    cont_tenor_spread~,
  )
  let ref_date = swap_cashflows.ibor_leg_cashflows.ref_date_
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let exercise_times : Array[Double] = []
  for
    date in @valuation.Exercise::dates(
      @rates_options.Swaption::exercise(swaption),
    ) {
    if date > ref_date {
      exercise_times.push(day_counter.year_fraction(ref_date, date))
    }
  }
  {
    swap_cashflows,
    swaption_: Some(swaption),
    exercise_times_: exercise_times,
  }
}

///|
/// Inherited collection inspectors return copies through their base per K0033.
pub fn SwaptionCashFlows::floatLeg(
  self : SwaptionCashFlows,
) -> Array[&@core.CashFlow] {
  self.swap_cashflows.floatLeg()
}

///|
pub fn SwaptionCashFlows::floatTimes(self : SwaptionCashFlows) -> Array[Double] {
  self.swap_cashflows.floatTimes()
}

///|
pub fn SwaptionCashFlows::floatWeights(
  self : SwaptionCashFlows,
) -> Array[Double] {
  self.swap_cashflows.floatWeights()
}

///|
pub fn SwaptionCashFlows::fixedLeg(
  self : SwaptionCashFlows,
) -> Array[&@core.CashFlow] {
  self.swap_cashflows.fixedLeg()
}

///|
pub fn SwaptionCashFlows::fixedTimes(self : SwaptionCashFlows) -> Array[Double] {
  self.swap_cashflows.fixedTimes()
}

///|
pub fn SwaptionCashFlows::fixedWeights(
  self : SwaptionCashFlows,
) -> Array[Double] {
  self.swap_cashflows.fixedWeights()
}

///|
pub fn SwaptionCashFlows::annuityWeights(
  self : SwaptionCashFlows,
) -> Array[Double] {
  self.swap_cashflows.annuityWeights()
}

///|
pub fn SwaptionCashFlows::swaption(
  self : SwaptionCashFlows,
) -> @rates_options.Swaption? {
  self.swaption_
}

///|
/// Exercise times are returned as a copy per K0033.
pub fn SwaptionCashFlows::exerciseTimes(
  self : SwaptionCashFlows,
) -> Array[Double] {
  self.exercise_times_.copy()
}

///|
fn cashflow_coupon(
  cashflow : &@core.CashFlow,
) -> &@core.Coupon raise @base.QlError {
  match @core.CashFlow::as_coupon(cashflow) {
    Some(coupon) => coupon
    None => @base.ql_fail("FloatingLeg CashFlow is no Coupon.")
  }
}
