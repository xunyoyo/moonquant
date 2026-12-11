// Ported from QuantLib v1.44 ql/instruments/bonds/convertiblebonds.hpp.
// Ported from QuantLib v1.44 ql/instruments/bonds/convertiblebonds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Theo Boafo
// Copyright (C) 2006, 2007 StatPro Italia srl

///|
/// A redemption call that leaves the holder the option to convert.
pub struct SoftCallability {
  priv clause : @rates_options.Callability
  priv trigger_ : Double
}

///|
pub fn SoftCallability::new(
  price : @bonds.BondPrice,
  date : @time.Date,
  trigger : Double,
) -> Self {
  {
    clause: @rates_options.Callability::new(price, Call, date),
    trigger_: trigger,
  }
}

///|
pub fn SoftCallability::trigger(self : Self) -> Double {
  self.trigger_
}

///|
pub fn SoftCallability::price(
  self : Self,
) -> @bonds.BondPrice raise @base.QlError {
  self.clause.price()
}

///|
pub fn SoftCallability::type_(self : Self) -> @rates_options.CallabilityType {
  self.clause.type_()
}

///|
pub fn SoftCallability::date(self : Self) -> @time.Date {
  self.clause.date()
}

///|
/// Use the inherited Callability visitor with the typed visitor mapping (K0001).
pub fn SoftCallability::accept(
  self : Self,
  visitor : @observe.Visitor[@rates_options.Callability],
) -> Unit raise {
  self.clause.accept(visitor)
}

///|
pub impl @observe.Observable for SoftCallability with fn node(self) {
  @observe.Observable::node(self.clause)
}

///|
pub impl @observe.Event for SoftCallability with fn date(self) {
  self.date()
}

///|
pub impl @rates_options.CallabilityEvent for SoftCallability with fn callability_base(
  self,
) {
  self.clause
}

///|
pub impl @rates_options.CallabilityEvent for SoftCallability with fn publish_self(
  self,
) {
  publish_soft_callability(self)
}

///|
let soft_callability_slot : Ref[SoftCallability?] = Ref(None)

///|
pub fn publish_soft_callability(callability : SoftCallability) -> Unit {
  soft_callability_slot.val = Some(callability)
}

///|
/// Corresponds to dynamic_pointer_cast in convertiblebonds.cpp:180 (K0056).
pub fn as_soft_callability(
  callability : &@rates_options.CallabilityEvent,
) -> SoftCallability? {
  soft_callability_slot.val = None
  @rates_options.CallabilityEvent::publish_self(callability)
  let result = soft_callability_slot.val
  soft_callability_slot.val = None
  result
}

///|
/// Shared state for derived convertible bonds (K0016).
pub struct ConvertibleBondBase {
  bond : @bonds.BondBase
  priv exercise : &@valuation.Exercise?
  priv conversion_ratio : Double
  priv callability_ : @rates_options.CallabilitySchedule
  priv redemption : Double
}

///|
pub fn ConvertibleBondBase::new(
  exercise : &@valuation.Exercise?,
  conversion_ratio : Double,
  callability : @rates_options.CallabilitySchedule,
  issue_date : @time.Date,
  settlement_days : Int32,
  schedule : @schedules.Schedule,
  redemption : Double,
) -> Self raise @base.QlError {
  let bond = @bonds.BondBase::new(
    settlement_days,
    schedule.calendar(),
    issue_date~,
  )
  let maturity = schedule.end_date()
  bond.maturity_date_ = maturity
  if callability.last() is Some(last) {
    let date = @observe.Event::date(last)
    @base.ql_require(
      date <= maturity,
      "last callability date (\{date}) later than maturity (\{maturity})",
    )
  }
  {
    bond,
    exercise,
    conversion_ratio,
    callability_: callability.copy(),
    redemption,
  }
}

///|
/// Derived convertible bonds supply their base state and delegate the inherited
/// Instrument hooks to Bond. The typed setup hook serves convertible engines.
pub(open) trait ConvertibleBond: @bonds.Bond {
  fn convertible_base(Self) -> ConvertibleBondBase
  fn setup_convertible_arguments(Self, ConvertibleBondArguments) -> Unit raise = _
}

