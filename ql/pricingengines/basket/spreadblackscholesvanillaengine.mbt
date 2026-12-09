// Ported from QuantLib v1.44 ql/pricingengines/basket/spreadblackscholesvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/spreadblackscholesvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// Shared engine state. The two processes and correlation are protected in C++ (K0016).
pub struct SpreadBlackScholesVanillaEngineBase {
  core : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  process1 : @equity.GeneralizedBlackScholesProcess
  process2 : @equity.GeneralizedBlackScholesProcess
  correlation : Double
}

///|
pub fn SpreadBlackScholesVanillaEngineBase::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
) -> Self raise @base.QlError {
  let core = basket_engine_core()
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process1),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process2),
  )
  { core, process1, process2, correlation, }
}

///|
pub(open) trait SpreadBlackScholesVanillaEngine: @options.BasketOptionEngine {
  fn spread_base(Self) -> SpreadBlackScholesVanillaEngineBase
  // The protected C++ pricing overload.
  fn calculate_spread(
    Self,
    Double,
    Double,
    Double,
    @valuation.OptionType,
    Double,
    Double,
    Double,
  ) -> Double raise
  fn calculate_from_arguments(Self) -> Unit raise = _
}

///|
impl SpreadBlackScholesVanillaEngine with fn calculate_from_arguments(self) raise {
  let state = self.spread_base()
  let arguments = state.core.get_arguments()
  let exercise = basket_exercise(arguments)
  // Mirrors the cast in spreadblackscholesvanillaengine.cpp:38 (D0246, K0053).
  let european_exercise = exercise.as_european_exercise()
  @base.ql_require(european_exercise is Some(_), "not an European exercise")
  let spread = match arguments.payoff {
    Some(payoff) => @options.as_spread_basket_payoff(payoff)
    None => None
  }
  let spread = match spread {
    Some(spread) => spread
    None => @base.ql_fail(" spread payoff expected")
  }
  let payoff = @instruments.as_plain_vanilla_payoff(spread.payoff)
  @base.ql_require(payoff is Some(_), "non-plain payoff given")
  let payoff = payoff.unwrap()
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let maturity = @valuation.Exercise::last_date(european_exercise.unwrap())
  let f1 = spread_forward(state.process1, maturity)
  let f2 = spread_forward(state.process2, maturity)
  let variance1 = @equityfx.BlackVolTermStructure::black_variance(
    state.process1.black_volatility().get(),
    maturity,
    f1,
  )
  let variance2 = @equityfx.BlackVolTermStructure::black_variance(
    state.process2.black_volatility().get(),
    maturity,
    f2,
  )
  let discount = @yield.YieldTermStructure::discount(
    state.process1.risk_free_rate().get(),
    maturity,
  )
  let value = self.calculate_spread(
    f1, f2, strike, option_type, variance1, variance2, discount,
  )
  state.core.get_results().instrument_results.set_values(value~)
}

///|
fn spread_forward(
  process : @equity.GeneralizedBlackScholesProcess,
  maturity : @time.Date,
) -> Double raise @base.QlError {
  let spot = process.state_variable().get().value()
  let interest = @yield.YieldTermStructure::discount(
    process.risk_free_rate().get(),
    maturity,
  )
  let dividends = @yield.YieldTermStructure::discount(
    process.dividend_yield().get(),
    maturity,
  )
  spot / interest * dividends
}
