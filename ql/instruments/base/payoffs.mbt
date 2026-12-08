// Ported from QuantLib v1.44 ql/instruments/payoffs.hpp.
// Ported from QuantLib v1.44 ql/instruments/payoffs.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2006, 2008 StatPro Italia srl
// Copyright (C) 2006 Chiara Fornarola

///|
let striked_slot : Ref[&StrikedTypePayoff?] = Ref(None)

///|
/// Publishes a striked payoff to the cross-package downcast slot.
pub fn publish_striked_type_payoff(payoff : &StrikedTypePayoff) -> Unit {
  striked_slot.val = Some(payoff)
}

///|
/// Corresponds to C++ `dynamic_pointer_cast<StrikedTypePayoff>`. The slot is
/// cleared before and after dispatch, which is safe for the approved
/// single-threaded use (D0192, K0056).
pub fn as_striked_type_payoff(
  payoff : &@valuation.Payoff,
) -> &StrikedTypePayoff? {
  striked_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = striked_slot.val
  striked_slot.val = None
  result
}

///|
/// D0238, K0056: keeps the C++ CashOrNothingPayoff cast independent from
/// the existing StrikedTypePayoff cast slot.
let cash_or_nothing_payoff_slot : Ref[CashOrNothingPayoff?] = Ref(None)

///|
/// D0245, K0056: records only a concrete PlainVanillaPayoff during dispatch.
let plain_vanilla_payoff_slot : Ref[PlainVanillaPayoff?] = Ref(None)

///|
/// D0245, K0056: records only a concrete NullPayoff during dispatch.
let null_payoff_slot : Ref[NullPayoff?] = Ref(None)

///|
pub fn publish_cash_or_nothing_payoff(payoff : CashOrNothingPayoff) -> Unit {
  cash_or_nothing_payoff_slot.val = Some(payoff)
}

///|
pub fn as_cash_or_nothing_payoff(
  payoff : &@valuation.Payoff,
) -> CashOrNothingPayoff? {
  cash_or_nothing_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = cash_or_nothing_payoff_slot.val
  cash_or_nothing_payoff_slot.val = None
  result
}

///|
/// Corresponds to C++ `dynamic_pointer_cast<PlainVanillaPayoff>`.
pub fn as_plain_vanilla_payoff(
  payoff : &@valuation.Payoff,
) -> PlainVanillaPayoff? {
  plain_vanilla_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = plain_vanilla_payoff_slot.val
  plain_vanilla_payoff_slot.val = None
  result
}

///|
/// Corresponds to C++ `dynamic_pointer_cast<NullPayoff>`.
pub fn as_null_payoff(payoff : &@valuation.Payoff) -> NullPayoff? {
  null_payoff_slot.val = None
  @valuation.Payoff::publish_self(payoff)
  let result = null_payoff_slot.val
  null_payoff_slot.val = None
  result
}

///|
pub using @valuation {type OptionType}

///|
/// Explicit payoff classification used in place of C++ RTTI.
#derive(Eq)
pub(all) enum PayoffKind {
  PlainVanilla
  PercentageStrike
  AssetOrNothing
  CashOrNothing
  Gap
  SuperFund
  SuperShare
  Custom
}

///|
/// Shared state for the protected C++ `TypePayoff` base class.
pub struct TypePayoffBase {
  option_type : @valuation.OptionType
}

///|
pub fn TypePayoffBase::new(
  option_type : @valuation.OptionType,
) -> TypePayoffBase {
  { option_type, }
}

///|
/// Base behavior for put/call payoffs. The C++ class is abstract through
/// `Payoff` and stores its option type as a protected member.
pub(open) trait TypePayoff: @valuation.Payoff {
  fn type_payoff_base(Self) -> TypePayoffBase
  fn option_type(Self) -> @valuation.OptionType = _
}

///|
impl TypePayoff with fn option_type(self) {
  self.type_payoff_base().option_type
}

