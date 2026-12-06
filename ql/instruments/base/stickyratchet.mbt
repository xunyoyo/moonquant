// Ported from QuantLib v1.44 ql/instruments/stickyratchet.hpp.
// Ported from QuantLib v1.44 ql/instruments/stickyratchet.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Giorgio Facchinetti

///|
/// Protected parameters shared by the sticky and ratchet payoff family (K0016).
pub struct DoubleStickyRatchetPayoffBase {
  type1 : Double
  type2 : Double
  gearing1 : Double
  gearing2 : Double
  gearing3 : Double
  spread1 : Double
  spread2 : Double
  spread3 : Double
  initial_value1 : Double
  initial_value2 : Double
  accrual_factor : Double
}

///|
pub fn DoubleStickyRatchetPayoffBase::new(
  type1 : Double,
  type2 : Double,
  gearing1 : Double,
  gearing2 : Double,
  gearing3 : Double,
  spread1 : Double,
  spread2 : Double,
  spread3 : Double,
  initial_value1 : Double,
  initial_value2 : Double,
  accrual_factor : Double,
) -> DoubleStickyRatchetPayoffBase {
  {
    type1,
    type2,
    gearing1,
    gearing2,
    gearing3,
    spread1,
    spread2,
    spread3,
    initial_value1,
    initial_value2,
    accrual_factor,
  }
}

///|
pub(open) trait StickyRatchetPayoff: @valuation.Payoff {
  fn base(Self) -> DoubleStickyRatchetPayoffBase
  fn payoff_name(Self) -> String
  fn name(Self) -> String = _
  fn description(Self) -> String = _
  fn evaluate(Self, Double) -> Double raise = _
}

///|
impl StickyRatchetPayoff with fn evaluate(self, forward) raise {
  let parameters = self.base()
  @base.ql_require(
    parameters.type1.abs() == 1.0 || parameters.type1 == 0.0,
    "unknown/illegal type1 value (only 0.0 and +/-1,0 are allowed))",
  )
  @base.ql_require(
    parameters.type2.abs() == 1.0 || parameters.type2 == 0.0,
    "unknown/illegal type2 value(only 0.0 and +/-1,0 are allowed)",
  )
  let swaplet = parameters.gearing3 * forward + parameters.spread3
  let effective_strike1 = parameters.gearing1 * parameters.initial_value1 +
    parameters.spread1
  let effective_strike2 = parameters.gearing2 * parameters.initial_value2 +
    parameters.spread2
  let effective_strike3 = parameters.type1 *
    parameters.type2 *
    (parameters.type2 * (swaplet - effective_strike2)).max(0.0)
  parameters.accrual_factor *
  (
    swaplet -
    parameters.type1 *
    (parameters.type1 * (swaplet - effective_strike1)).max(effective_strike3)
  )
}

///|
impl StickyRatchetPayoff with fn name(self) {
  self.payoff_name()
}

///|
impl StickyRatchetPayoff with fn description(self) {
  self.payoff_name()
}

///|

