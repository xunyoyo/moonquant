// Ported from QuantLib v1.44 ql/instruments/bond.hpp.
// Ported from QuantLib v1.44 ql/instruments/bond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Jeff Yu
// Copyright (C) 2004 M-Dimension Consulting Inc.
// Copyright (C) 2005, 2006, 2007, 2008, 2010 StatPro Italia srl
// Copyright (C) 2007, 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2008 Simon Ibbotson
// Copyright (C) 2022 Oleg Kulkov

///|
/// C++ Bond::Price::Type.
#derive(Eq)
pub(all) enum BondPriceType {
  Dirty
  Clean
}

///|
/// C++ Bond::Price. Amounts are quoted per 100 of current notional.
pub struct BondPrice {
  priv amount_ : Double
  priv type_ : BondPriceType
}

///|
pub fn BondPrice::new(amount : Double, price_type : BondPriceType) -> Self {
  { amount_: amount, type_: price_type, }
}

///|
pub impl Default for BondPrice with fn default() {
  BondPrice::new(@base.null(), Clean)
}

///|
pub fn BondPrice::amount(self : Self) -> Double raise @base.QlError {
  @base.ql_require(self.is_valid(), "no amount given")
  self.amount_
}

///|
pub fn BondPrice::type_(self : Self) -> BondPriceType {
  self.type_
}

///|
pub fn BondPrice::is_valid(self : Self) -> Bool {
  !@base.is_null(self.amount_)
}

///|
/// C++ protected bond state for concrete and derived bonds (K0016).
pub(all) struct BondBase {
  priv instrument_ : @valuation.InstrumentBase
  mut settlement_days_ : Int32
  mut calendar_ : @time.Calendar
  mut notional_schedule_ : Array[@time.Date]
  mut notionals_ : Array[Double]
  mut cashflows_ : @core.Leg
  mut redemptions_ : @core.Leg
  mut maturity_date_ : @time.Date
  mut issue_date_ : @time.Date
  mut settlement_value_ : Double?
}

///|
/// Bond behavior shared by a standalone BondBase and derived bonds (K0016).
/// Derived bonds delegate the corresponding Instrument slots to the renamed
/// Bond hooks below (K0055).
/// The C++ non-virtual operations are methods on &Bond, outside the trait.
pub(open) trait Bond: @valuation.Instrument {
  fn bond_base(Self) -> BondBase
  fn bond_is_expired(Self) -> Bool raise @base.QlError = _
  fn setup_bond_expired(Self) -> Unit = _
  fn deep_update_bond(Self) -> Unit = _
  fn notional(Self, date? : @time.Date) -> Double raise @base.QlError = _
  fn accrued_amount(Self, date? : @time.Date) -> Double raise @base.QlError = _
  fn next_coupon_rate(Self, date? : @time.Date) -> Double raise @base.QlError = _
  fn setup_arguments(Self, BondArguments) -> Unit raise = _
  fn fetch_results(Self, BondResults) -> Unit raise = _
}

///|
fn BondBase::empty(
  settlement_days : Int32,
  calendar : @time.Calendar,
  issue_date : @time.Date,
  maturity_date : @time.Date,
) -> Self raise @base.QlError {
  @base.ql_require(settlement_days >= 0, "negative settlement days")
  {
    instrument_: @valuation.InstrumentBase::new(),
    settlement_days_: settlement_days,
    calendar_: calendar,
    notional_schedule_: [],
    notionals_: [],
    cashflows_: [],
    redemptions_: [],
    maturity_date_: maturity_date,
    issue_date_: issue_date,
    settlement_value_: None,
  }
}

///|
/// Constructs a bond from coupons and derives the associated redemption flows.
pub fn BondBase::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  issue_date~ : @time.Date = @base.null(),
  coupons~ : ArrayView[&@core.CashFlow] = [],
) -> Self raise @base.QlError {
  let self = BondBase::empty(
    settlement_days,
    calendar,
    issue_date,
    @base.null(),
  )
  if !coupons.is_empty() {
    self.cashflows_ = coupons.to_owned()
    self.cashflows_.sort_by(compare_bond_cashflow_dates)
    self.check_issue_date()
    self.maturity_date_ = @observe.Event::date(coupons[coupons.length() - 1])
    self.add_redemptions_to_cashflows()
    self.register_cashflows()
  }
  self
}