///|
/// Shared state for fixed-strike payoffs. These fields correspond to the
/// protected members used by concrete C++ subclasses.
pub struct StrikedTypePayoffBase {
  type_payoff_base : TypePayoffBase
  strike : Double
}

///|
pub fn StrikedTypePayoffBase::new(
  option_type : @valuation.OptionType,
  strike : Double,
) -> StrikedTypePayoffBase {
  { type_payoff_base: TypePayoffBase::new(option_type), strike, }
}

///|
pub(open) trait StrikedTypePayoff: TypePayoff {
  fn striked_type_payoff_base(Self) -> StrikedTypePayoffBase
  fn strike(Self) -> Double = _
  fn second_strike(Self) -> Double? = _
  fn payoff_kind(Self) -> PayoffKind = _
}

///|
impl StrikedTypePayoff with fn strike(self) {
  self.striked_type_payoff_base().strike
}

///|
impl StrikedTypePayoff with fn second_strike(_) {
  None
}

///|
/// External implementations default to Custom even when their diagnostic names
/// match built-in payoffs. They can opt into a kind through the trait method.
impl StrikedTypePayoff with fn payoff_kind(_) {
  Custom
}

///|
fn striked_description(
  name : String,
  option_type : @valuation.OptionType,
  strike : Double,
) -> String {
  name +
  " " +
  Show::to_string(option_type) +
  ", " +
  strike.to_string() +
  " strike"
}

///|
/// A floating-strike put or call payoff.
pub struct FloatingTypePayoff {
  type_payoff_base : TypePayoffBase
}

///|
pub fn FloatingTypePayoff::new(
  option_type : @valuation.OptionType,
) -> FloatingTypePayoff {
  { type_payoff_base: TypePayoffBase::new(option_type), }
}

///|
pub impl TypePayoff for FloatingTypePayoff with fn type_payoff_base(self) {
  self.type_payoff_base
}

///|
pub impl @valuation.Payoff for FloatingTypePayoff with fn name(_) {
  "FloatingType"
}

///|
pub impl @valuation.Payoff for FloatingTypePayoff with fn floating_option_type(
  self,
) {
  Some(TypePayoff::option_type(self))
}

///|
pub impl @valuation.Payoff for FloatingTypePayoff with fn description(self) {
  @valuation.Payoff::name(self) +
  " " +
  Show::to_string(TypePayoff::option_type(self))
}

///|
/// Evaluates the floating payoff for a supplied price and strike.
pub fn FloatingTypePayoff::evaluate_at(
  self : FloatingTypePayoff,
  price : Double,
  strike : Double,
) -> Double raise {
  match TypePayoff::option_type(self) {
    Call => (price - strike).max(0.0)
    Put => (strike - price).max(0.0)
  }
}

///|
pub impl @valuation.Payoff for FloatingTypePayoff with fn evaluate(self, _) {
  @base.ql_fail("floating payoff not handled")
}

///|
/// Null payoff placeholder whose evaluation always fails.
pub struct NullPayoff {}

///|
pub fn NullPayoff::new() -> NullPayoff {
  NullPayoff::{ }
}

///|
pub impl @valuation.Payoff for NullPayoff with fn name(_) {
  "Null"
}

///|
pub impl @valuation.Payoff for NullPayoff with fn publish_self(self) {
  null_payoff_slot.val = Some(self)
}

///|
pub impl @valuation.Payoff for NullPayoff with fn description(self) {
  @valuation.Payoff::name(self)
}

///|
pub impl @valuation.Payoff for NullPayoff with fn evaluate(_, _) {
  @base.ql_fail("dummy payoff given")
}

///|
/// Vanilla call or put payoff at a fixed strike.
pub struct PlainVanillaPayoff {
  base : StrikedTypePayoffBase
}

///|
pub fn PlainVanillaPayoff::new(
  option_type : @valuation.OptionType,
  strike : Double,
) -> PlainVanillaPayoff {
  { base: StrikedTypePayoffBase::new(option_type, strike), }
}

///|
pub impl StrikedTypePayoff for PlainVanillaPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
pub impl StrikedTypePayoff for PlainVanillaPayoff with fn payoff_kind(_) {
  PlainVanilla
}

