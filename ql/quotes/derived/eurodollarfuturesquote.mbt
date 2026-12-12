// Ported from QuantLib v1.44 ql/quotes/eurodollarfuturesquote.hpp.
// Ported from QuantLib v1.44 ql/quotes/eurodollarfuturesquote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud

///|
/// Implied standard deviation quote for a Eurodollar futures option.
pub struct EurodollarFuturesImpliedStdDevQuote {
  priv lazy_value : @observe.LazyObject[Double]
  priv forward : @observe.Handle[&@quotes.Quote]
  priv call_price : @observe.Handle[&@quotes.Quote]
  priv put_price : @observe.Handle[&@quotes.Quote]
  priv strike : Double
  priv guess : Ref[Double]
  priv accuracy : Double
  priv max_iter : UInt32
}

///|
pub fn EurodollarFuturesImpliedStdDevQuote::new(
  forward : @observe.Handle[&@quotes.Quote],
  call_price : @observe.Handle[&@quotes.Quote],
  put_price : @observe.Handle[&@quotes.Quote],
  strike : Double,
  guess~ : Double = 0.15,
  accuracy~ : Double = 1.0e-6,
  max_iter~ : UInt32 = 100U,
) -> EurodollarFuturesImpliedStdDevQuote raise @base.QlError {
  let strike = 100.0 - strike
  let guess_state = Ref(guess)
  let lazy_value = @observe.LazyObject::new_with_initial(guess, fn() raise {
    let forward_value = 100.0 - @quotes.Quote::value(forward.get())
    let implied_stdev = if strike > forward_value {
      @formulas.black_formula_implied_std_dev(
        @valuation.OptionType::Call,
        strike,
        forward_value,
        @quotes.Quote::value(put_price.get()),
        discount=1.0,
        displacement=0.0,
        guess=guess_state.val,
        accuracy~,
        max_iterations=max_iter,
      )
    } else {
      @formulas.black_formula_implied_std_dev(
        @valuation.OptionType::Put,
        strike,
        forward_value,
        @quotes.Quote::value(call_price.get()),
        discount=1.0,
        displacement=0.0,
        guess=guess_state.val,
        accuracy~,
        max_iterations=max_iter,
      )
    }
    guess_state.val = implied_stdev
    implied_stdev
  })
  @observe.LazyObjectBehavior::base(lazy_value)
  .node()
  .register_with(@observe.Observable::node(forward))
  @observe.LazyObjectBehavior::base(lazy_value)
  .node()
  .register_with(@observe.Observable::node(call_price))
  @observe.LazyObjectBehavior::base(lazy_value)
  .node()
  .register_with(@observe.Observable::node(put_price))
  {
    lazy_value,
    forward,
    call_price,
    put_price,
    strike,
    guess: guess_state,
    accuracy,
    max_iter,
  }
}

///|
pub fn EurodollarFuturesImpliedStdDevQuote::value(
  self : EurodollarFuturesImpliedStdDevQuote,
) -> Double raise {
  self.lazy_value.get()
}

///|
pub fn EurodollarFuturesImpliedStdDevQuote::is_valid(
  self : EurodollarFuturesImpliedStdDevQuote,
) -> Bool {
  if self.forward.empty() ||
    !(@quotes.Quote::is_valid(self.forward.get()) catch { _ => false }) {
    false
  } else {
    let forward_value = 100.0 -
      (@quotes.Quote::value(self.forward.get()) catch { _ => 0.0 })
    if self.strike > forward_value {
      !self.put_price.empty() &&
      (@quotes.Quote::is_valid(self.put_price.get()) catch { _ => false })
    } else {
      !self.call_price.empty() &&
      (@quotes.Quote::is_valid(self.call_price.get()) catch { _ => false })
    }
  }
}

///|
pub fn EurodollarFuturesImpliedStdDevQuote::update(
  self : EurodollarFuturesImpliedStdDevQuote,
) -> Unit {
  self.lazy_value.update()
}

///|
pub impl @observe.Observable for EurodollarFuturesImpliedStdDevQuote with fn node(
  self,
) {
  @observe.Observable::node(self.lazy_value)
}

///|
pub impl @quotes.Quote for EurodollarFuturesImpliedStdDevQuote with fn is_valid(
  self,
) {
  self.is_valid()
}

///|
pub impl @quotes.Quote for EurodollarFuturesImpliedStdDevQuote with fn value(
  self,
) {
  @base.ql_wrap(fn() raise { self.value() })
}
