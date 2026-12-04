// Ported from QuantLib v1.44 `ql/instruments/vanillaoption.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl
//
// Ported from QuantLib v1.44 `ql/instruments/oneassetoption.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl
//
// Ported from QuantLib v1.44 `ql/event.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2005 Joseph Wang

///|
pub(all) enum OptionType {
  Call
  Put
}

///|
pub(all) struct EuropeanOptionArguments {
  option_type : OptionType
  strike : Double
  expiry : @time.Date
}

///|
struct EuropeanOption {
  value : @observe.LazyObject[Double]
}

///|
pub fn EuropeanOption::new(
  arguments : EuropeanOptionArguments,
  engine : @valuation.PricingEngine[EuropeanOptionArguments, Double],
) -> EuropeanOption raise @base.QlError {
  @base.ql_require(
    arguments.strike >= 0.0 && arguments.strike.is_finite(),
    "strike must be nonnegative and finite",
  )
  let value = @observe.LazyObject::new(fn() raise {
    let settings = @observe.Settings::current()
    let evaluation_date = match settings.evaluation_date() {
      Some(date) => date
      None => @base.ql_fail("evaluation date must be set")
    }
    if evaluation_date > arguments.expiry ||
      (
        evaluation_date == arguments.expiry &&
        !settings.include_reference_date_events()
      ) {
      0.0
    } else {
      engine.calculate(arguments)
    }
  })
  let node = @observe.Observable::node(value)
  node.register_with(@observe.Observable::node(engine))
  node.register_with(@observe.Settings::node())
  { value, }
}

///|
pub impl @observe.Observable for EuropeanOption with fn node(self) {
  @observe.Observable::node(self.value)
}

///|
pub fn EuropeanOption::npv(self : EuropeanOption) -> Double raise {
  self.value.get()
}