///|
pub impl TypePayoff for PlainVanillaPayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub impl @valuation.Payoff for PlainVanillaPayoff with fn name(_) {
  "Vanilla"
}

///|
pub impl @valuation.Payoff for PlainVanillaPayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
  plain_vanilla_payoff_slot.val = Some(self)
}

///|
pub impl @valuation.Payoff for PlainVanillaPayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  )
}

///|
pub impl @valuation.Payoff for PlainVanillaPayoff with fn evaluate(self, price) {
  match TypePayoff::option_type(self) {
    Call => (price - StrikedTypePayoff::strike(self)).max(0.0)
    Put => (StrikedTypePayoff::strike(self) - price).max(0.0)
  }
}

///|
/// Payoff with the strike represented as a moneyness percentage.
pub struct PercentageStrikePayoff {
  base : StrikedTypePayoffBase
}

///|
pub fn PercentageStrikePayoff::new(
  option_type : @valuation.OptionType,
  moneyness : Double,
) -> PercentageStrikePayoff {
  { base: StrikedTypePayoffBase::new(option_type, moneyness), }
}

///|
pub impl StrikedTypePayoff for PercentageStrikePayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
pub impl StrikedTypePayoff for PercentageStrikePayoff with fn payoff_kind(_) {
  PercentageStrike
}

///|
pub impl TypePayoff for PercentageStrikePayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub impl @valuation.Payoff for PercentageStrikePayoff with fn name(_) {
  "PercentageStrike"
}

///|
pub impl @valuation.Payoff for PercentageStrikePayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
}

///|
pub impl @valuation.Payoff for PercentageStrikePayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  )
}

///|
pub impl @valuation.Payoff for PercentageStrikePayoff with fn evaluate(
  self,
  price,
) {
  match TypePayoff::option_type(self) {
    Call => price * (1.0 - StrikedTypePayoff::strike(self)).max(0.0)
    Put => price * (StrikedTypePayoff::strike(self) - 1.0).max(0.0)
  }
}

///|
/// Binary asset-or-nothing payoff.
pub struct AssetOrNothingPayoff {
  base : StrikedTypePayoffBase
}

///|
pub fn AssetOrNothingPayoff::new(
  option_type : @valuation.OptionType,
  strike : Double,
) -> AssetOrNothingPayoff {
  { base: StrikedTypePayoffBase::new(option_type, strike), }
}

///|
pub impl StrikedTypePayoff for AssetOrNothingPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
pub impl StrikedTypePayoff for AssetOrNothingPayoff with fn payoff_kind(_) {
  AssetOrNothing
}

///|
pub impl TypePayoff for AssetOrNothingPayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub impl @valuation.Payoff for AssetOrNothingPayoff with fn name(_) {
  "AssetOrNothing"
}

///|
pub impl @valuation.Payoff for AssetOrNothingPayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
}

///|
pub impl @valuation.Payoff for AssetOrNothingPayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  )
}

///|
pub impl @valuation.Payoff for AssetOrNothingPayoff with fn evaluate(
  self,
  price,
) {
  match TypePayoff::option_type(self) {
    Call =>
      if price - StrikedTypePayoff::strike(self) > 0.0 {
        price
      } else {
        0.0
      }
    Put =>
      if StrikedTypePayoff::strike(self) - price > 0.0 {
        price
      } else {
        0.0
      }
  }
}

///|
/// Binary cash-or-nothing payoff.
pub struct CashOrNothingPayoff {
  base : StrikedTypePayoffBase
  cash_payoff : Double
}

///|
pub fn CashOrNothingPayoff::new(
  option_type : @valuation.OptionType,
  strike : Double,
  cash_payoff : Double,
) -> CashOrNothingPayoff {
  { base: StrikedTypePayoffBase::new(option_type, strike), cash_payoff, }
}

