// Ported from QuantLib v1.44 ql/instruments/impliedvolatility.hpp.
// Ported from QuantLib v1.44 ql/instruments/impliedvolatility.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 StatPro Italia srl

///|
/// Utilities for one asset implied volatility calculation.
pub struct ImpliedVolatilityHelper {}

///|
/// Find the volatility that makes the bound pricing engine match the target.
/// D0191 maps the instrument and engine pair to EngineBinding. The binding
/// prepares arguments once and recalculates the price for every Brent iteration.
pub fn ImpliedVolatilityHelper::calculate(
  binding : @valuation.EngineBinding,
  vol_quote : @quotes.SimpleQuote,
  target_value : Double,
  accuracy : Double,
  max_evaluations : Int32,
  min_vol : Double,
  max_vol : Double,
) -> Double raise {
  let price = binding.price_function()
  let error = ImpliedVolatilityPriceError::{ vol_quote, target_value, price, }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(max_evaluations)
  let guess = (min_vol + max_vol) / 2.0
  solver.solve_with_bracket(error, accuracy, guess, min_vol, max_vol)
}

///|
/// Error function used by Brent. Each evaluation updates the linked quote first.
priv struct ImpliedVolatilityPriceError {
  vol_quote : @quotes.SimpleQuote
  target_value : Double
  price : () -> Double raise
}

///|
impl @solvers1d.SolverFunction for ImpliedVolatilityPriceError with fn value(
  self,
  volatility,
) raise {
  self.vol_quote.set_value(volatility)
  (self.price)() - self.target_value
}

///|
impl @solvers1d.SolverFunction for ImpliedVolatilityPriceError with fn derivative(
  _self,
  _volatility,
) raise {
  None
}

///|
/// Clone a generalized Black-Scholes process with volatility driven by `quote`.
pub fn ImpliedVolatilityHelper::clone(
  process : @processes.GeneralizedBlackScholesProcess,
  vol_quote : @quotes.SimpleQuote,
) -> @processes.GeneralizedBlackScholesProcess raise @base.QlError {
  let black_volatility = process.black_volatility().get()
  let quote_handle = @quotes.quote_handle(vol_quote)
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
    @curvebase.TermStructure::reference_date(black_volatility),
    @curvebase.TermStructure::calendar(black_volatility),
    quote_handle,
    @curvebase.TermStructure::day_counter(black_volatility),
  )
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(fn(
      structure,
    ) {
      @observe.Observable::node(structure)
    },
  )
  volatility_handle.link_to(Some(volatility))
  @processes.GeneralizedBlackScholesProcess::new(
    process.state_variable(),
    process.dividend_yield(),
    process.risk_free_rate(),
    volatility_handle,
  )
}
