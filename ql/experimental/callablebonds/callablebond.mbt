// Ported from QuantLib v1.44 ql/experimental/callablebonds/callablebond.hpp.
// Ported from QuantLib v1.44 ql/experimental/callablebonds/callablebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Allen Kuo
// Copyright (C) 2017 BN Algorithms Ltd

///|
/// Shared protected state for callable bonds (K0016).
pub(all) struct CallableBondBase {
  mut bond : @bonds.BondBase
  payment_day_counter : @time.DayCounter
  frequency : @time.Frequency
  put_call_schedule : @rates_options.CallabilitySchedule
  face_amount : Double
  mut pricing_engine : &CallableBondEngine?
}

///|
pub fn CallableBondBase::new(
  bond : @bonds.BondBase,
  payment_day_counter : @time.DayCounter,
  frequency : @time.Frequency,
  put_call_schedule : @rates_options.CallabilitySchedule,
  face_amount : Double,
) -> Self {
  {
    bond,
    payment_day_counter,
    frequency,
    put_call_schedule,
    face_amount,
    pricing_engine: None,
  }
}

///|
pub(all) struct CallableBondArguments {
  mut bond_arguments : @bonds.BondArguments
  mut coupon_dates : Array[@time.Date]
  mut coupon_amounts : Array[Double]
  mut face_amount : Double
  mut redemption : Double
  mut redemption_date : @time.Date
  mut payment_day_counter : @time.DayCounter
  mut frequency : @time.Frequency
  mut put_call_schedule : @rates_options.CallabilitySchedule
  mut callability_prices : Array[Double]
  mut callability_dates : Array[@time.Date]
  mut spread : Double
}

///|
pub fn CallableBondArguments::new() -> Self {
  {
    bond_arguments: @bonds.BondArguments::new(),
    coupon_dates: [],
    coupon_amounts: [],
    face_amount: 0.0,
    redemption: @base.null(),
    redemption_date: @base.null(),
    payment_day_counter: @time.DayCounter::new(),
    frequency: @time.NoFrequency,
    put_call_schedule: [],
    callability_prices: [],
    callability_dates: [],
    spread: 0.0,
  }
}

///|
pub fn CallableBondArguments::validate(self : Self) -> Unit raise @base.QlError {
  self.bond_arguments.validate()
  @base.ql_require(!@base.is_null(self.redemption), "null redemption")
  @base.ql_require(self.redemption >= 0.0, "positive redemption required")
  @base.ql_require(
    self.callability_dates.length() == self.callability_prices.length(),
    "different number of callability dates and prices",
  )
  @base.ql_require(
    self.coupon_dates.length() == self.coupon_amounts.length(),
    "different number of coupon dates and amounts",
  )
}

///|
pub impl @valuation.PricingEngineArguments for CallableBondArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
pub struct CallableBondResults {
  mut bond_results : @bonds.BondResults
}

///|
pub fn CallableBondResults::new() -> Self {
  { bond_results: @bonds.BondResults::new(), }
}

///|
pub impl @valuation.PricingEngineResults for CallableBondResults with fn reset(
  self,
) {
  self.bond_results.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for CallableBondResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.bond_results)
}

///|
pub(open) trait CallableBondEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CallableBondArguments,
    CallableBondResults,
  ]
}

///|
/// CallableBond is abstract in C++; derived types share this state through the trait.
pub(open) trait CallableBond: @bonds.Bond {
  fn callable_bond_base(Self) -> CallableBondBase
  fn set_callable_engine(Self, &CallableBondEngine) -> Unit
  fn callable_engine(Self) -> &CallableBondEngine?
}

///|
pub fn &CallableBond::callability(
  self : &CallableBond,
) -> @rates_options.CallabilitySchedule {
  self.callable_bond_base().put_call_schedule.copy()
}