///|
pub impl StrikedTypePayoff for CashOrNothingPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
pub impl StrikedTypePayoff for CashOrNothingPayoff with fn payoff_kind(_) {
  CashOrNothing
}

///|
pub impl TypePayoff for CashOrNothingPayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub fn CashOrNothingPayoff::cash_payoff(self : CashOrNothingPayoff) -> Double {
  self.cash_payoff
}

///|
pub impl @valuation.Payoff for CashOrNothingPayoff with fn name(_) {
  "CashOrNothing"
}

///|
pub impl @valuation.Payoff for CashOrNothingPayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
  publish_cash_or_nothing_payoff(self)
}

///|
pub impl @valuation.Payoff for CashOrNothingPayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  ) +
  ", " +
  self.cash_payoff().to_string() +
  " cash payoff"
}

///|
pub impl @valuation.Payoff for CashOrNothingPayoff with fn evaluate(self, price) {
  match TypePayoff::option_type(self) {
    Call =>
      if price - StrikedTypePayoff::strike(self) > 0.0 {
        self.cash_payoff
      } else {
        0.0
      }
    Put =>
      if StrikedTypePayoff::strike(self) - price > 0.0 {
        self.cash_payoff
      } else {
        0.0
      }
  }
}

///|
/// Binary gap payoff.
pub struct GapPayoff {
  base : StrikedTypePayoffBase
  second_strike : Double
}

///|
pub fn GapPayoff::new(
  option_type : @valuation.OptionType,
  strike : Double,
  second_strike : Double,
) -> GapPayoff {
  { base: StrikedTypePayoffBase::new(option_type, strike), second_strike, }
}

///|
pub impl StrikedTypePayoff for GapPayoff with fn striked_type_payoff_base(self) {
  self.base
}

///|
pub impl StrikedTypePayoff for GapPayoff with fn payoff_kind(_) {
  Gap
}

///|
pub impl StrikedTypePayoff for GapPayoff with fn second_strike(self) {
  Some(self.second_strike)
}

///|
pub impl TypePayoff for GapPayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub fn GapPayoff::second_strike(self : GapPayoff) -> Double {
  self.second_strike
}

///|
pub impl @valuation.Payoff for GapPayoff with fn name(_) {
  "Gap"
}

///|
pub impl @valuation.Payoff for GapPayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
}

///|
pub impl @valuation.Payoff for GapPayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  ) +
  ", " +
  self.second_strike().to_string() +
  " strike payoff"
}

///|
pub impl @valuation.Payoff for GapPayoff with fn evaluate(self, price) {
  match TypePayoff::option_type(self) {
    Call =>
      if price - StrikedTypePayoff::strike(self) >= 0.0 {
        price - self.second_strike()
      } else {
        0.0
      }
    Put =>
      if StrikedTypePayoff::strike(self) - price >= 0.0 {
        self.second_strike() - price
      } else {
        0.0
      }
  }
}

///|
/// Binary superfund payoff.
pub struct SuperFundPayoff {
  base : StrikedTypePayoffBase
  second_strike : Double
}

///|
pub fn SuperFundPayoff::new(
  strike : Double,
  second_strike : Double,
) -> SuperFundPayoff raise @base.QlError {
  @base.ql_require(
    strike > 0.0,
    "strike (" + strike.to_string() + ") must be positive",
  )
  @base.ql_require(
    second_strike > strike,
    "second strike (" +
    second_strike.to_string() +
    ") must be higher than first strike (" +
    strike.to_string() +
    ")",
  )
  { base: StrikedTypePayoffBase::new(Call, strike), second_strike, }
}

///|
pub impl StrikedTypePayoff for SuperFundPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
pub impl StrikedTypePayoff for SuperFundPayoff with fn payoff_kind(_) {
  SuperFund
}

///|
pub impl StrikedTypePayoff for SuperFundPayoff with fn second_strike(self) {
  Some(self.second_strike)
}

///|
pub impl TypePayoff for SuperFundPayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub fn SuperFundPayoff::second_strike(self : SuperFundPayoff) -> Double {
  self.second_strike
}

