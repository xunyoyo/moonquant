// Ported from QuantLib v1.44 ql/exchangerate.hpp.
// Ported from QuantLib v1.44 ql/exchangerate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl
// Copyright (C) 2004 Decillion Pty(Ltd)

///|
#derive(Eq, Debug)
pub(all) enum Type {
  Direct
  Derived
}

///|
pub struct ExchangeRate {
  priv source_ : @currency.Currency
  priv target_ : @currency.Currency
  priv rate_ : Double
  priv type_ : Type
  priv chain_ : Array[ExchangeRate]
}

///|
pub impl Default for ExchangeRate with fn default() {
  ExchangeRate::empty()
}

///|
pub fn ExchangeRate::new(
  source : @currency.Currency,
  target : @currency.Currency,
  rate : Double,
) -> ExchangeRate {
  { source_: source, target_: target, rate_: rate, type_: Direct, chain_: [], }
}

///|
pub fn ExchangeRate::empty() -> ExchangeRate {
  {
    source_: Default::default(),
    target_: Default::default(),
    rate_: @base.null(),
    type_: Direct,
    chain_: [],
  }
}

///|
pub fn ExchangeRate::source(self : ExchangeRate) -> @currency.Currency {
  self.source_
}

///|
pub fn ExchangeRate::target(self : ExchangeRate) -> @currency.Currency {
  self.target_
}

///|
pub fn ExchangeRate::type_(self : ExchangeRate) -> Type {
  self.type_
}

///|
pub fn ExchangeRate::rate(self : ExchangeRate) -> Double {
  self.rate_
}

///|
pub fn ExchangeRate::exchange(
  self : ExchangeRate,
  amount : Money,
) -> Money raise @base.QlError {
  match self.type_ {
    Direct =>
      if amount.currency() == self.source_ {
        Money::new(self.target_, amount.value() * self.rate_)
      } else if amount.currency() == self.target_ {
        Money::new(self.source_, amount.value() / self.rate_)
      } else {
        @base.ql_fail("exchange rate not applicable")
      }
    Derived => {
      @base.ql_require(
        self.chain_.length() == 2,
        "invalid derived exchange rate",
      )
      let first = self.chain_[0]
      let second = self.chain_[1]
      if amount.currency() == first.source() ||
        amount.currency() == first.target() {
        second.exchange(first.exchange(amount))
      } else if amount.currency() == second.source() ||
        amount.currency() == second.target() {
        first.exchange(second.exchange(amount))
      } else {
        @base.ql_fail("exchange rate not applicable")
      }
    }
  }
}

///|
pub fn ExchangeRate::chain(
  r1 : ExchangeRate,
  r2 : ExchangeRate,
) -> ExchangeRate raise @base.QlError {
  let (source, target, rate) = if r1.source_ == r2.source_ {
    (r1.target_, r2.target_, r2.rate_ / r1.rate_)
  } else if r1.source_ == r2.target_ {
    (r1.target_, r2.source_, 1.0 / (r1.rate_ * r2.rate_))
  } else if r1.target_ == r2.source_ {
    (r1.source_, r2.target_, r1.rate_ * r2.rate_)
  } else if r1.target_ == r2.target_ {
    (r1.source_, r2.source_, r1.rate_ / r2.rate_)
  } else {
    @base.ql_fail("exchange rates not chainable")
  }
  {
    source_: source,
    target_: target,
    rate_: rate,
    type_: Derived,
    chain_: [r1, r2],
  }
}
