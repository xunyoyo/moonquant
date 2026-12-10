// Ported from QuantLib v1.44 ql/experimental/catbonds/catbond.hpp.
// Ported from QuantLib v1.44 ql/experimental/catbonds/catbond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Grzegorz Andruszkiewicz

///|
/// Protected C++ CatBond state shared by concrete catastrophe bonds.
pub struct CatBondBase {
  mut bond : @bonds.BondBase
  mut notional_risk : &NotionalRisk?
  mut loss_probability : Double
  mut exhaustion_probability : Double
  mut expected_loss : Double
}

///|
pub fn CatBondBase::new(
  bond : @bonds.BondBase,
  notional_risk : &NotionalRisk?,
) -> CatBondBase {
  {
    bond,
    notional_risk,
    loss_probability: 0.0,
    exhaustion_probability: 0.0,
    expected_loss: 0.0,
  }
}

///|
pub(open) trait CatBond: @bonds.Bond {
  fn cat_bond_base(Self) -> CatBondBase
  fn setupArguments(Self, CatBondArguments) -> Unit raise @base.QlError = _
  fn fetchResults(Self, CatBondResults) -> Unit raise @base.QlError = _
  fn lossProbability(Self) -> Double = _
  fn expectedLoss(Self) -> Double = _
  fn exhaustionProbability(Self) -> Double = _
}

///|
impl CatBond with fn setupArguments(self, arguments) raise @base.QlError {
  let base = self.cat_bond_base()
  @base.ql_wrap(fn() raise {
    @bonds.Bond::setup_arguments(self, arguments.bond_arguments)
  })
  arguments.notional_risk = base.notional_risk
  arguments.start_date = base.bond.issue_date_
}

///|
impl CatBond with fn fetchResults(self, results) raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @bonds.Bond::fetch_results(self, results.bond_results)
  })
  let base = self.cat_bond_base()
  base.loss_probability = results.loss_probability
  base.expected_loss = results.expected_loss
  base.exhaustion_probability = results.exhaustion_probability
}

///|
impl CatBond with fn lossProbability(self) {
  self.cat_bond_base().loss_probability
}

///|
impl CatBond with fn expectedLoss(self) {
  self.cat_bond_base().expected_loss
}

///|
impl CatBond with fn exhaustionProbability(self) {
  self.cat_bond_base().exhaustion_probability
}

///|
pub(all) struct CatBondArguments {
  mut bond_arguments : @bonds.BondArguments
  mut start_date : @time.Date
  mut notional_risk : &NotionalRisk?
}

///|
pub fn CatBondArguments::new() -> CatBondArguments {
  {
    bond_arguments: @bonds.BondArguments::new(),
    start_date: @base.null(),
    notional_risk: None,
  }
}

///|
pub fn CatBondArguments::validate(
  self : CatBondArguments,
) -> Unit raise @base.QlError {
  @bonds.BondArguments::validate(self.bond_arguments)
  @base.ql_require(self.notional_risk is Some(_), "null notionalRisk")
}

///|
pub impl @valuation.PricingEngineArguments for CatBondArguments with fn validate(
  self,
) {
  self.validate()
}

///|
pub(all) struct CatBondResults {
  bond_results : @bonds.BondResults
  mut loss_probability : Double
  mut exhaustion_probability : Double
  mut expected_loss : Double
}

///|
pub fn CatBondResults::new() -> CatBondResults {
  {
    bond_results: @bonds.BondResults::new(),
    loss_probability: 0.0,
    exhaustion_probability: 0.0,
    expected_loss: 0.0,
  }
}

///|
pub impl @valuation.PricingEngineResults for CatBondResults with fn reset(self) {
  @valuation.PricingEngineResults::reset(self.bond_results)
}

///|
pub impl @valuation.InstrumentEngineResults for CatBondResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.bond_results)
}

///|
pub(open) trait CatBondEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[CatBondArguments, CatBondResults]
}

///|
pub fn set_cat_bond_pricing_engine(
  bond : &CatBond,
  engine : &CatBondEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CatBondEngine::core(engine),
    arguments => CatBond::setupArguments(bond, arguments),
    results => CatBond::fetchResults(bond, results),
  )
  @valuation.Instrument::set_pricing_engine(bond, Some(binding))
}

///|
pub struct FloatingCatBond {
  cat_bond : CatBondBase
}

///|
pub fn FloatingCatBond::new(
  settlement_days : Int32,
  face_amount : Double,
  schedule : @schedules.Schedule,
  ibor_index : @indexes.IborIndex,
  accrual_day_counter : @time.DayCounter,
  notional_risk : &NotionalRisk?,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fixing_days~ : Int32 = @base.null(),
  gearings~ : Array[Double] = [1.0],
  spreads~ : Array[Double] = [0.0],
  caps~ : Array[Double] = [],
  floors~ : Array[Double] = [],
  in_arrears~ : Bool = false,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
) -> FloatingCatBond raise @base.QlError {
  let leg = @coupons.IborLeg::new(schedule, ibor_index)
    .with_notional(face_amount)
    .with_payment_day_counter(accrual_day_counter)
    .with_payment_adjustment(payment_convention)
  let leg = if @base.is_null(fixing_days) {
    leg
  } else {
    leg.with_fixing_days(fixing_days)
  }
  let coupons = leg
    .with_gearings(gearings)
    .with_spreads(spreads)
    .with_caps(caps)
    .with_floors(floors)
    .in_arrears(flag=in_arrears)
    .build()
  floating_cat_bond_from_cashflows(
    settlement_days,
    face_amount,
    schedule.calendar(),
    schedule.end_date(),
    coupons,
    ibor_index,
    notional_risk,
    redemption,
    issue_date,
  )
}