///|
pub impl @valuation.Payoff for SuperFundPayoff with fn name(_) {
  "SuperFund"
}

///|
pub impl @valuation.Payoff for SuperFundPayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
}

///|
pub impl @valuation.Payoff for SuperFundPayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  )
}

///|
pub impl @valuation.Payoff for SuperFundPayoff with fn evaluate(self, price) {
  if price >= StrikedTypePayoff::strike(self) && price < self.second_strike() {
    price / StrikedTypePayoff::strike(self)
  } else {
    0.0
  }
}

///|
/// Binary supershare payoff.
pub struct SuperSharePayoff {
  base : StrikedTypePayoffBase
  second_strike : Double
  cash_payoff : Double
}

///|
pub fn SuperSharePayoff::new(
  strike : Double,
  second_strike : Double,
  cash_payoff : Double,
) -> SuperSharePayoff raise @base.QlError {
  @base.ql_require(
    second_strike > strike,
    "second strike (" +
    second_strike.to_string() +
    ") must be higher than first strike (" +
    strike.to_string() +
    ")",
  )
  {
    base: StrikedTypePayoffBase::new(Call, strike),
    second_strike,
    cash_payoff,
  }
}

///|
pub impl StrikedTypePayoff for SuperSharePayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
pub impl StrikedTypePayoff for SuperSharePayoff with fn payoff_kind(_) {
  SuperShare
}

///|
pub impl TypePayoff for SuperSharePayoff with fn type_payoff_base(self) {
  self.base.type_payoff_base
}

///|
pub fn SuperSharePayoff::second_strike(self : SuperSharePayoff) -> Double {
  self.second_strike
}

///|
pub fn SuperSharePayoff::cash_payoff(self : SuperSharePayoff) -> Double {
  self.cash_payoff
}

///|
pub impl @valuation.Payoff for SuperSharePayoff with fn name(_) {
  "SuperShare"
}

///|
pub impl @valuation.Payoff for SuperSharePayoff with fn publish_self(self) {
  publish_striked_type_payoff(self)
}

///|
pub impl @valuation.Payoff for SuperSharePayoff with fn description(self) {
  striked_description(
    @valuation.Payoff::name(self),
    TypePayoff::option_type(self),
    StrikedTypePayoff::strike(self),
  ) +
  ", " +
  self.second_strike().to_string() +
  " second strike, " +
  self.cash_payoff().to_string() +
  " amount"
}

///|
pub impl @valuation.Payoff for SuperSharePayoff with fn evaluate(self, price) {
  if price >= StrikedTypePayoff::strike(self) && price < self.second_strike() {
    self.cash_payoff
  } else {
    0.0
  }
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn FloatingTypePayoff::accept(
  self : FloatingTypePayoff,
  visitor : @observe.Visitor[FloatingTypePayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn NullPayoff::accept(
  self : NullPayoff,
  visitor : @observe.Visitor[NullPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn PlainVanillaPayoff::accept(
  self : PlainVanillaPayoff,
  visitor : @observe.Visitor[PlainVanillaPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn PercentageStrikePayoff::accept(
  self : PercentageStrikePayoff,
  visitor : @observe.Visitor[PercentageStrikePayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn AssetOrNothingPayoff::accept(
  self : AssetOrNothingPayoff,
  visitor : @observe.Visitor[AssetOrNothingPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn CashOrNothingPayoff::accept(
  self : CashOrNothingPayoff,
  visitor : @observe.Visitor[CashOrNothingPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn GapPayoff::accept(
  self : GapPayoff,
  visitor : @observe.Visitor[GapPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn SuperFundPayoff::accept(
  self : SuperFundPayoff,
  visitor : @observe.Visitor[SuperFundPayoff],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
/// K0001 maps C++ acyclic visitor dispatch to a concrete MoonBit visitor.
pub fn SuperSharePayoff::accept(
  self : SuperSharePayoff,
  visitor : @observe.Visitor[SuperSharePayoff],
) -> Unit raise {
  (visitor.visit)(self)
}