///|
pub fn setup_callable_bond_arguments(
  bond : &CallableBond,
  arguments : CallableBondArguments,
) -> Unit raise @base.QlError {
  let state = bond.callable_bond_base()
  let settlement_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let settlement = state.bond.calendar_.advance(
    settlement_date,
    state.bond.settlement_days_,
    @time.Days,
  )
  let settlement = if @base.is_null(state.bond.issue_date_) ||
    settlement >= state.bond.issue_date_ {
    settlement
  } else {
    state.bond.issue_date_
  }
  @bonds.BondBase::setup_base_arguments(
    state.bond,
    arguments.bond_arguments,
    settlement,
  )
  let flows = state.bond.cashflows_
  arguments.coupon_dates = []
  arguments.coupon_amounts = []
  @base.ql_require(!flows.is_empty(), "callable bond with no cashflows")
  for i = 0; i < flows.length() - 1; i = i + 1 {
    let flow = flows[i]
    if !flow.has_occurred(ref_date=settlement, include_ref_date=Some(false)) &&
      !flow.trading_ex_coupon(ref_date=settlement) {
      arguments.coupon_dates.push(@observe.Event::date(flow))
      arguments.coupon_amounts.push(@core.CashFlow::amount(flow))
    }
  }
  arguments.face_amount = state.face_amount
  @base.ql_require(!state.bond.redemptions_.is_empty(), "no redemption")
  let redemption = state.bond.redemptions_[state.bond.redemptions_.length() - 1]
  arguments.redemption = @core.CashFlow::amount(redemption)
  arguments.redemption_date = @observe.Event::date(redemption)
  arguments.payment_day_counter = state.payment_day_counter
  arguments.frequency = state.frequency
  arguments.put_call_schedule = state.put_call_schedule
  arguments.callability_dates = []
  arguments.callability_prices = []
  for call in state.put_call_schedule {
    if !@observe.Event::has_occurred(
        call,
        ref_date=settlement,
        include_ref_date=Some(false),
      ) {
      arguments.callability_dates.push(@observe.Event::date(call))
      let price = call.price()
      let call_price = price.amount()
      let dirty_call_price = if price.type_() == @bonds.Clean {
        let call_date = @observe.Event::date(call)
        let mut accrued = 0.0
        for flow in state.bond.cashflows_ {
          if !flow.has_occurred(
              ref_date=call_date,
              include_ref_date=Some(false),
            ) {
            match flow.as_coupon() {
              Some(coupon) => {
                let mut coupon_accrued = @core.Coupon::accrued_amount(
                  coupon, call_date,
                )
                if @core.CashFlow::trading_ex_coupon(coupon, ref_date=call_date) {
                  coupon_accrued = coupon_accrued +
                    @core.CashFlow::amount(coupon)
                }
                accrued = coupon_accrued / state.face_amount * 100.0
              }
              None => ()
            }
            break
          }
        }
        call_price + accrued
      } else {
        call_price
      }
      arguments.callability_prices.push(dirty_call_price)
    }
  }
  arguments.spread = 0.0
}

///|
/// Typed callable engine binding, corresponding to C++ argument dynamic_cast checks (K0035).
pub fn set_callable_bond_pricing_engine(
  bond : &CallableBond,
  engine : &CallableBondEngine,
) -> Unit raise @base.QlError {
  let state = bond.callable_bond_base()
  bond.set_callable_engine(engine)
  let binding = @valuation.EngineBinding::new(
    engine,
    CallableBondEngine::core(engine),
    fn(arguments) raise { setup_callable_bond_arguments(bond, arguments) },
    results => {
      @bonds.BondBase::fetch_base_results(state.bond, results.bond_results)
    },
  )
  @valuation.Instrument::set_pricing_engine(bond, Some(binding))
}

///|
/// C++ CallableBond::setupArguments, shared with concrete callable bonds.
pub fn setup_arguments(
  bond : &CallableBond,
  arguments : CallableBondArguments,
) -> Unit raise @base.QlError {
  setup_callable_bond_arguments(bond, arguments)
}