///|
pub fn &ConvertibleBond::conversionRatio(self : &ConvertibleBond) -> Double {
  self.convertible_base().conversion_ratio
}

///|
pub fn &ConvertibleBond::callability(
  self : &ConvertibleBond,
) -> @rates_options.CallabilitySchedule {
  // Snapshot of the C++ const reference (K0033).
  self.convertible_base().callability_.copy()
}

///|
impl ConvertibleBond with fn setup_convertible_arguments(self, args) {
  let base = self.convertible_base()
  args.exercise = base.exercise
  args.conversion_ratio = base.conversion_ratio
  let bond : &@bonds.Bond = self
  let settlement = bond.settlement_date()
  let size = base.callability_.length()
  args.callability_dates = Array(capacity=size)
  args.callability_types = Array(capacity=size)
  args.callability_prices = Array(capacity=size)
  args.callability_triggers = Array(capacity=size)
  for clause in base.callability_ {
    if !@observe.Event::has_occurred(
        clause,
        ref_date=settlement,
        include_ref_date=Some(false),
      ) {
      let date = @observe.Event::date(clause)
      args.callability_types.push(clause.type_())
      args.callability_dates.push(date)
      let price = clause.price()
      let amount = price.amount()
      args.callability_prices.push(
        if price.type_() == Clean {
          amount + @bonds.Bond::accrued_amount(self, date~)
        } else {
          amount
        },
      )
      args.callability_triggers.push(
        match as_soft_callability(clause) {
          Some(soft) => soft.trigger()
          None => @base.null()
        },
      )
    }
  }
  args.cashflows = bond.cashflows()
  args.issue_date = base.bond.issue_date_
  args.settlement_date = settlement
  args.settlement_days = base.bond.settlement_days_
  args.redemption = base.redemption
}

///|
/// The C++ ConvertibleBond::arguments consumed by convertible pricing engines.
pub(all) struct ConvertibleBondArguments {
  mut exercise : &@valuation.Exercise?
  mut conversion_ratio : Double
  mut callability_dates : Array[@time.Date]
  mut callability_types : Array[@rates_options.CallabilityType]
  mut callability_prices : Array[Double]
  mut callability_triggers : Array[Double]
  mut cashflows : @core.Leg
  mut issue_date : @time.Date
  mut settlement_date : @time.Date
  mut settlement_days : Int32
  mut redemption : Double
}

///|
pub fn ConvertibleBondArguments::new() -> Self {
  {
    exercise: None,
    conversion_ratio: @base.null(),
    callability_dates: [],
    callability_types: [],
    callability_prices: [],
    callability_triggers: [],
    cashflows: [],
    issue_date: @base.null(),
    settlement_date: @base.null(),
    settlement_days: @base.null(),
    redemption: @base.null(),
  }
}

///|
pub fn ConvertibleBondArguments::validate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(
    !@base.is_null(self.conversion_ratio),
    "null conversion ratio",
  )
  @base.ql_require(
    self.conversion_ratio > 0.0,
    "positive conversion ratio required: \{self.conversion_ratio} not allowed",
  )
  @base.ql_require(!@base.is_null(self.redemption), "null redemption")
  @base.ql_require(
    self.redemption >= 0.0,
    "positive redemption required: \{self.redemption} not allowed",
  )
  @base.ql_require(!@base.is_null(self.settlement_date), "null settlement date")
  @base.ql_require(!@base.is_null(self.settlement_days), "null settlement days")
  let size = self.callability_dates.length()
  @base.ql_require(
    size == self.callability_types.length(),
    "different number of callability dates and types",
  )
  @base.ql_require(
    size == self.callability_prices.length(),
    "different number of callability dates and prices",
  )
  @base.ql_require(
    size == self.callability_triggers.length(),
    "different number of callability dates and triggers",
  )
  @base.ql_require(!self.cashflows.is_empty(), "no cashflows given")
}