///|
pub fn FloatingCatBond::with_dates(
  settlement_days : Int32,
  face_amount : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
  coupon_frequency : @time.Frequency,
  calendar : @time.Calendar,
  ibor_index : @indexes.IborIndex,
  accrual_day_counter : @time.DayCounter,
  notional_risk : &NotionalRisk?,
  accrual_convention~ : @time.BusinessDayConvention = @time.Following,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  fixing_days~ : Int32 = @base.null(),
  gearings~ : Array[Double] = [1.0],
  spreads~ : Array[Double] = [0.0],
  caps~ : Array[Double] = [],
  floors~ : Array[Double] = [],
  in_arrears~ : Bool = false,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
  stub_date~ : @time.Date = @base.null(),
  rule~ : @time.DateGeneration = @time.Backward,
  end_of_month~ : Bool = false,
) -> FloatingCatBond raise @base.QlError {
  let (first_date, next_to_last_date) = match rule {
    @time.Backward => (@base.null(), stub_date)
    @time.Forward => (stub_date, @base.null())
    @time.Zero =>
      @base.ql_fail(
        "stub date ({stub_date}) not allowed with {rule} DateGeneration::Rule",
      )
    @time.ThirdWednesday =>
      @base.ql_fail(
        "stub date ({stub_date}) not allowed with {rule} DateGeneration::Rule",
      )
    @time.Twentieth =>
      @base.ql_fail(
        "stub date ({stub_date}) not allowed with {rule} DateGeneration::Rule",
      )
    @time.TwentiethIMM =>
      @base.ql_fail(
        "stub date ({stub_date}) not allowed with {rule} DateGeneration::Rule",
      )
    _ => @base.ql_fail("unknown DateGeneration::Rule")
  }
  let schedule = @schedules.Schedule::new(
    start_date,
    maturity_date,
    @time.Period::from_frequency(coupon_frequency),
    calendar,
    accrual_convention,
    accrual_convention,
    rule,
    end_of_month,
    first_date~,
    next_to_last_date~,
  )
  let leg = @coupons.IborLeg::new(schedule, ibor_index)
    .with_notional(face_amount)
    .with_payment_day_counter(accrual_day_counter)
    .with_payment_adjustment(payment_convention)
  let leg = if @base.is_null(fixing_days) {
    leg
  } else {
    leg.with_fixing_days(fixing_days)
  }
  let coupons = leg
    .with_gearings(gearings)
    .with_spreads(spreads)
    .with_caps(caps)
    .with_floors(floors)
    .in_arrears(flag=in_arrears)
    .build()
  floating_cat_bond_from_cashflows(
    settlement_days, face_amount, calendar, maturity_date, coupons, ibor_index, notional_risk,
    redemption, issue_date,
  )
}

///|
fn floating_cat_bond_from_cashflows(
  settlement_days : Int32,
  face_amount : Double,
  calendar : @time.Calendar,
  maturity_date : @time.Date,
  coupons : Array[&@core.CashFlow],
  ibor_index : @indexes.IborIndex,
  notional_risk : &NotionalRisk?,
  redemption : Double,
  issue_date : @time.Date,
) -> FloatingCatBond raise @base.QlError {
  @base.ql_require(!coupons.is_empty(), "no coupons provided")
  let cashflows = coupons.copy()
  cashflows.push(
    @core.Redemption::new(face_amount * redemption / 100.0, maturity_date)
    as &@core.CashFlow,
  )
  let bond = @bonds.BondBase::with_cashflows(
    settlement_days,
    calendar,
    face_amount,
    maturity_date,
    issue_date~,
    cashflows~,
  )
  @base.ql_ensure(!bond.cashflows_.is_empty(), "bond with no cashflows!")
  @base.ql_ensure(
    bond.redemptions_.length() == 1,
    "multiple redemptions created",
  )
  bond.instrument().node().register_with(@observe.Observable::node(ibor_index))
  { cat_bond: CatBondBase::new(bond, notional_risk), }
}

///|
pub impl @bonds.Bond for FloatingCatBond with fn bond_base(self) {
  self.cat_bond.bond
}

///|
pub impl CatBond for FloatingCatBond with fn cat_bond_base(self) {
  self.cat_bond
}

///|
pub impl @observe.Observable for FloatingCatBond with fn node(self) {
  @valuation.Instrument::base(self).node()
}

///|
pub impl @valuation.Instrument for FloatingCatBond with fn base(self) {
  self.cat_bond.bond.instrument()
}

///|
pub impl @valuation.Instrument for FloatingCatBond with fn is_expired(self) raise {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for FloatingCatBond with fn setup_expired(self) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for FloatingCatBond with fn deep_update(self) {
  @bonds.Bond::deep_update_bond(self)
}

///|
pub impl @valuation.Instrument for FloatingCatBond with fn perform_calculations(
  self,
) raise {
  @valuation.Instrument::perform_calculations(self)
}

///|
pub impl @valuation.Instrument for FloatingCatBond with fn set_pricing_engine(
  self,
  binding,
) raise @base.QlError {
  @valuation.Instrument::set_pricing_engine(self, binding)
}
