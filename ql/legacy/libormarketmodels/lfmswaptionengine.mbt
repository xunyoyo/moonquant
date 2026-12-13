// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen

///|
/// LIBOR forward model swaption engine based on Black's formula.
pub struct LfmSwaptionEngine {
  priv base : @framework.GenericModelEngine[
    &LiborForwardModelBehavior,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv discount_curve : @observe.Handle[&@yield_curve.YieldTermStructure]
}

///|
pub fn LfmSwaptionEngine::new(
  model : &LiborForwardModelBehavior,
  discount_curve : @observe.Handle[&@yield_curve.YieldTermStructure],
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @rates_options.SwaptionResults::new(),
    model,
  )
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(discount_curve),
  )
  { base, discount_curve, }
}

///|
/// Prices the swaption after adjusting the strike and forward for the swap spread.
pub fn LfmSwaptionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  @base.ql_require(
    arguments.settlement_method != Some(@rates_options.ParYieldCurve),
    "cash settled (ParYieldCurve) swaptions not priced with Lfm engine",
  )

  // Missing arguments would cause invalid dereferences or subscripts (D0317).
  guard arguments.swap is Some(swap) else { @base.ql_fail("swap not set") }
  let swap_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=self.discount_curve,
    include_settlement_date_flows=false,
  )
  @swapbase.set_swap_pricing_engine(swap, swap_engine)

  let spread = @swapbase.FixedVsFloatingSwap::spread(swap)
  let floating_leg_bps = @swapbase.FixedVsFloatingSwap::floating_leg_bps(swap)
  let fixed_leg_bps = @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)
  let correction = spread * (floating_leg_bps / fixed_leg_bps).abs()
  let fixed_rate = @swapbase.FixedVsFloatingSwap::fixed_rate(swap) - correction
  let fair_rate = @swapbase.FixedVsFloatingSwap::fair_rate(swap) - correction

  let volatility = self.base.model().get().getSwaptionVolatilityMatrix()
  let reference_date = @curvebase.TermStructure::reference_date(volatility)
  let day_counter = @curvebase.TermStructure::day_counter(volatility)
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("exercise not set")
  }
  let exercise_time = day_counter.year_fraction(
    reference_date,
    exercise.date_at(0),
  )
  guard arguments.fixed_pay_dates.last() is Some(last_payment) else {
    @base.ql_fail("no fixed payment dates")
  }
  let payment_time = day_counter.year_fraction(reference_date, last_payment)
  guard arguments.fixed_reset_dates.get(0) is Some(first_reset) else {
    @base.ql_fail("no fixed reset dates")
  }
  let swap_length = payment_time -
    day_counter.year_fraction(reference_date, first_reset)

  let option_type = match arguments.swap_type {
    @swapbase.Payer => @valuation.Call
    @swapbase.Receiver => @valuation.Put
  }
  let vol = @swaption.SwaptionVolatilityStructure::volatility_time_length(
    volatility,
    exercise_time,
    swap_length,
    fair_rate,
    extrapolate=true,
  )
  let basis_point = 1.0e-4
  let value = @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap) /
    basis_point *
    @formulas.black_formula(
      option_type,
      fixed_rate,
      fair_rate,
      vol * exercise_time.sqrt(),
    )
  self.base.get_results().set_values(value~)
}

///|
pub impl @observe.Observable for LfmSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for LfmSwaptionEngine with fn core(self) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for LfmSwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for LfmSwaptionEngine with fn calculate(
  self,
) raise {
  LfmSwaptionEngine::calculate(self)
}

///|
pub impl @valuation.AbstractPricingEngine for LfmSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}