///|
pub fn setupArguments(
  bond : &CallableBond,
  arguments : CallableBondArguments,
) -> Unit raise @base.QlError {
  setup_callable_bond_arguments(bond, arguments)
}

///|
pub struct CallableFixedRateBond {
  base : CallableBondBase
}

///|
pub fn CallableFixedRateBond::new(
  settlement_days : Int32,
  face_amount : Double,
  schedule : @schedules.Schedule,
  coupons : Array[Double],
  accrual_day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
  put_call_schedule~ : @rates_options.CallabilitySchedule = [],
  ex_coupon_period~ : @time.Period = @time.Period::new(0, @time.Days),
  ex_coupon_calendar? : @time.Calendar,
  ex_coupon_convention~ : @time.BusinessDayConvention = @time.Unadjusted,
  ex_coupon_end_of_month~ : Bool = false,
) -> CallableFixedRateBond raise @base.QlError {
  let frequency = if schedule.has_tenor() {
    schedule.tenor().frequency()
  } else {
    @time.NoFrequency
  }
  let flows = @core.FixedRateLeg::new(schedule)
    .with_notional(face_amount)
    .with_coupon_rates(coupons, accrual_day_counter)
    .with_payment_adjustment(payment_convention)
    .with_ex_coupon_period(
      ex_coupon_period,
      ex_coupon_calendar.unwrap_or(@time.Calendar::new()),
      ex_coupon_convention,
      end_of_month=ex_coupon_end_of_month,
    )
    .build()
  let bond = @bonds.BondBase::new(
    settlement_days,
    schedule.calendar(),
    issue_date~,
  )
  bond.maturity_date_ = schedule.end_date()
  bond.cashflows_ = flows
  bond.add_redemptions_to_cashflows(redemption_percentages=[redemption])
  let maturity = bond.maturity_date_
  for call in put_call_schedule {
    @base.ql_require(
      @observe.Event::date(call) <= maturity,
      "Bond cannot mature before last call/put date",
    )
  }
  {
    base: CallableBondBase::new(
      bond, accrual_day_counter, frequency, put_call_schedule, face_amount,
    ),
  }
}

///|
pub impl CallableBond for CallableFixedRateBond with fn callable_bond_base(self) {
  self.base
}

///|
pub impl CallableBond for CallableFixedRateBond with fn set_callable_engine(
  self,
  engine,
) {
  self.base.pricing_engine = Some(engine)
}

///|
pub impl CallableBond for CallableFixedRateBond with fn callable_engine(self) {
  self.base.pricing_engine
}

///|
pub impl @bonds.Bond for CallableFixedRateBond with fn bond_base(self) {
  self.base.bond
}

