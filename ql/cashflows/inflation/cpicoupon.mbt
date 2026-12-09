// Ported from QuantLib v1.44 ql/cashflows/cpicoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/cpicoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2022 Quaternion Risk Management Ltd

///|
pub using @core {type Leg}

///|
/// State corresponding to CPICoupon's protected C++ data members.
pub struct CPICouponBase {
  inflation : InflationCouponBase
  base_cpi : Double
  cpi_index : @inflation_index.ZeroInflationIndex
  fixed_rate : Double
  observation_interpolation : @inflation_index.InterpolationType
  base_date : @time.Date
}

///|
/// Publishes a CPI coupon for cross-package type dispatch.
pub fn publish_cpi_coupon(coupon : CPICoupon) -> Unit {
  cpi_coupon_slot.val = Some(coupon)
}

///|
let cpi_coupon_slot : Ref[CPICoupon?] = Ref(None)

///|
pub fn as_cpi_coupon(coupon : &InflationCoupon) -> CPICoupon? {
  cpi_coupon_slot.val = None
  @core.CashFlow::publish_self(coupon)
  let result = cpi_coupon_slot.val
  cpi_coupon_slot.val = None
  result
}

///|
/// A coupon paying a fixed rate multiplied by a zero inflation index ratio.
pub struct CPICoupon {
  state : CPICouponBase
}