///|
/// Constructs a non-amortizing bond whose final supplied flow is its redemption.
pub fn BondBase::with_cashflows(
  settlement_days : Int32,
  calendar : @time.Calendar,
  face_amount : Double,
  maturity_date : @time.Date,
  issue_date~ : @time.Date = @base.null(),
  cashflows~ : ArrayView[&@core.CashFlow] = [],
) -> Self raise @base.QlError {
  let self = BondBase::empty(
    settlement_days, calendar, issue_date, maturity_date,
  )
  if !cashflows.is_empty() {
    self.cashflows_ = cashflows.to_owned()
    let last = cashflows.length() - 1
    self.cashflows_.mut_view(end=last).sort_by(compare_bond_cashflow_dates)
    if @base.is_null(maturity_date) {
      self.maturity_date_ = @core.CashFlows::maturityDate(self.cashflows_)
    }
    self.check_issue_date()
    self.notional_schedule_ = [@base.null(), self.maturity_date_]
    self.notionals_ = [face_amount, 0.0]
    self.redemptions_ = [cashflows[last]]
    self.register_cashflows()
  }
  self
}

///|
fn compare_bond_cashflow_dates(
  left : &@core.CashFlow,
  right : &@core.CashFlow,
) -> Int32 {
  Compare::compare(@observe.Event::date(left), @observe.Event::date(right))
}

///|
fn BondBase::check_issue_date(self : Self) -> Unit raise @base.QlError {
  if !@base.is_null(self.issue_date_) {
    let first_payment = @observe.Event::date(self.cashflows_[0])
    @base.ql_require(
      self.issue_date_ < first_payment,
      "issue date (\{self.issue_date_}) must be earlier than first payment date (\{first_payment})",
    )
  }
}

///|
fn BondBase::register_cashflows(self : Self) -> Unit raise @base.QlError {
  for cashflow in self.cashflows_ {
    self.instrument_.node().register_with(@observe.Observable::node(cashflow))
  }
}

///|
/// Gives derived bonds access to the common Instrument state.
pub fn BondBase::instrument(self : Self) -> @valuation.InstrumentBase {
  self.instrument_
}

///|
pub impl Bond for BondBase with fn bond_base(self) {
  self
}

///|
pub impl @valuation.Instrument for BondBase with fn base(self) {
  self.instrument()
}

///|
pub impl @observe.Observable for BondBase with fn node(self) {
  self.instrument().node()
}