///|
pub impl @valuation.PricingEngineArguments for ConvertibleBondArguments with fn validate(
  self,
) {
  self.validate()
}

///|
/// The C++ ConvertibleBond::engine uses the inherited BondResults.
pub(open) trait ConvertibleBondEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ConvertibleBondArguments,
    @bonds.BondResults,
  ]
}

///|
/// The typed engine binding checks the argument and result types (K0035).
pub fn set_convertible_bond_pricing_engine(
  bond : &ConvertibleBond,
  engine : &ConvertibleBondEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    engine.core(),
    arguments => bond.setup_convertible_arguments(arguments),
    results => @bonds.Bond::fetch_results(bond, results),
  )
  @valuation.Instrument::set_pricing_engine(bond, Some(binding))
}

///|
/// A convertible zero-coupon bond. Yield-based prices use the underlying bond.
pub struct ConvertibleZeroCouponBond {
  priv convertible : ConvertibleBondBase
}

///|
pub fn ConvertibleZeroCouponBond::new(
  exercise : &@valuation.Exercise?,
  conversion_ratio : Double,
  callability : @rates_options.CallabilitySchedule,
  issue_date : @time.Date,
  settlement_days : Int32,
  _day_counter : @time.DayCounter,
  schedule : @schedules.Schedule,
  redemption~ : Double = 100.0,
) -> Self raise @base.QlError {
  let convertible = ConvertibleBondBase::new(
    exercise, conversion_ratio, callability, issue_date, settlement_days, schedule,
    redemption,
  )
  let bond = convertible.bond
  bond.set_single_redemption(100.0, redemption, bond.maturity_date_)
  { convertible, }
}

///|
/// A convertible fixed-coupon bond. Yield-based prices use the underlying bond.
pub struct ConvertibleFixedCouponBond {
  priv convertible : ConvertibleBondBase
}

///|
pub fn ConvertibleFixedCouponBond::new(
  exercise : &@valuation.Exercise?,
  conversion_ratio : Double,
  callability : @rates_options.CallabilitySchedule,
  issue_date : @time.Date,
  settlement_days : Int32,
  coupons : Array[Double],
  day_counter : @time.DayCounter,
  schedule : @schedules.Schedule,
  redemption~ : Double = 100.0,
  ex_coupon_period~ : @time.Period = Default::default(),
  ex_coupon_calendar~ : @time.Calendar = @time.Calendar::new(),
  ex_coupon_convention~ : @time.BusinessDayConvention = Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
) -> Self raise @base.QlError {
  let convertible = ConvertibleBondBase::new(
    exercise, conversion_ratio, callability, issue_date, settlement_days, schedule,
    redemption,
  )
  let bond = convertible.bond
  bond.cashflows_ = @core.FixedRateLeg::new(schedule)
    .with_notional(100.0)
    .with_coupon_rates(coupons, day_counter)
    .with_payment_adjustment(schedule.business_day_convention())
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar,
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .build()
  bond.add_redemptions_to_cashflows(redemption_percentages=[redemption])
  @base.ql_ensure(
    bond.redemptions_.length() == 1,
    "multiple redemptions created",
  )
  { convertible, }
}

///|
/// A convertible floating-rate bond. Yield-based prices use the underlying bond.
pub struct ConvertibleFloatingRateBond {
  priv convertible : ConvertibleBondBase
}

