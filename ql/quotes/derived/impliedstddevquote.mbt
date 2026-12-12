// Ported from QuantLib v1.44 ql/quotes/impliedstddevquote.hpp.
// Ported from QuantLib v1.44 ql/quotes/impliedstddevquote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud

///|
/// Implied standard deviation quote for a forward option price.
pub struct ImpliedStdDevQuote {
  priv lazy_value : @observe.LazyObject[Double]
  priv forward : @observe.Handle[&@quotes.Quote]
  priv price : @observe.Handle[&@quotes.Quote]
  priv strike : Double
  priv option_type : @valuation.OptionType
  priv guess : Ref[Double]
  priv accuracy : Double
  priv max_iter : UInt32
}

///|
pub fn ImpliedStdDevQuote::new(
  option_type : @valuation.OptionType,
  forward : @observe.Handle[&@quotes.Quote],
  price : @observe.Handle[&@quotes.Quote],
  strike : Double,
  guess : Double,
  accuracy~ : Double = 1.0e-6,
  max_iter~ : UInt32 = 100U,
) -> ImpliedStdDevQuote raise @base.QlError {
  let guess_state = Ref(guess)
  let lazy_value = @observe.LazyObject::new_with_initial(guess, fn() raise {
    let black_price = @quotes.Quote::value(price.get())
    let implied_stdev = @formulas.black_formula_implied_std_dev(
      option_type,
      strike,
      @quotes.Quote::value(forward.get()),
      black_price,
      discount=1.0,
      displacement=0.0,
      guess=guess_state.val,
      accuracy~,
      max_iterations=max_iter,
    ) catch {
      @base.QlError::_ => 0.0
      error => raise error
    }
    guess_state.val = implied_stdev
    implied_stdev
  })
  @observe.LazyObjectBehavior::base(lazy_value)
  .node()
  .register_with(@observe.Observable::node(forward))
  @observe.LazyObjectBehavior::base(lazy_value)
  .node()
  .register_with(@observe.Observable::node(price))
  {
    lazy_value,
    forward,
    price,
    strike,
    option_type,
    guess: guess_state,
    accuracy,
    max_iter,
  }
}

///|
pub fn ImpliedStdDevQuote::value(self : ImpliedStdDevQuote) -> Double raise {
  self.lazy_value.get()
}

///|
pub fn ImpliedStdDevQuote::is_valid(self : ImpliedStdDevQuote) -> Bool {
  !self.price.empty() &&
  !self.forward.empty() &&
  (@quotes.Quote::is_valid(self.price.get()) catch { _ => false }) &&
  (@quotes.Quote::is_valid(self.forward.get()) catch { _ => false })
}

///|
pub fn ImpliedStdDevQuote::update(self : ImpliedStdDevQuote) -> Unit {
  self.lazy_value.update()
}

///|
pub impl @observe.Observable for ImpliedStdDevQuote with fn node(self) {
  @observe.Observable::node(self.lazy_value)
}

///|
pub impl @quotes.Quote for ImpliedStdDevQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl @quotes.Quote for ImpliedStdDevQuote with fn value(self) {
  @base.ql_wrap(fn() raise { self.value() })
}