///|
pub impl @valuation.Instrument for BondBase with fn is_expired(self) {
  Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for BondBase with fn setup_expired(self) {
  Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for BondBase with fn deep_update(self) {
  Bond::deep_update_bond(self)
}

///|
impl Bond with fn bond_is_expired(self) {
  let evaluation_date = @observe.Settings::current().evaluation_date()
  @core.CashFlows::isExpired(
    self.bond_base().cashflows_,
    settlement_date=evaluation_date.unwrap_or(@base.null()),
  )
}

///|
impl Bond with fn setup_bond_expired(self) {
  self.bond_base().setup_expired()
}

///|
/// Implements the protected C++ expiry setup for derived bonds.
pub fn BondBase::setup_expired(self : Self) -> Unit {
  self.instrument_.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
  self.settlement_value_ = Some(0.0)
}

///|
impl Bond with fn deep_update_bond(self) {
  for cashflow in self.bond_base().cashflows_ {
    @observe.LazyObjectBehavior::deep_update(cashflow)
  }
  @valuation.Instrument::update(self)
}

///|
pub fn &Bond::settlement_days(self : &Bond) -> Int32 {
  self.bond_base().settlement_days_
}

///|
pub fn &Bond::calendar(self : &Bond) -> @time.Calendar {
  self.bond_base().calendar_
}

///|
pub fn &Bond::notionals(self : &Bond) -> Array[Double] {
  // Snapshot of the C++ const reference (K0033).
  self.bond_base().notionals_.copy()
}

///|
impl Bond with fn notional(self, date~ = @base.null()) {
  let date = bond_settlement(self, date)
  let bond = self.bond_base()
  let schedule = bond.notional_schedule_
  if schedule.is_empty() || date > schedule[schedule.length() - 1] {
    return 0.0
  }
  // Lower bound skips the initial null date. On a redemption date the
  // payment has already occurred and the new notional applies.
  let mut lower = 1
  let mut upper = schedule.length() - 1
  while lower < upper {
    let middle = lower + (upper - lower) / 2
    if schedule[middle] < date {
      lower = middle + 1
    } else {
      upper = middle
    }
  }
  bond.notionals_[if date < schedule[lower] { lower - 1 } else { lower }]
}

///|
pub fn &Bond::cashflows(self : &Bond) -> @core.Leg {
  // Snapshot of the C++ const reference (K0033).
  self.bond_base().cashflows_.copy()
}

///|
pub fn &Bond::redemptions(self : &Bond) -> @core.Leg {
  // Snapshot of the C++ const reference (K0033).
  self.bond_base().redemptions_.copy()
}

///|
pub fn &Bond::redemption(self : &Bond) -> &@core.CashFlow raise @base.QlError {
  let redemptions = self.bond_base().redemptions_
  @base.ql_require(
    redemptions.length() == 1,
    "multiple redemption cash flows given",
  )
  redemptions[0]
}

///|
pub fn &Bond::start_date(self : &Bond) -> @time.Date raise @base.QlError {
  BondFunctions::startDate(self)
}

///|
pub fn &Bond::maturity_date(self : &Bond) -> @time.Date raise @base.QlError {
  let maturity = self.bond_base().maturity_date_
  if @base.is_null(maturity) {
    BondFunctions::maturityDate(self)
  } else {
    maturity
  }
}

///|
pub fn &Bond::issue_date(self : &Bond) -> @time.Date {
  self.bond_base().issue_date_
}

///|
pub fn &Bond::is_tradable(
  self : &Bond,
  date~ : @time.Date = @base.null(),
) -> Bool raise @base.QlError {
  BondFunctions::isTradable(self, settlement_date=date)
}

///|
pub fn &Bond::settlement_date(
  self : &Bond,
  date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let bond = self.bond_base()
  let date = if @base.is_null(date) {
    match @observe.Settings::current().evaluation_date() {
      Some(evaluation_date) => evaluation_date
      None => @time.Date::todays_date()
    }
  } else {
    date
  }
  let settlement = bond.calendar_.advance(date, bond.settlement_days_, Days)
  if @base.is_null(bond.issue_date_) || settlement >= bond.issue_date_ {
    settlement
  } else {
    bond.issue_date_
  }
}

///|
pub fn &Bond::clean_price(self : &Bond) -> Double raise {
  self.dirty_price() - self.accrued_amount(date=self.settlement_date())
}

///|
pub fn &Bond::dirty_price(self : &Bond) -> Double raise {
  let notional = self.notional(date=self.settlement_date())
  if notional == 0.0 {
    return 0.0
  }
  self.settlement_value() * 100.0 / notional
}

///|
pub fn &Bond::settlement_value(self : &Bond) -> Double raise {
  @valuation.Instrument::calculate(self)
  let result = self.bond_base().settlement_value_
  @base.ql_require(
    result is Some(value) && !@base.is_null(value),
    "settlement value not provided",
  )
  result.unwrap()
}

///|
pub fn &Bond::settlement_value_from_clean_price(
  self : &Bond,
  clean_price : Double,
) -> Double raise @base.QlError {
  let dirty_price = clean_price +
    self.accrued_amount(date=self.settlement_date())
  dirty_price / 100.0 * self.notional(date=self.settlement_date())
}

///|
pub fn &Bond::yield_rate(
  self : &Bond,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  accuracy~ : Double = 1.0e-8,
  max_evaluations~ : Int32 = 100,
  guess~ : Double = 0.05,
  price_type~ : BondPriceType = Clean,
) -> Double raise {
  if self.notional(date=self.settlement_date()) == 0.0 {
    return 0.0
  }
  let amount = if price_type == Clean {
    self.clean_price()
  } else {
    self.dirty_price()
  }
  BondFunctions::yield_rate(
    self,
    BondPrice::new(amount, price_type),
    day_counter,
    compounding,
    frequency,
    settlement_date=self.settlement_date(),
    accuracy~,
    max_iterations=max_evaluations,
    guess~,
  )
}

///|
pub fn &Bond::clean_price_with_rate(
  self : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  BondFunctions::cleanPrice_with_rate(
    self,
    rate,
    day_counter,
    compounding,
    frequency,
    settlement_date~,
  )
}

///|
pub fn &Bond::dirty_price_with_rate(
  self : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if self.notional(date=settlement_date) == 0.0 {
    return 0.0
  }
  BondFunctions::cleanPrice_with_rate(
    self,
    rate,
    day_counter,
    compounding,
    frequency,
    settlement_date~,
  ) +
  self.accrued_amount(date=settlement_date)
}

///|
pub fn &Bond::yield_from_price(
  self : &Bond,
  price : BondPrice,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-8,
  max_evaluations~ : Int32 = 100,
  guess~ : Double = 0.05,
) -> Double raise @base.QlError {
  if self.notional(date=settlement_date) == 0.0 {
    return 0.0
  }
  BondFunctions::yield_rate(
    self,
    price,
    day_counter,
    compounding,
    frequency,
    settlement_date~,
    accuracy~,
    max_iterations=max_evaluations,
    guess~,
  )
}

///|
impl Bond with fn accrued_amount(self, date~ = @base.null()) {
  BondBase::accrued_amount_for(self, date~)
}

///|
/// Provides the C++ base accrual calculation to derived bonds that override it.
pub fn BondBase::accrued_amount_for(
  bond : &Bond,
  date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  if bond.notional(date~) == 0.0 {
    return 0.0
  }
  BondFunctions::accruedAmount(bond, settlement_date=date)
}

///|
impl Bond with fn next_coupon_rate(self, date~ = @base.null()) {
  BondFunctions::nextCouponRate(self, settlement_date=date)
}

///|
pub fn &Bond::previous_coupon_rate(
  self : &Bond,
  date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  BondFunctions::previousCouponRate(self, settlement_date=date)
}

///|
pub fn &Bond::next_cash_flow_date(
  self : &Bond,
  date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  BondFunctions::nextCashFlowDate(self, settlement_date=date)
}

///|
pub fn &Bond::previous_cash_flow_date(
  self : &Bond,
  date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  BondFunctions::previousCashFlowDate(self, settlement_date=date)
}

///|
/// Builds redemption payments from sorted coupons. Protected in C++.
pub fn BondBase::add_redemptions_to_cashflows(
  self : Self,
  redemption_percentages~ : ArrayView[Double] = [],
) -> Unit raise @base.QlError {
  let (schedule, notionals) = bond_coupon_notionals(self.cashflows_)
  let redemptions : @core.Leg = []
  let last = schedule.length() - 1
  for index in 1..<=last {
    let percentage = if index < redemption_percentages.length() {
      redemption_percentages[index]
    } else if redemption_percentages.is_empty() {
      100.0
    } else {
      redemption_percentages[redemption_percentages.length() - 1]
    }
    let amount = percentage / 100.0 * (notionals[index - 1] - notionals[index])
    let flow : &@core.CashFlow = if index < last {
      @core.AmortizingPayment::new(amount, schedule[index]) as &@core.CashFlow
    } else {
      @core.Redemption::new(amount, schedule[index])
    }
    redemptions.push(flow)
  }
  self.cashflows_.append(redemptions)
  // Preserve coupon order and place redemptions after other flows on a tie.
  self.cashflows_.mut_view().stable_sort_by(compare_bond_cashflow_dates)
  self.notional_schedule_ = schedule
  self.notionals_ = notionals
  self.redemptions_ = redemptions
}

///|
/// Sets a single redemption from a percentage of notional. Protected in C++.
pub fn BondBase::set_single_redemption(
  self : Self,
  notional : Double,
  redemption : Double,
  date : @time.Date,
) -> Unit raise @base.QlError {
  self.set_single_redemption_cashflow(
    notional,
    @core.Redemption::new(notional * redemption / 100.0, date),
  )
}

///|
/// Sets a single redemption using a supplied cash flow. Protected in C++.
pub fn BondBase::set_single_redemption_cashflow(
  self : Self,
  notional : Double,
  redemption : &@core.CashFlow,
) -> Unit {
  self.notional_schedule_ = [@base.null(), @observe.Event::date(redemption)]
  self.notionals_ = [notional, 0.0]
  self.cashflows_.push(redemption)
  self.redemptions_ = [redemption]
}

///|
/// Collects notionals for a derived bond that supplies its own redemptions.
/// Protected in C++.
pub fn BondBase::calculate_notionals_from_cashflows(
  self : Self,
) -> Unit raise @base.QlError {
  let (schedule, notionals) = bond_coupon_notionals(self.cashflows_)
  self.notional_schedule_ = schedule
  self.notionals_ = notionals
}

///|
fn bond_coupon_notionals(
  cashflows : @core.Leg,
) -> (Array[@time.Date], Array[Double]) raise @base.QlError {
  let schedule = [@base.null()]
  let notionals : Array[Double] = []
  let mut last_payment = @base.null()
  for cashflow in cashflows {
    if cashflow.as_coupon() is Some(coupon) {
      let nominal = coupon.nominal()
      match notionals.last() {
        None => notionals.push(nominal)
        Some(previous) if !@math.close(nominal, previous) => {
          schedule.push(last_payment)
          notionals.push(nominal)
        }
        _ => ()
      }
      last_payment = @observe.Event::date(coupon)
    }
  }
  @base.ql_require(!notionals.is_empty(), "no coupons provided")
  notionals.push(0.0)
  schedule.push(last_payment)
  (schedule, notionals)
}

///|
/// C++ Bond::arguments.
pub(all) struct BondArguments {
  mut settlement_date : @time.Date
  mut cashflows : @core.Leg
  mut calendar : @time.Calendar
}

///|
pub fn BondArguments::new() -> Self {
  {
    settlement_date: @base.null(),
    cashflows: [],
    calendar: @time.Calendar::new(),
  }
}

///|
pub fn BondArguments::validate(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(
    !@base.is_null(self.settlement_date),
    "no settlement date provided",
  )
  @base.ql_require(!self.cashflows.is_empty(), "no cash flow provided")
  // A Leg holds non-null CashFlow trait objects.
}

///|
pub impl @valuation.PricingEngineArguments for BondArguments with fn validate(
  self,
) {
  self.validate()
}

///|
/// C++ Bond::results.
pub(all) struct BondResults {
  instrument_results : @valuation.InstrumentResults
  mut settlement_value : Double?
}

///|
pub fn BondResults::new() -> Self {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    settlement_value: None,
  }
}

///|
pub fn BondResults::reset(self : Self) -> Unit {
  self.settlement_value = None
  @valuation.PricingEngineResults::reset(self.instrument_results)
}

///|
pub impl @valuation.PricingEngineResults for BondResults with fn reset(self) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for BondResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
impl Bond with fn setup_arguments(self, arguments) {
  self.bond_base().setup_base_arguments(arguments, &Bond::settlement_date(self))
}

///|
/// Implements protected C++ argument setup for use by derived bonds.
pub fn BondBase::setup_base_arguments(
  self : Self,
  arguments : BondArguments,
  settlement_date : @time.Date,
) -> Unit {
  arguments.settlement_date = settlement_date
  arguments.cashflows = self.cashflows_.copy()
  arguments.calendar = self.calendar_
}

///|
impl Bond with fn fetch_results(self, results) {
  self.bond_base().fetch_base_results(results)
}

///|
/// Imports the protected settlement result for use by derived bonds.
/// EngineBinding stores the Instrument results before calling this hook (K0035).
pub fn BondBase::fetch_base_results(self : Self, results : BondResults) -> Unit {
  self.settlement_value_ = results.settlement_value
}

///|
/// Typed counterpart of C++ Bond::engine (K0035).
pub(open) trait BondEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[BondArguments, BondResults]
}

///|
/// Attaches the engine through the typed binding. The C++ dynamic_cast checks
/// for the argument and result types are enforced by the engine family (K0035).
pub fn set_bond_pricing_engine(
  bond : &Bond,
  engine : &BondEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    BondEngine::core(engine),
    fn(arguments) raise { Bond::setup_arguments(bond, arguments) },
    results => Bond::fetch_results(bond, results),
  )
  @valuation.Instrument::set_pricing_engine(bond, Some(binding))
}