///|
/// Double sticky or ratchet payoff. Its name matches QuantLib's base payoff.
pub struct DoubleStickyRatchetPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn DoubleStickyRatchetPayoff::new(
  type1 : Double,
  type2 : Double,
  gearing1 : Double,
  gearing2 : Double,
  gearing3 : Double,
  spread1 : Double,
  spread2 : Double,
  spread3 : Double,
  initial_value1 : Double,
  initial_value2 : Double,
  accrual_factor : Double,
) -> DoubleStickyRatchetPayoff {
  {
    parameters: DoubleStickyRatchetPayoffBase::new(
      type1, type2, gearing1, gearing2, gearing3, spread1, spread2, spread3, initial_value1,
      initial_value2, accrual_factor,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for DoubleStickyRatchetPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for DoubleStickyRatchetPayoff with fn payoff_name(
  _,
) {
  "DoubleStickyRatchetPayoff"
}

///|
/// K0001 maps the C++ `AcyclicVisitor` cross-cast to a visitor specialized for
/// the concrete payoff type.
pub fn DoubleStickyRatchetPayoff::accept(
  self : DoubleStickyRatchetPayoff,
  visitor : @observe.Visitor[DoubleStickyRatchetPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @valuation.Payoff for DoubleStickyRatchetPayoff with fn name(self) {
  StickyRatchetPayoff::payoff_name(self)
}

///|
pub impl @valuation.Payoff for DoubleStickyRatchetPayoff with fn description(
  self,
) {
  StickyRatchetPayoff::payoff_name(self)
}

///|
pub impl @valuation.Payoff for DoubleStickyRatchetPayoff with fn evaluate(
  self,
  forward,
) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|

///|
pub struct RatchetPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn RatchetPayoff::new(
  gearing1 : Double,
  gearing2 : Double,
  spread1 : Double,
  spread2 : Double,
  initial_value : Double,
  accrual_factor : Double,
) -> RatchetPayoff {
  {
    parameters: DoubleStickyRatchetPayoffBase::new(
      -1.0, 0.0, gearing1, 0.0, gearing2, spread1, 0.0, spread2, initial_value, 0.0,
      accrual_factor,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for RatchetPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for RatchetPayoff with fn payoff_name(_) {
  "Ratchet"
}

///|
pub impl @valuation.Payoff for RatchetPayoff with fn name(_) {
  "Ratchet"
}

///|
pub impl @valuation.Payoff for RatchetPayoff with fn description(_) {
  "Ratchet"
}

///|
pub impl @valuation.Payoff for RatchetPayoff with fn evaluate(self, forward) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|

///|
pub struct StickyPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn StickyPayoff::new(
  gearing1 : Double,
  gearing2 : Double,
  spread1 : Double,
  spread2 : Double,
  initial_value : Double,
  accrual_factor : Double,
) -> StickyPayoff {
  {
    parameters: DoubleStickyRatchetPayoffBase::new(
      1.0, 0.0, gearing1, 0.0, gearing2, spread1, 0.0, spread2, initial_value, 0.0,
      accrual_factor,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for StickyPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for StickyPayoff with fn payoff_name(_) {
  "Sticky"
}

///|
pub impl @valuation.Payoff for StickyPayoff with fn name(_) {
  "Sticky"
}

///|
pub impl @valuation.Payoff for StickyPayoff with fn description(_) {
  "Sticky"
}

///|
pub impl @valuation.Payoff for StickyPayoff with fn evaluate(self, forward) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|

///|
fn make_double_payoff(
  type1 : Double,
  type2 : Double,
  gearing1 : Double,
  gearing2 : Double,
  gearing3 : Double,
  spread1 : Double,
  spread2 : Double,
  spread3 : Double,
  initial_value1 : Double,
  initial_value2 : Double,
  accrual_factor : Double,
) -> DoubleStickyRatchetPayoffBase {
  DoubleStickyRatchetPayoffBase::new(
    type1, type2, gearing1, gearing2, gearing3, spread1, spread2, spread3, initial_value1,
    initial_value2, accrual_factor,
  )
}

///|
pub struct RatchetMaxPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn RatchetMaxPayoff::new(
  g1 : Double,
  g2 : Double,
  g3 : Double,
  s1 : Double,
  s2 : Double,
  s3 : Double,
  v1 : Double,
  v2 : Double,
  accrual : Double,
) -> RatchetMaxPayoff {
  {
    parameters: make_double_payoff(
      -1.0, -1.0, g1, g2, g3, s1, s2, s3, v1, v2, accrual,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for RatchetMaxPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for RatchetMaxPayoff with fn payoff_name(_) {
  "RatchetMax"
}

///|
pub impl @valuation.Payoff for RatchetMaxPayoff with fn name(_) {
  "RatchetMax"
}

///|
pub impl @valuation.Payoff for RatchetMaxPayoff with fn description(_) {
  "RatchetMax"
}

///|
pub impl @valuation.Payoff for RatchetMaxPayoff with fn evaluate(self, forward) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|

///|
pub struct RatchetMinPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn RatchetMinPayoff::new(
  g1 : Double,
  g2 : Double,
  g3 : Double,
  s1 : Double,
  s2 : Double,
  s3 : Double,
  v1 : Double,
  v2 : Double,
  accrual : Double,
) -> RatchetMinPayoff {
  {
    parameters: make_double_payoff(
      -1.0, 1.0, g1, g2, g3, s1, s2, s3, v1, v2, accrual,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for RatchetMinPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for RatchetMinPayoff with fn payoff_name(_) {
  "RatchetMin"
}

///|
pub impl @valuation.Payoff for RatchetMinPayoff with fn name(_) {
  "RatchetMin"
}

///|
pub impl @valuation.Payoff for RatchetMinPayoff with fn description(_) {
  "RatchetMin"
}

///|
pub impl @valuation.Payoff for RatchetMinPayoff with fn evaluate(self, forward) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|

///|
pub struct StickyMaxPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn StickyMaxPayoff::new(
  g1 : Double,
  g2 : Double,
  g3 : Double,
  s1 : Double,
  s2 : Double,
  s3 : Double,
  v1 : Double,
  v2 : Double,
  accrual : Double,
) -> StickyMaxPayoff {
  {
    parameters: make_double_payoff(
      1.0, -1.0, g1, g2, g3, s1, s2, s3, v1, v2, accrual,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for StickyMaxPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for StickyMaxPayoff with fn payoff_name(_) {
  "StickyMax"
}

///|
pub impl @valuation.Payoff for StickyMaxPayoff with fn name(_) {
  "StickyMax"
}

///|
pub impl @valuation.Payoff for StickyMaxPayoff with fn description(_) {
  "StickyMax"
}

///|
pub impl @valuation.Payoff for StickyMaxPayoff with fn evaluate(self, forward) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|

///|
pub struct StickyMinPayoff {
  parameters : DoubleStickyRatchetPayoffBase
}

///|
pub fn StickyMinPayoff::new(
  g1 : Double,
  g2 : Double,
  g3 : Double,
  s1 : Double,
  s2 : Double,
  s3 : Double,
  v1 : Double,
  v2 : Double,
  accrual : Double,
) -> StickyMinPayoff {
  {
    parameters: make_double_payoff(
      1.0, 1.0, g1, g2, g3, s1, s2, s3, v1, v2, accrual,
    ),
  }
}

///|
pub impl StickyRatchetPayoff for StickyMinPayoff with fn base(self) {
  self.parameters
}

///|
pub impl StickyRatchetPayoff for StickyMinPayoff with fn payoff_name(_) {
  "StickyMin"
}

///|
pub impl @valuation.Payoff for StickyMinPayoff with fn name(_) {
  "StickyMin"
}

///|
pub impl @valuation.Payoff for StickyMinPayoff with fn description(_) {
  "StickyMin"
}

///|
pub impl @valuation.Payoff for StickyMinPayoff with fn evaluate(self, forward) raise {
  StickyRatchetPayoff::evaluate(self, forward)
}

///|
