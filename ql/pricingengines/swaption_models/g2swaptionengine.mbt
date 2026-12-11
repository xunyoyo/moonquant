///|
// Ported from QuantLib v1.44 ql/pricingengines/swaption/g2swaptionengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Mike Parker

///|
/// European swaption engine using the two-factor G2++ model.
pub struct G2SwaptionEngine {
  priv base : @framework.GenericModelEngine[
    @twofactormodels.G2,
    @rates_options.SwaptionArguments,
    @rates_options.SwaptionResults,
  ]
  priv range : Double
  priv intervals : Int32
}

///|
/// Constructs the engine with the integration range and interval count.
pub fn G2SwaptionEngine::new(
  model : @twofactormodels.G2,
  range : Double,
  intervals : Int32,
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @rates_options.SwaptionArguments::new(),
    @rates_options.SwaptionResults::new(),
    model,
  )
  { base, range, intervals, }
}

///|
/// Prices a physically settled swaption, adjusting the fixed rate for the
/// floating-leg spread before integrating the G2 conditional swap value.
pub fn G2SwaptionEngine::calculate(self : Self) -> Unit raise @base.QlError {
  let engine = self.base
  let arguments = engine.get_arguments()
  @base.ql_require(
    arguments.settlement_type == @rates_options.Physical,
    "cash-settled swaptions not priced with G2 engine",
  )
  let model = engine.model().get()
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("swap not set")
  }
  let swap_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=@twofactormodels.G2::term_structure(model),
    include_settlement_date_flows=false,
  )
  @swapbase.set_swap_pricing_engine(swap, swap_engine)
  @base.ql_wrap(fn() raise {
    @valuation.AbstractPricingEngine::calculate(swap_engine)
  })
  let correction = @base.ql_wrap(fn() raise {
    @swapbase.FixedVsFloatingSwap::spread(swap) *
    (@swapbase.FixedVsFloatingSwap::floating_leg_bps(swap) /
    @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)).abs()
  })
  let fixed_rate = @swapbase.FixedVsFloatingSwap::fixed_rate(swap) - correction
  let value = @base.ql_wrap(fn() raise {
    @twofactormodels.G2::swaption(
      model,
      arguments,
      fixed_rate,
      self.range,
      self.intervals,
    )
  })
  engine.get_results().set_values(value~)
}

///|
pub impl @observe.Observable for G2SwaptionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @rates_options.SwaptionEngine for G2SwaptionEngine with fn core(self) {
  self.base.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for G2SwaptionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for G2SwaptionEngine with fn calculate(
  self,
) raise {
  G2SwaptionEngine::calculate(self)
}

///|
pub impl @valuation.AbstractPricingEngine for G2SwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}