///|
pub fn ConvertibleFloatingRateBond::new(
  exercise : &@valuation.Exercise?,
  conversion_ratio : Double,
  callability : @rates_options.CallabilitySchedule,
  issue_date : @time.Date,
  settlement_days : Int32,
  index : @indexes.IborIndex,
  fixing_days : Int32,
  spreads : Array[Double],
  day_counter : @time.DayCounter,
  schedule : @schedules.Schedule,
  redemption~ : Double = 100.0,
  ex_coupon_period~ : @time.Period = Default::default(),
  ex_coupon_calendar~ : @time.Calendar = @time.Calendar::new(),
  ex_coupon_convention~ : @time.BusinessDayConvention = Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
) -> Self raise @base.QlError {
  let convertible = ConvertibleBondBase::new(
    exercise, conversion_ratio, callability, issue_date, settlement_days, schedule,
    redemption,
  )
  let bond = convertible.bond
  bond.cashflows_ = @coupons_swaps.IborLeg::new(schedule, index)
    .with_payment_day_counter(day_counter)
    .with_notional(100.0)
    .with_payment_adjustment(schedule.business_day_convention())
    .with_fixing_days(fixing_days)
    .with_spreads(spreads)
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar,
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .build()
  bond.add_redemptions_to_cashflows(redemption_percentages=[redemption])
  @base.ql_ensure(
    bond.redemptions_.length() == 1,
    "multiple redemptions created",
  )
  bond.instrument().node().register_with(@observe.Observable::node(index))
  { convertible, }
}

///|
pub impl ConvertibleBond for ConvertibleZeroCouponBond with fn convertible_base(
  self,
) {
  self.convertible
}

///|
pub impl @bonds.Bond for ConvertibleZeroCouponBond with fn bond_base(self) {
  self.convertible.bond
}

///|
pub impl @bonds.Bond for ConvertibleZeroCouponBond with fn setup_arguments(
  _self,
  _args,
) {
  @base.ql_require(false, "wrong argument type")
}

///|
pub impl @observe.Observable for ConvertibleZeroCouponBond with fn node(self) {
  self.convertible.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for ConvertibleZeroCouponBond with fn base(self) {
  self.convertible.bond.instrument()
}

///|
pub impl @valuation.Instrument for ConvertibleZeroCouponBond with fn is_expired(
  self,
) {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for ConvertibleZeroCouponBond with fn setup_expired(
  self,
) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for ConvertibleZeroCouponBond with fn deep_update(
  self,
) {
  @bonds.Bond::deep_update_bond(self)
}

///|
pub impl ConvertibleBond for ConvertibleFixedCouponBond with fn convertible_base(
  self,
) {
  self.convertible
}

///|
pub impl @bonds.Bond for ConvertibleFixedCouponBond with fn bond_base(self) {
  self.convertible.bond
}

///|
pub impl @bonds.Bond for ConvertibleFixedCouponBond with fn setup_arguments(
  _self,
  _args,
) {
  @base.ql_require(false, "wrong argument type")
}

///|
pub impl @observe.Observable for ConvertibleFixedCouponBond with fn node(self) {
  self.convertible.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for ConvertibleFixedCouponBond with fn base(self) {
  self.convertible.bond.instrument()
}

///|
pub impl @valuation.Instrument for ConvertibleFixedCouponBond with fn is_expired(
  self,
) {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for ConvertibleFixedCouponBond with fn setup_expired(
  self,
) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for ConvertibleFixedCouponBond with fn deep_update(
  self,
) {
  @bonds.Bond::deep_update_bond(self)
}

///|
pub impl ConvertibleBond for ConvertibleFloatingRateBond with fn convertible_base(
  self,
) {
  self.convertible
}

///|
pub impl @bonds.Bond for ConvertibleFloatingRateBond with fn bond_base(self) {
  self.convertible.bond
}

///|
pub impl @bonds.Bond for ConvertibleFloatingRateBond with fn setup_arguments(
  _self,
  _args,
) {
  @base.ql_require(false, "wrong argument type")
}

///|
pub impl @observe.Observable for ConvertibleFloatingRateBond with fn node(self) {
  self.convertible.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for ConvertibleFloatingRateBond with fn base(
  self,
) {
  self.convertible.bond.instrument()
}

///|
pub impl @valuation.Instrument for ConvertibleFloatingRateBond with fn is_expired(
  self,
) {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for ConvertibleFloatingRateBond with fn setup_expired(
  self,
) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for ConvertibleFloatingRateBond with fn deep_update(
  self,
) {
  @bonds.Bond::deep_update_bond(self)
}