///|
pub impl @observe.Observable for CallableFixedRateBond with fn node(self) {
  self.base.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for CallableFixedRateBond with fn base(self) {
  self.base.bond.instrument()
}

///|
pub impl @valuation.Instrument for CallableFixedRateBond with fn is_expired(
  self,
) raise {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for CallableFixedRateBond with fn setup_expired(
  self,
) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for CallableFixedRateBond with fn deep_update(
  self,
) {
  @bonds.Bond::deep_update_bond(self)
}

///|
pub struct CallableZeroCouponBond {
  base : CallableBondBase
}

///|
pub fn CallableZeroCouponBond::new(
  settlement_days : Int32,
  face_amount : Double,
  calendar : @time.Calendar,
  maturity_date : @time.Date,
  day_counter : @time.DayCounter,
  payment_convention~ : @time.BusinessDayConvention = @time.Following,
  redemption~ : Double = 100.0,
  issue_date~ : @time.Date = @base.null(),
  put_call_schedule~ : @rates_options.CallabilitySchedule = [],
) -> Self raise @base.QlError {
  let bond = @bonds.BondBase::new(settlement_days, calendar, issue_date~)
  bond.maturity_date_ = maturity_date
  bond.set_single_redemption(
    face_amount,
    redemption,
    calendar.adjust(maturity_date, convention=payment_convention),
  )
  for call in put_call_schedule {
    @base.ql_require(
      @observe.Event::date(call) <= maturity_date,
      "Bond cannot mature before last call/put date",
    )
  }
  {
    base: CallableBondBase::new(
      bond,
      day_counter,
      @time.Once,
      put_call_schedule,
      face_amount,
    ),
  }
}

///|
pub impl CallableBond for CallableZeroCouponBond with fn callable_bond_base(
  self,
) {
  self.base
}

///|
pub impl CallableBond for CallableZeroCouponBond with fn set_callable_engine(
  self,
  engine,
) {
  self.base.pricing_engine = Some(engine)
}

///|
pub impl CallableBond for CallableZeroCouponBond with fn callable_engine(self) {
  self.base.pricing_engine
}

///|
pub impl @bonds.Bond for CallableZeroCouponBond with fn bond_base(self) {
  self.base.bond
}

///|
pub impl @observe.Observable for CallableZeroCouponBond with fn node(self) {
  self.base.bond.instrument().node()
}

///|
pub impl @valuation.Instrument for CallableZeroCouponBond with fn base(self) {
  self.base.bond.instrument()
}

///|
pub impl @valuation.Instrument for CallableZeroCouponBond with fn is_expired(
  self,
) raise {
  @bonds.Bond::bond_is_expired(self)
}

///|
pub impl @valuation.Instrument for CallableZeroCouponBond with fn setup_expired(
  self,
) {
  @bonds.Bond::setup_bond_expired(self)
}

///|
pub impl @valuation.Instrument for CallableZeroCouponBond with fn deep_update(
  self,
) {
  @bonds.Bond::deep_update_bond(self)
}

///|
struct CallableBondOasHelper {
  engine : &CallableBondEngine
  target_value : Double
}

///|
pub impl @solvers1d.SolverFunction for CallableBondOasHelper with fn value(
  self,
  spread,
) raise {
  let arguments = CallableBondEngine::core(self.engine).get_arguments()
  arguments.spread = spread
  @valuation.AbstractPricingEngine::calculate(self.engine)
  let value = CallableBondEngine::core(self.engine).get_results().bond_results.instrument_results.value
  let amount = match value {
    Some(amount) => amount
    None => @base.ql_fail("callable bond engine did not provide NPV")
  }
  self.target_value - amount
}

///|
pub impl @solvers1d.SolverFunction for CallableBondOasHelper with fn derivative(
  _self,
  _spread,
) {
  None
}

///|
struct CallableBondImpliedVolatilityHelper {
  bond : &CallableBond
  discount_curve : &@yield.YieldTermStructure
  target_value : Double
}

///|
pub impl @solvers1d.SolverFunction for CallableBondImpliedVolatilityHelper with fn value(
  self,
  volatility,
) raise {
  let curve_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  curve_handle.link_to(Some(self.discount_curve))
  let quote_handle = @quotes.make_quote_handle(volatility)
  let engine = BlackCallableFixedRateBondEngine::new(quote_handle, curve_handle)
  setup_callable_bond_arguments(self.bond, engine.core.get_arguments())
  engine.core.get_arguments().validate()
  engine.calculate()
  let settlement_value = engine.core.get_results().bond_results.settlement_value
  let value = match settlement_value {
    Some(value) => value
    None =>
      @base.ql_fail("callable bond engine did not provide settlement value")
  }
  value - self.target_value
}

///|
pub impl @solvers1d.SolverFunction for CallableBondImpliedVolatilityHelper with fn derivative(
  _self,
  _volatility,
) {
  None
}

///|
fn callable_bond_continuous_spread(
  spread : Double,
  bond : &CallableBond,
  curve : &@yield.YieldTermStructure,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
) -> Double raise @base.QlError {
  let maturity = bond.callable_bond_base().bond.maturity_date_
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let zero_rate = @yield.YieldTermStructure::zero_rate_date(
    curve,
    maturity,
    day_counter,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  )
  let base_rate = @curvebase.InterestRate::from_rate(
    zero_rate.rate(),
    day_counter,
    @curvebase.Continuous,
    @time.NoFrequency,
  )
  let spreaded_rate = @curvebase.InterestRate::from_rate(
    spread + zero_rate.rate(),
    day_counter,
    @curvebase.Continuous,
    @time.NoFrequency,
  )
  let base_equivalent = base_rate.equivalent_rate_between(
    day_counter, compounding, frequency, reference_date, maturity,
  )
  let spread_equivalent = spreaded_rate.equivalent_rate_between(
    day_counter, compounding, frequency, reference_date, maturity,
  )
  spread_equivalent.rate() - base_equivalent.rate()
}

///|
fn callable_bond_conventional_spread(
  spread : Double,
  bond : &CallableBond,
  curve : &@yield.YieldTermStructure,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
) -> Double raise @base.QlError {
  let maturity = bond.callable_bond_base().bond.maturity_date_
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let zero_rate = @yield.YieldTermStructure::zero_rate_date(
    curve,
    maturity,
    day_counter,
    compounding,
    frequency~,
  )
  let base_rate = @curvebase.InterestRate::from_rate(
    zero_rate.rate(),
    day_counter,
    compounding,
    frequency,
  )
  let spreaded_rate = @curvebase.InterestRate::from_rate(
    spread + zero_rate.rate(),
    day_counter,
    compounding,
    frequency,
  )
  let base_equivalent = base_rate.equivalent_rate_between(
    day_counter,
    @curvebase.Continuous,
    @time.NoFrequency,
    reference_date,
    maturity,
  )
  let spread_equivalent = spreaded_rate.equivalent_rate_between(
    day_counter,
    @curvebase.Continuous,
    @time.NoFrequency,
    reference_date,
    maturity,
  )
  spread_equivalent.rate() - base_equivalent.rate()
}

///|
fn callable_bond_settlement_date(
  bond : &CallableBond,
) -> @time.Date raise @base.QlError {
  let state = bond.callable_bond_base().bond
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let settlement = state.calendar_.advance(
    evaluation_date,
    state.settlement_days_,
    @time.Days,
  )
  if @base.is_null(state.issue_date_) || settlement >= state.issue_date_ {
    settlement
  } else {
    state.issue_date_
  }
}

///|
pub fn &CallableBond::impliedVolatility(
  self : &CallableBond,
  target_price : @bonds.BondPrice,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  accuracy : Double,
  max_evaluations : Int32,
  min_volatility : Double,
  max_volatility : Double,
) -> Double raise @base.QlError {
  @base.ql_require(!@bonds.Bond::bond_is_expired(self), "instrument expired")
  let curve = discount_curve.get()
  let dirty_price = match target_price.type_() {
    @bonds.Dirty => target_price.amount()
    @bonds.Clean =>
      target_price.amount() + @bonds.BondFunctions::accruedAmount(self)
  }
  let target_value = dirty_price * self.callable_bond_base().face_amount / 100.0
  let helper = CallableBondImpliedVolatilityHelper::{
    bond: self,
    discount_curve: curve,
    target_value,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(max_evaluations)
  @base.ql_wrap(fn() raise {
    solver.solve_with_bracket(
      helper,
      accuracy,
      (min_volatility + max_volatility) / 2.0,
      min_volatility,
      max_volatility,
    )
  })
}

///|
pub fn &CallableBond::oas(
  self : &CallableBond,
  clean_price : Double,
  engine_curve : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.0,
) -> Double raise @base.QlError {
  let value = match self.callable_engine() {
    Some(engine) => engine
    None => @base.ql_fail("null callable bond pricing engine")
  }
  let settle = if @base.is_null(settlement_date) {
    callable_bond_settlement_date(self)
  } else {
    settlement_date
  }
  let accrued = @bonds.BondFunctions::accruedAmount(
    self,
    settlement_date=settle,
  )
  let target_value = (clean_price + accrued) *
    self.callable_bond_base().face_amount /
    100.0
  setup_callable_bond_arguments(
    self,
    CallableBondEngine::core(value).get_arguments(),
  )
  let helper = CallableBondOasHelper::{ engine: value, target_value, }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(max_iterations)
  let continuous = @base.ql_wrap(fn() raise {
    solver.solve_with_step(helper, accuracy, guess, 0.001)
  })
  callable_bond_continuous_spread(
    continuous,
    self,
    engine_curve.get(),
    day_counter,
    compounding,
    frequency,
  )
}

///|
pub fn &CallableBond::cleanPriceOAS(
  self : &CallableBond,
  oas : Double,
  engine_curve : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let value = match self.callable_engine() {
    Some(engine) => engine
    None => @base.ql_fail("null callable bond pricing engine")
  }
  let settle = if @base.is_null(settlement_date) {
    callable_bond_settlement_date(self)
  } else {
    settlement_date
  }
  let continuous = callable_bond_conventional_spread(
    oas,
    self,
    engine_curve.get(),
    day_counter,
    compounding,
    frequency,
  )
  setup_callable_bond_arguments(
    self,
    CallableBondEngine::core(value).get_arguments(),
  )
  let arguments = CallableBondEngine::core(value).get_arguments()
  let original_spread = arguments.spread
  arguments.spread = continuous
  @base.ql_wrap(fn() raise {
    @valuation.AbstractPricingEngine::calculate(value)
  })
  arguments.spread = original_spread
  let npv = CallableBondEngine::core(value).get_results().bond_results.instrument_results.value
  let amount = match npv {
    Some(amount) => amount
    None => @base.ql_fail("callable bond engine did not provide NPV")
  }
  amount * 100.0 / self.callable_bond_base().face_amount -
  @bonds.BondFunctions::accruedAmount(self, settlement_date=settle)
}

///|
pub fn &CallableBond::effectiveDuration(
  self : &CallableBond,
  oas : Double,
  engine_curve : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  bump~ : Double = 2.0e-4,
) -> Double raise @base.QlError {
  let price = self.cleanPriceOAS(
    oas, engine_curve, day_counter, compounding, frequency,
  )
  let up = self.cleanPriceOAS(
    oas + bump,
    engine_curve,
    day_counter,
    compounding,
    frequency,
  )
  let down = self.cleanPriceOAS(
    oas - bump,
    engine_curve,
    day_counter,
    compounding,
    frequency,
  )
  let dirty = price + @bonds.BondFunctions::accruedAmount(self)
  if dirty == 0.0 {
    0.0
  } else {
    (down - up) / (2.0 * dirty * bump)
  }
}

///|
pub fn &CallableBond::effectiveConvexity(
  self : &CallableBond,
  oas : Double,
  engine_curve : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  bump~ : Double = 2.0e-4,
) -> Double raise @base.QlError {
  let price = self.cleanPriceOAS(
    oas, engine_curve, day_counter, compounding, frequency,
  )
  let up = self.cleanPriceOAS(
    oas + bump,
    engine_curve,
    day_counter,
    compounding,
    frequency,
  )
  let down = self.cleanPriceOAS(
    oas - bump,
    engine_curve,
    day_counter,
    compounding,
    frequency,
  )
  let dirty = price + @bonds.BondFunctions::accruedAmount(self)
  if dirty == 0.0 {
    0.0
  } else {
    (up + down - 2.0 * price) / (bump * bump * dirty)
  }
}