///|
pub fn CPICoupon::new(
  base_cpi : Double,
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation : @inflation_index.InterpolationType,
  day_counter : @time.DayCounter,
  fixed_rate : Double,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> CPICoupon raise @base.QlError {
  CPICoupon::make(
    base_cpi,
    @base.null(),
    payment_date,
    nominal,
    start_date,
    end_date,
    index,
    observation_lag,
    observation_interpolation,
    day_counter,
    fixed_rate,
    reference_period_start,
    reference_period_end,
    ex_coupon_date,
  )
}

///|
pub fn CPICoupon::with_base_date(
  base_date : @time.Date,
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation : @inflation_index.InterpolationType,
  day_counter : @time.DayCounter,
  fixed_rate : Double,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> CPICoupon raise @base.QlError {
  CPICoupon::make(
    @base.null(),
    base_date,
    payment_date,
    nominal,
    start_date,
    end_date,
    index,
    observation_lag,
    observation_interpolation,
    day_counter,
    fixed_rate,
    reference_period_start,
    reference_period_end,
    ex_coupon_date,
  )
}

///|
pub fn CPICoupon::with_base_cpi_and_date(
  base_cpi : Double,
  base_date : @time.Date,
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation : @inflation_index.InterpolationType,
  day_counter : @time.DayCounter,
  fixed_rate : Double,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
) -> CPICoupon raise @base.QlError {
  CPICoupon::make(
    base_cpi, base_date, payment_date, nominal, start_date, end_date, index, observation_lag,
    observation_interpolation, day_counter, fixed_rate, reference_period_start, reference_period_end,
    ex_coupon_date,
  )
}

///|
fn CPICoupon::make(
  base_cpi : Double,
  base_date : @time.Date,
  payment_date : @time.Date,
  nominal : Double,
  start_date : @time.Date,
  end_date : @time.Date,
  index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation : @inflation_index.InterpolationType,
  day_counter : @time.DayCounter,
  fixed_rate : Double,
  reference_period_start : @time.Date,
  reference_period_end : @time.Date,
  ex_coupon_date : @time.Date,
) -> CPICoupon raise @base.QlError {
  @base.ql_require(
    !@base.is_null(base_cpi) || !@base.is_null(base_date),
    "baseCPI and baseDate can not be both null, provide a valid baseCPI or baseDate",
  )
  let abs_base_cpi = if base_cpi >= 0.0 { base_cpi } else { -base_cpi }
  @base.ql_require(
    @base.is_null(base_cpi) || abs_base_cpi > 1.0e-16,
    "|baseCPI_| < 1e-16, future divide-by-zero problem",
  )
  let inflation = InflationCouponBase::new(
    payment_date,
    nominal,
    start_date,
    end_date,
    0,
    index,
    observation_lag,
    day_counter,
    reference_period_start~,
    reference_period_end~,
    ex_coupon_date~,
  )
  {
    state: {
      inflation,
      base_cpi,
      cpi_index: index,
      fixed_rate,
      observation_interpolation,
      base_date,
    },
  }
}

///|
pub fn CPICouponBase::accept(
  self : CPICouponBase,
  visitor : @observe.Visitor[CPICouponBase],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn CPICoupon::accept(
  self : CPICoupon,
  visitor : @observe.Visitor[CPICoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn CPICoupon::fixedRate(self : CPICoupon) -> Double {
  self.state.fixed_rate
}

///|
pub fn CPICoupon::baseCPI(self : CPICoupon) -> Double {
  self.state.base_cpi
}

///|
pub fn CPICoupon::baseDate(self : CPICoupon) -> @time.Date {
  self.state.base_date
}

///|
pub fn CPICoupon::observationInterpolation(
  self : CPICoupon,
) -> @inflation_index.InterpolationType {
  self.state.observation_interpolation
}

///|
pub fn CPICoupon::cpiIndex(
  self : CPICoupon,
) -> @inflation_index.ZeroInflationIndex {
  self.state.cpi_index
}

///|
pub fn CPICoupon::indexFixing(self : CPICoupon) -> Double raise @base.QlError {
  @inflation_index.CPI::lagged_fixing(
    self.cpiIndex(),
    @core.Coupon::accrual_end_date(self),
    InflationCoupon::observationLag(self),
    self.observationInterpolation(),
  )
}

///|
pub fn CPICoupon::indexRatio(
  self : CPICoupon,
  date : @time.Date,
) -> Double raise @base.QlError {
  let base_cpi = self.baseCPI()
  let initial = if @base.is_null(base_cpi) {
    @inflation_index.CPI::lagged_fixing(
      self.cpiIndex(),
      self.baseDate().add_period(InflationCoupon::observationLag(self)),
      InflationCoupon::observationLag(self),
      self.observationInterpolation(),
    )
  } else {
    base_cpi
  }
  let fixing = @inflation_index.CPI::lagged_fixing(
    self.cpiIndex(),
    date,
    InflationCoupon::observationLag(self),
    self.observationInterpolation(),
  )
  fixing / initial
}

///|
pub fn CPICoupon::adjustedIndexGrowth(
  self : CPICoupon,
) -> Double raise @base.QlError {
  InflationCoupon::rate(self) / self.fixedRate()
}

///|
pub impl InflationCoupon for CPICoupon with fn inflation_base(self) {
  self.state.inflation
}

///|
pub impl InflationCoupon for CPICoupon with fn checkPricer(_, pricer) {
  as_cpi_coupon_pricer(pricer) is Some(_)
}

///|
pub impl InflationCoupon for CPICoupon with fn performCalculations(self) raise @base.QlError {
  let pricer = match self.state.inflation.pricer {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  pricer.initialize(self)
  self.state.inflation.rate = pricer.swapletRate()
}

///|
pub impl InflationCoupon for CPICoupon with fn accruedAmount(self, date) raise @base.QlError {
  let base = self.state.inflation.coupon
  if date <= base.accrual_start_date || date > base.payment_date {
    0.0
  } else {
    let pricer = match self.state.inflation.pricer {
      Some(value) =>
        match as_cpi_coupon_pricer(value) {
          Some(pricer) => pricer
          None => @base.ql_fail("pricer not set or of wrong type")
        }
      None => @base.ql_fail("pricer not set or of wrong type")
    }
    InflationCouponPricer::initialize(pricer, self)
    base.nominal *
    CPICouponPricerContract::accruedRate(pricer, date) *
    @core.Coupon::accrued_period(self, date)
  }
}

///|
pub impl @core.Coupon for CPICoupon with fn coupon_base(self) {
  self.state.inflation.coupon
}

///|
pub impl @core.Coupon for CPICoupon with fn day_counter(self) {
  self.state.inflation.day_counter
}

///|
pub impl @core.Coupon for CPICoupon with fn rate(self) raise @base.QlError {
  InflationCoupon::rate(self)
}

///|
pub impl @core.Coupon for CPICoupon with fn accrued_amount(self, date) raise @base.QlError {
  InflationCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for CPICoupon with fn cashflow_base(self) {
  self.state.inflation.coupon.cashflow
}

///|
pub impl @core.CashFlow for CPICoupon with fn amount(self) raise @base.QlError {
  InflationCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for CPICoupon with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for CPICoupon with fn publish_self(self) {
  publish_cpi_coupon(self)
  publish_inflation_coupon(self)
}

///|
pub impl @observe.Observable for CPICoupon with fn node(self) {
  self.state.inflation.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for CPICoupon with fn date(self) {
  self.state.inflation.coupon.payment_date
}

///|
pub impl @observe.Event for CPICoupon with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.LazyObjectBehavior for CPICoupon with fn base(self) {
  self.state.inflation.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for CPICoupon with fn perform_calculations(
  self,
) raise {
  InflationCoupon::performCalculations(self)
}

///|
/// CPI-indexed cash flow without coupon accruals.
pub struct CPICashFlow {
  indexed_cash_flow : @core.IndexedCashFlow
  base_fixing_ : Double
  observation_date_ : @time.Date
  observation_lag_ : @time.Period
  interpolation_ : @inflation_index.InterpolationType
  frequency_ : @time.Frequency
  index_ : @inflation_index.ZeroInflationIndex
}

///|
priv struct CPICashFlowOverrides {
  index : @inflation_index.ZeroInflationIndex
  base_fixing : Double
  base_date : @time.Date
  observation_date : @time.Date
  observation_lag : @time.Period
  interpolation : @inflation_index.InterpolationType
}

///|
impl @core.IndexedCashFlowOverrides for CPICashFlowOverrides with fn base_fixing(
  self,
  _flow,
) raise @base.QlError {
  if !@base.is_null(self.base_fixing) {
    self.base_fixing
  } else {
    @base.ql_require(!@base.is_null(self.base_date), "no base date specified")
    @inflation_index.CPI::lagged_fixing(
      self.index,
      self.base_date,
      @time.Period::new(0, @time.Months),
      self.interpolation,
    )
  }
}

///|
impl @core.IndexedCashFlowOverrides for CPICashFlowOverrides with fn index_fixing(
  self,
  _flow,
) raise @base.QlError {
  @inflation_index.CPI::lagged_fixing(
    self.index,
    self.observation_date,
    self.observation_lag,
    self.interpolation,
  )
}

///|
pub fn CPICashFlow::new(
  notional : Double,
  index : @inflation_index.ZeroInflationIndex,
  base_date : @time.Date,
  base_fixing : Double,
  observation_date : @time.Date,
  observation_lag : @time.Period,
  interpolation : @inflation_index.InterpolationType,
  payment_date : @time.Date,
  growth_only~ : Bool = false,
) -> CPICashFlow raise @base.QlError {
  @base.ql_require(
    !@base.is_null(base_fixing) || !@base.is_null(base_date),
    "baseCPI and baseDate can not be both null, provide a valid baseCPI or baseDate",
  )
  let abs_base_fixing = if base_fixing >= 0.0 {
    base_fixing
  } else {
    -base_fixing
  }
  @base.ql_require(
    @base.is_null(base_fixing) || abs_base_fixing > 1.0e-16,
    "|baseCPI_| < 1e-16, future divide-by-zero problem",
  )
  let overrides = CPICashFlowOverrides::{
    index,
    base_fixing,
    base_date,
    observation_date,
    observation_lag: observation_lag.copy(),
    interpolation,
  }
  let indexed_cash_flow = @core.IndexedCashFlow::new(
    notional,
    index,
    base_date,
    observation_date.sub_period(observation_lag),
    payment_date,
    growth_only~,
    overrides~,
  )
  {
    indexed_cash_flow,
    base_fixing_: base_fixing,
    observation_date_: observation_date,
    observation_lag_: observation_lag.copy(),
    interpolation_: interpolation,
    frequency_: @inflation_index.InflationIndex::frequency(index),
    index_: index,
  }
}

///|
pub fn CPICashFlow::baseFixing(
  self : CPICashFlow,
) -> Double raise @base.QlError {
  self.indexed_cash_flow.base_fixing()
}

///|
pub fn CPICashFlow::baseDate(
  self : CPICashFlow,
) -> @time.Date raise @base.QlError {
  let date = self.indexed_cash_flow.base_date()
  @base.ql_require(!@base.is_null(date), "no base date specified")
  date
}

///|
pub fn CPICashFlow::notional(self : CPICashFlow) -> Double {
  self.indexed_cash_flow.notional()
}

///|
pub fn CPICashFlow::fixingDate(self : CPICashFlow) -> @time.Date {
  self.indexed_cash_flow.fixing_date()
}

///|
pub fn CPICashFlow::index(self : CPICashFlow) -> &@curvebase.Index {
  self.indexed_cash_flow.index()
}

///|
pub fn CPICashFlow::growthOnly(self : CPICashFlow) -> Bool {
  self.indexed_cash_flow.growth_only()
}

///|
pub fn CPICashFlow::observationDate(self : CPICashFlow) -> @time.Date {
  self.observation_date_
}

///|
pub fn CPICashFlow::observationLag(self : CPICashFlow) -> @time.Period {
  self.observation_lag_.copy()
}

///|
pub fn CPICashFlow::interpolation(
  self : CPICashFlow,
) -> @inflation_index.InterpolationType {
  self.interpolation_
}

///|
pub fn CPICashFlow::frequency(self : CPICashFlow) -> @time.Frequency {
  self.frequency_
}

///|
pub fn CPICashFlow::cpiIndex(
  self : CPICashFlow,
) -> @inflation_index.ZeroInflationIndex {
  self.index_
}

///|
pub fn CPICashFlow::indexFixing(
  self : CPICashFlow,
) -> Double raise @base.QlError {
  self.indexed_cash_flow.index_fixing()
}

///|
pub fn CPICashFlow::accept(
  self : CPICashFlow,
  visitor : @observe.Visitor[CPICashFlow],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @core.CashFlow for CPICashFlow with fn cashflow_base(self) {
  @core.CashFlow::cashflow_base(self.indexed_cash_flow)
}

///|
pub impl @observe.Observable for CPICashFlow with fn node(self) {
  @observe.Observable::node(self.indexed_cash_flow)
}

///|
pub impl @observe.Event for CPICashFlow with fn date(self) {
  @observe.Event::date(self.indexed_cash_flow)
}

///|
pub impl @observe.Event for CPICashFlow with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.LazyObjectBehavior for CPICashFlow with fn base(self) {
  @observe.LazyObjectBehavior::base(self.indexed_cash_flow)
}

///|
pub impl @observe.LazyObjectBehavior for CPICashFlow with fn perform_calculations(
  self,
) raise {
  @core.CashFlow::perform_calculations(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for CPICashFlow with fn amount(self) raise @base.QlError {
  @core.CashFlow::amount(self.indexed_cash_flow)
}

///|
pub impl @core.CashFlow for CPICashFlow with fn publish_self(self) {
  @core.CashFlow::publish_self(self.indexed_cash_flow)
}

///|
pub struct CPILeg {
  schedule : @schedules.Schedule
  index : @inflation_index.ZeroInflationIndex
  base_cpi : Double
  observation_lag : @time.Period
  mut notionals : Array[Double]
  mut fixed_rates : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut payment_calendar : @time.Calendar
  mut observation_interpolation : @inflation_index.InterpolationType
  mut subtract_inflation_nominal : Bool
  mut caps : Array[Double]
  mut floors : Array[Double]
  mut ex_coupon_period : @time.Period
  mut ex_coupon_calendar : @time.Calendar
  mut ex_coupon_adjustment : @time.BusinessDayConvention
  mut ex_coupon_end_of_month : Bool
  mut base_date : @time.Date
}

///|
pub fn CPILeg::new(
  schedule : @schedules.Schedule,
  index : @inflation_index.ZeroInflationIndex,
  base_cpi : Double,
  observation_lag : @time.Period,
) -> CPILeg {
  {
    schedule,
    index,
    base_cpi,
    observation_lag: observation_lag.copy(),
    notionals: [],
    fixed_rates: [],
    payment_day_counter: @daycounters.Thirty360::new(
      @daycounters.Thirty360Convention::BondBasis,
    ).to_day_counter(),
    payment_adjustment: @time.ModifiedFollowing,
    payment_calendar: schedule.calendar(),
    observation_interpolation: @inflation_index.Flat,
    subtract_inflation_nominal: true,
    caps: [],
    floors: [],
    ex_coupon_period: Default::default(),
    ex_coupon_calendar: @time.Calendar::new(),
    ex_coupon_adjustment: @time.Following,
    ex_coupon_end_of_month: false,
    base_date: @base.null(),
  }
}

///|
pub fn CPILeg::withNotionals(self : CPILeg, notional : Double) -> CPILeg {
  self.notionals = [notional]
  self
}

///|
pub fn CPILeg::withNotionalsArray(
  self : CPILeg,
  notionals : Array[Double],
) -> CPILeg {
  self.notionals = notionals
  self
}

///|
pub fn CPILeg::withFixedRates(self : CPILeg, fixed_rate : Double) -> CPILeg {
  self.fixed_rates = [fixed_rate]
  self
}

///|
pub fn CPILeg::withFixedRatesArray(
  self : CPILeg,
  fixed_rates : Array[Double],
) -> CPILeg {
  self.fixed_rates = fixed_rates
  self
}

///|
pub fn CPILeg::withPaymentDayCounter(
  self : CPILeg,
  day_counter : @time.DayCounter,
) -> CPILeg {
  self.payment_day_counter = day_counter
  self
}

///|
pub fn CPILeg::withPaymentAdjustment(
  self : CPILeg,
  adjustment : @time.BusinessDayConvention,
) -> CPILeg {
  self.payment_adjustment = adjustment
  self
}

///|
pub fn CPILeg::withPaymentCalendar(
  self : CPILeg,
  calendar : @time.Calendar,
) -> CPILeg {
  self.payment_calendar = calendar
  self
}

///|
pub fn CPILeg::withObservationInterpolation(
  self : CPILeg,
  interpolation : @inflation_index.InterpolationType,
) -> CPILeg {
  self.observation_interpolation = interpolation
  self
}

///|
pub fn CPILeg::withSubtractInflationNominal(
  self : CPILeg,
  growth_only : Bool,
) -> CPILeg {
  self.subtract_inflation_nominal = growth_only
  self
}

///|
pub fn CPILeg::withCaps(self : CPILeg, cap : Double) -> CPILeg {
  self.caps = [cap]
  self
}

///|
pub fn CPILeg::withCapsArray(self : CPILeg, caps : Array[Double]) -> CPILeg {
  self.caps = caps
  self
}

///|
pub fn CPILeg::withFloors(self : CPILeg, floor : Double) -> CPILeg {
  self.floors = [floor]
  self
}

///|
pub fn CPILeg::withFloorsArray(self : CPILeg, floors : Array[Double]) -> CPILeg {
  self.floors = floors
  self
}

///|
pub fn CPILeg::withExCouponPeriod(
  self : CPILeg,
  period : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month~ : Bool = false,
) -> CPILeg {
  self.ex_coupon_period = period.copy()
  self.ex_coupon_calendar = calendar
  self.ex_coupon_adjustment = convention
  self.ex_coupon_end_of_month = end_of_month
  self
}

///|
pub fn CPILeg::withBaseDate(self : CPILeg, base_date : @time.Date) -> CPILeg {
  self.base_date = base_date
  self
}

///|
fn cpi_leg_get(
  values : Array[Double],
  index : Int32,
  default_value : Double,
) -> Double {
  if index < values.length() {
    values[index]
  } else {
    default_value
  }
}

///|
pub fn CPILeg::build(self : CPILeg) -> @core.Leg raise @base.QlError {
  @base.ql_require(self.notionals.length() > 0, "no notional given")
  let count = self.schedule.size() - 1
  let leg : @core.Leg = []
  let mut base_date = self.base_date
  if count > 0 {
    @base.ql_require(self.fixed_rates.length() > 0, "no fixedRates given")
    if @base.is_null(base_date) && @base.is_null(self.base_cpi) {
      base_date = self.schedule.date(0).sub_period(self.observation_lag)
    }
    for i = 0; i < count; i = i + 1 {
      let start = self.schedule.date(i)
      let end = self.schedule.date(i + 1)
      let mut ref_start = start
      let mut ref_end = end
      let payment_date = self.payment_calendar.adjust(
        end,
        convention=self.payment_adjustment,
      )
      let ex_coupon_date = if self.ex_coupon_period == Default::default() {
        @base.null()
      } else {
        self.ex_coupon_calendar.advance_period(
          payment_date,
          -self.ex_coupon_period,
          convention=self.ex_coupon_adjustment,
          end_of_month=self.ex_coupon_end_of_month,
        )
      }
      if i == 0 &&
        self.schedule.has_is_regular() &&
        !self.schedule.is_regular(i + 1) {
        ref_start = self.schedule
          .calendar()
          .adjust(
            end.sub_period(self.schedule.tenor()),
            convention=self.schedule.business_day_convention(),
          )
      }
      if i == count - 1 &&
        self.schedule.has_is_regular() &&
        !self.schedule.is_regular(i + 1) {
        ref_end = self.schedule
          .calendar()
          .adjust(
            start.add_period(self.schedule.tenor()),
            convention=self.schedule.business_day_convention(),
          )
      }
      let fixed_rate = cpi_leg_get(self.fixed_rates, i, 1.0)
      let nominal = cpi_leg_get(self.notionals, i, 0.0)
      if fixed_rate == 0.0 {
        let rate = @core.effective_fixed_rate([], self.caps, self.floors, i)
        let coupon = @core.FixedRateCoupon::new(
          payment_date,
          nominal,
          rate,
          self.payment_day_counter,
          start,
          end,
          reference_period_start=ref_start,
          reference_period_end=ref_end,
          ex_coupon_date~,
        )
        leg.push(coupon)
      } else {
        @base.ql_require(
          @core.no_option(self.caps, self.floors, i),
          "caps/floors on CPI coupons not implemented.",
        )
        let coupon = CPICoupon::with_base_cpi_and_date(
          self.base_cpi,
          base_date,
          payment_date,
          nominal,
          start,
          end,
          self.index,
          self.observation_lag,
          self.observation_interpolation,
          self.payment_day_counter,
          fixed_rate,
          reference_period_start=ref_start,
          reference_period_end=ref_end,
          ex_coupon_date~,
        )
        leg.push(coupon)
      }
    }
  }
  let final_date = self.schedule.date(count)
  let payment_date = self.payment_calendar.adjust(
    final_date,
    convention=self.payment_adjustment,
  )
  leg.push(
    CPICashFlow::new(
      cpi_leg_get(self.notionals, count, 0.0),
      self.index,
      base_date,
      self.base_cpi,
      final_date,
      self.observation_lag,
      self.observation_interpolation,
      payment_date,
      growth_only=self.subtract_inflation_nominal,
    ),
  )
  setCouponPricer(leg, CPICouponPricer::new())
  leg
}
