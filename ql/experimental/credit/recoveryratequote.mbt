// Ported from QuantLib v1.44 ql/experimental/credit/recoveryratequote.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/recoveryratequote.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Jose Aparicio

///|
pub struct RecoveryRateQuote {
  priv node : @observe.Node
  priv mut recovery_rate : Double
  priv mut seniority_ : Seniority
}

///|
pub fn RecoveryRateQuote::new(
  value? : Double,
  seniority? : Seniority,
) -> RecoveryRateQuote raise @base.QlError {
  let value = value.unwrap_or(@base.null())
  @base.ql_require(
    @base.is_null(value) || (value >= 0.0 && value <= 1.0),
    "Recovery value must be a fractional unit.",
  )
  {
    node: @observe.Node::new(),
    recovery_rate: value,
    seniority_: seniority.unwrap_or(NoSeniority),
  }
}

///|
pub fn RecoveryRateQuote::conventional_recovery(
  seniority : Seniority,
) -> Double raise @base.QlError {
  // QuantLib's conventional array has five entries, while NoSeniority is the
  // sixth enum value. Indexing it would be out of bounds in the C++ source.
  match seniority {
    SecDom => 0.65
    SnrFor => 0.4
    SubLT2 => 0.2
    JrSubT2 => 0.2
    PrefT1 => 0.15
    NoSeniority => @base.ql_fail("no conventional recovery for NoSeniority")
  }
}

///|
pub fn RecoveryRateQuote::seniority(self : RecoveryRateQuote) -> Seniority {
  self.seniority_
}

///|
pub fn RecoveryRateQuote::value(
  self : RecoveryRateQuote,
) -> Double raise @base.QlError {
  @base.ql_ensure(self.is_valid(), "invalid Recovery Quote")
  self.recovery_rate
}

///|
pub fn RecoveryRateQuote::is_valid(self : RecoveryRateQuote) -> Bool {
  !@base.is_null(self.recovery_rate)
}

///|
pub fn RecoveryRateQuote::set_value(
  self : RecoveryRateQuote,
  value? : Double,
) -> Double {
  let value = value.unwrap_or(@base.null())
  let diff = value - self.recovery_rate
  if diff != 0.0 {
    self.recovery_rate = value
    self.node.touch()
  }
  diff
}

///|
pub fn RecoveryRateQuote::reset(self : RecoveryRateQuote) -> Unit {
  ignore(self.set_value())
  self.seniority_ = NoSeniority
}

///|
pub impl @observe.Observable for RecoveryRateQuote with fn node(self) {
  self.node
}

///|
pub impl @quotes.Quote for RecoveryRateQuote with fn value(self) raise @base.QlError {
  self.value()
}

///|
pub impl @quotes.Quote for RecoveryRateQuote with fn is_valid(self) {
  self.is_valid()
}

///|
pub impl Compare for Seniority with fn compare(self, other) {
  let ordinal = fn(value : Seniority) -> Int32 {
    match value {
      SecDom => 0
      SnrFor => 1
      SubLT2 => 2
      JrSubT2 => 3
      PrefT1 => 4
      NoSeniority => 5
    }
  }
  ordinal(self).compare(ordinal(other))
}

///|
pub fn RecoveryRateQuote::make_isda_map(
  recoveries : ArrayView[Double],
) -> @sorted_map.SortedMap[Seniority, Double] {
  let result = @sorted_map.SortedMap::new()
  let seniorities = [SecDom, SnrFor, SubLT2, JrSubT2, PrefT1, NoSeniority]
  for index in 0..<recoveries.length() {
    if index < seniorities.length() {
      result.set(seniorities[index], recoveries[index])
    }
  }
  result
}

///|
pub fn make_isda_conv_map() -> @sorted_map.SortedMap[Seniority, Double] {
  RecoveryRateQuote::make_isda_map([0.65, 0.4, 0.2, 0.2, 0.15])
}
