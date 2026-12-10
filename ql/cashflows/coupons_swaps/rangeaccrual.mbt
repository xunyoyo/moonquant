// Ported from QuantLib v1.44 ql/cashflows/rangeaccrual.hpp.
// Ported from QuantLib v1.44 ql/cashflows/rangeaccrual.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Giorgio Facchinetti
// Copyright (C) 2006, 2007 Mario Pucci

///|
pub struct RangeAccrualFloatersCoupon {
  priv floating : FloatingRateCouponBase
  priv index : @indexes.IborIndex
  priv observation_schedule : @schedules.Schedule
  priv observation_dates : Array[@time.Date]
  priv observation_times : Array[Double]
  priv start_time : Double
  priv end_time : Double
  priv lower_trigger : Double
  priv upper_trigger : Double
}

///|
pub fn RangeAccrualFloatersCoupon::new(
  payment_date : @time.Date,
  nominal : Double,
  index : @indexes.IborIndex,
  start : @time.Date,
  end : @time.Date,
  fixing_days : Int32,
  day_counter : @time.DayCounter,
  observation_schedule : @schedules.Schedule,
  lower_trigger : Double,
  upper_trigger : Double,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  reference_period_start~ : @time.Date = @base.null(),
  reference_period_end~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let floating = FloatingRateCouponBase::new(
    payment_date,
    nominal,
    start,
    end,
    fixing_days,
    index,
    gearing~,
    spread~,
    day_counter~,
    reference_period_start~,
    reference_period_end~,
  )
  @base.ql_require(lower_trigger < upper_trigger, "lowerTrigger_>=upperTrigger")
  @base.ql_require(
    observation_schedule.start_date() == start,
    "incompatible start date",
  )
  @base.ql_require(
    observation_schedule.end_date() == end,
    "incompatible end date",
  )
  let curve = index.forwarding_term_structure().get()
  let reference = @curvebase.TermStructure::reference_date(curve)
  let start_time = day_counter.year_fraction(reference, start)
  let end_time = day_counter.year_fraction(reference, end)
  let observation_dates = []
  let observation_times = []
  for i = 1; i < observation_schedule.size() - 1; i = i + 1 {
    let date = observation_schedule[i]
    observation_dates.push(date)
    observation_times.push(day_counter.year_fraction(reference, date))
  }
  {
    floating,
    index,
    observation_schedule,
    observation_dates,
    observation_times,
    start_time,
    end_time,
    lower_trigger,
    upper_trigger,
  }
}

///|
pub fn RangeAccrualFloatersCoupon::start_time(self : Self) -> Double {
  self.start_time
}

///|
pub fn RangeAccrualFloatersCoupon::end_time(self : Self) -> Double {
  self.end_time
}

///|
pub fn RangeAccrualFloatersCoupon::lower_trigger(self : Self) -> Double {
  self.lower_trigger
}

///|
pub fn RangeAccrualFloatersCoupon::upper_trigger(self : Self) -> Double {
  self.upper_trigger
}

///|
pub fn RangeAccrualFloatersCoupon::observations_no(self : Self) -> Int32 {
  self.observation_dates.length()
}

///|
pub fn RangeAccrualFloatersCoupon::observation_dates(
  self : Self,
) -> Array[@time.Date] {
  self.observation_dates.copy()
}

///|
pub fn RangeAccrualFloatersCoupon::observation_times(
  self : Self,
) -> Array[Double] {
  self.observation_times.copy()
}

///|
pub fn RangeAccrualFloatersCoupon::observation_schedule(
  self : Self,
) -> @schedules.Schedule {
  self.observation_schedule
}

///|
pub fn RangeAccrualFloatersCoupon::observations_schedule(
  self : Self,
) -> @schedules.Schedule {
  self.observation_schedule
}

///|
pub fn RangeAccrualFloatersCoupon::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn RangeAccrualFloatersCoupon::price_without_optionality(
  self : Self,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Double raise @base.QlError {
  @core.Coupon::accrual_period(self) *
  (
    self.floating.gearing * FloatingRateCoupon::indexFixing(self) +
    self.floating.spread
  ) *
  self.floating.coupon.nominal *
  curve.get().discount(self.floating.coupon.payment_date)
}

///|
let range_coupon_slot : Ref[RangeAccrualFloatersCoupon?] = Ref(None)

///|
pub fn as_range_accrual_coupon(
  flow : &@core.CashFlow,
) -> RangeAccrualFloatersCoupon? {
  range_coupon_slot.val = None
  @core.CashFlow::publish_self(flow)
  let result = range_coupon_slot.val
  range_coupon_slot.val = None
  result
}

///|
pub impl FloatingRateCoupon for RangeAccrualFloatersCoupon with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl @core.Coupon for RangeAccrualFloatersCoupon with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for RangeAccrualFloatersCoupon with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for RangeAccrualFloatersCoupon with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for RangeAccrualFloatersCoupon with fn accrued_amount(
  self,
  date,
) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for RangeAccrualFloatersCoupon with fn cashflow_base(
  self,
) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for RangeAccrualFloatersCoupon with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  self.floating.coupon.nominal
}

///|
pub impl @core.CashFlow for RangeAccrualFloatersCoupon with fn publish_self(
  self,
) {
  publish_floating_rate_coupon(self)
  range_coupon_slot.val = Some(self)
}

///|
pub impl @observe.Observable for RangeAccrualFloatersCoupon with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for RangeAccrualFloatersCoupon with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for RangeAccrualFloatersCoupon with fn base(
  self,
) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for RangeAccrualFloatersCoupon with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub struct RangeAccrualPricingData {
  coupon : RangeAccrualFloatersCoupon
  initial_values : Array[Double]
  discount : Double
  accrual_factor : Double
  spread_leg_value : Double
}

///|
pub struct RangeAccrualPricerBase {
  node : @observe.Node
  priv mut data : RangeAccrualPricingData?
}

///|
pub fn RangeAccrualPricerBase::new() -> Self {
  { node: @observe.Node::new(), data: None, }
}

///|
pub fn RangeAccrualPricerBase::pricing_data(
  self : Self,
) -> RangeAccrualPricingData raise @base.QlError {
  match self.data {
    Some(data) => data
    None => @base.ql_fail("range-accrual pricer not initialized")
  }
}

///|
pub fn RangeAccrualPricerBase::initialize(
  self : Self,
  coupon : &FloatingRateCoupon,
) -> Unit raise @base.QlError {
  let converted = as_range_accrual_coupon(coupon)
  @base.ql_require(converted is Some(_), "range-accrual coupon required")
  let range_coupon = match converted {
    Some(value) => value
    None => @base.ql_fail("range-accrual coupon required")
  }
  let index = range_coupon.index
  let curve = index.forwarding_term_structure().get()
  let discount = curve.discount(@observe.Event::date(range_coupon))
  let accrual_factor = @core.Coupon::accrual_period(range_coupon)
  let spread_leg_value = range_coupon.floating.spread *
    accrual_factor *
    discount
  let calendar = @curvebase.Index::fixing_calendar(index)
  let initial_values = []
  let dates = range_coupon.observation_schedule.dates()
  @base.ql_require(
    dates.length() == range_coupon.observations_no() + 2,
    "incompatible size of initialValues vector",
  )
  for date in dates {
    let fixing = calendar.advance(
      date,
      -range_coupon.floating.fixing_days,
      @time.Days,
    )
    initial_values.push(@curvebase.Index::fixing(index, fixing))
  }
  self.data = Some({
    coupon: range_coupon,
    discount,
    accrual_factor,
    spread_leg_value,
    initial_values,
  })
}

///|
pub(open) trait RangeAccrualPricer: FloatingRateCouponPricer {
  fn range_accrual_pricer_base(Self) -> RangeAccrualPricerBase
}

///|
pub struct RangeAccrualPricerByBgm {
  priv base : RangeAccrualPricerBase
  priv correlation : Double
  priv smile_on_expiry : &@volatility.SmileSection
  priv smile_on_payment : &@volatility.SmileSection
  priv with_smile : Bool
  priv by_call_spread : Bool
}

///|
pub fn RangeAccrualPricerByBgm::new(
  correlation : Double,
  smile_on_expiry : &@volatility.SmileSection,
  smile_on_payment : &@volatility.SmileSection,
  with_smile : Bool,
  by_call_spread : Bool,
) -> Self {
  {
    base: RangeAccrualPricerBase::new(),
    correlation,
    smile_on_expiry,
    smile_on_payment,
    with_smile,
    by_call_spread,
  }
}

///|
pub impl @observe.Observable for RangeAccrualPricerByBgm with fn node(self) {
  self.base.node
}

///|
pub impl RangeAccrualPricer for RangeAccrualPricerByBgm with fn range_accrual_pricer_base(
  self,
) {
  self.base
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn as_range_accrual_pricer(
  self,
) {
  Some(self)
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  self.base.initialize(coupon)
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn swapletRate(
  self,
) raise @base.QlError {
  let state = self.base.pricing_data()
  FloatingRateCouponPricer::swapletPrice(self) /
  (state.accrual_factor * state.discount)
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn capletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("RangeAccrualPricer::capletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn capletRate(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("RangeAccrualPricer::capletRate not implemented")
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn floorletPrice(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("RangeAccrualPricer::floorletPrice not implemented")
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn floorletRate(
  _self,
  _strike,
) raise @base.QlError {
  @base.ql_fail("RangeAccrualPricer::floorletRate not implemented")
}

///|
pub impl FloatingRateCouponPricer for RangeAccrualPricerByBgm with fn swapletPrice(
  self,
) raise @base.QlError {
  let state = self.base.pricing_data()
  let coupon = state.coupon
  let deflator = state.discount * state.initial_values[0]
  let mut result = 0.0
  for i, expiry in coupon.observation_times {
    let initial = state.initial_values[i + 1]
    let lower = self.digital_price(
      state,
      coupon.lower_trigger,
      initial,
      expiry,
      deflator,
    )
    let upper = self.digital_price(
      state,
      coupon.upper_trigger,
      initial,
      expiry,
      deflator,
    )
    let price = lower - upper
    @base.ql_require(
      price >= 0.0,
      "RangeAccrualPricerByBgm::digitalRangePrice: upper digital price exceeds lower",
    )
    result += price
  }
  coupon.floating.gearing *
  (result * state.accrual_factor / coupon.observations_no().to_double()) +
  state.spread_leg_value
}

///|
let range_digital_gap = 1.0e-8

///|
fn RangeAccrualPricingData::weights(
  self : Self,
  expiry : Double,
) -> (Double, Double) {
  (
    (expiry - self.coupon.start_time) / self.accrual_factor,
    (self.coupon.end_time - expiry) / self.accrual_factor,
  )
}

///|
pub fn RangeAccrualPricerByBgm::lambdas_over_period(
  self : Self,
  expiry : Double,
  lambda_s : Double,
  lambda_t : Double,
) -> (Double, Double) raise @base.QlError {
  let (p, q) = self.base.pricing_data().weights(expiry)
  (q * lambda_s + p * lambda_t, lambda_t)
}

///|
pub fn RangeAccrualPricerByBgm::drifts_over_period(
  self : Self,
  expiry : Double,
  lambda_s : Double,
  lambda_t : Double,
  correlation : Double,
) -> (Double, Double) raise @base.QlError {
  let state = self.base.pricing_data()
  let (p, q) = state.weights(expiry)
  let last = state.initial_values[state.initial_values.length() - 1]
  let scaled = p *
    state.accrual_factor *
    last /
    (1.0 + last * state.accrual_factor)
  let lambda = if state.coupon.start_time > 0.0 {
    q * lambda_s + p * lambda_t
  } else {
    lambda_t
  }
  let before = scaled *
    (p * lambda_t * lambda_t + q * lambda_s * lambda_t * correlation) +
    q * lambda_s * lambda_s +
    p * lambda_s * lambda_t * correlation -
    0.5 * lambda * lambda
  let after = (scaled - 0.5) * lambda_t * lambda_t
  (before, after)
}

///|
fn RangeAccrualPricerByBgm::variance(
  self : Self,
  strike : Double,
  expiry : Double,
  before : Double,
  after : Double,
) -> (Double, Double, Double) raise @base.QlError {
  let (lambda_before, lambda_after) = self.lambdas_over_period(
    expiry,
    self.smile_on_expiry.volatility(strike),
    self.smile_on_payment.volatility(strike),
  )
  (
    before * lambda_before * lambda_before + after * lambda_after * lambda_after,
    lambda_before,
    lambda_after,
  )
}

///|
fn RangeAccrualPricerByBgm::adjustment(
  self : Self,
  initial : Double,
  expiry : Double,
  before : Double,
  after : Double,
) -> Double raise @base.QlError {
  let (drift_before, drift_after) = self.drifts_over_period(
    expiry,
    self.smile_on_expiry.volatility(initial),
    self.smile_on_payment.volatility(initial),
    self.correlation,
  )
  before * drift_before + after * drift_after
}

///|
fn RangeAccrualPricerByBgm::digital_without_smile(
  self : Self,
  state : RangeAccrualPricingData,
  strike : Double,
  initial : Double,
  expiry : Double,
  deflator : Double,
) -> Double raise @base.QlError {
  let before = state.coupon.start_time
  let after = expiry - before
  let (variance, _, _) = self.variance(strike, expiry, before, after)
  let adjustment = self.adjustment(initial, expiry, before, after)
  let d2 = (@math.ln(initial / strike) + adjustment - 0.5 * variance) /
    variance.sqrt()
  let result = deflator *
    @distributions.CumulativeNormalDistribution::new().evaluate(d2)
  @base.ql_require(
    result > 0.0,
    "digitalPriceWithoutSmile: result must be positive",
  )
  @base.ql_require(
    result / deflator <= 1.0,
    "digitalPriceWithoutSmile: result/deflator > 1",
  )
  result
}

///|
fn RangeAccrualPricerByBgm::digital_price(
  self : Self,
  state : RangeAccrualPricingData,
  strike : Double,
  initial : Double,
  expiry : Double,
  deflator : Double,
) -> Double raise @base.QlError {
  if strike <= range_digital_gap / 2.0 {
    return deflator
  }
  if !self.with_smile {
    return self.digital_without_smile(state, strike, initial, expiry, deflator)
  }
  let previous_strike = strike - range_digital_gap / 2.0
  let next_strike = strike + range_digital_gap / 2.0
  let before = state.coupon.start_time.max(0.0)
  let after = (expiry - state.coupon.start_time).min(expiry)
  let adjusted_forward = initial *
    @math.exp(self.adjustment(initial, expiry, before, after))
  let tolerance = @math.pow(range_digital_gap, 0.2)
  let result = if self.by_call_spread {
    let (previous_variance, _, _) = self.variance(
      previous_strike, expiry, before, after,
    )
    let (next_variance, _, _) = self.variance(
      next_strike, expiry, before, after,
    )
    let next_call = @formulas.black_formula(
      @valuation.Call,
      next_strike,
      adjusted_forward,
      next_variance.sqrt(),
      discount=deflator,
    )
    let previous_call = @formulas.black_formula(
      @valuation.Call,
      previous_strike,
      adjusted_forward,
      previous_variance.sqrt(),
      discount=deflator,
    )
    @base.ql_ensure(
      next_call < previous_call,
      "callSpreadPrice: nextCall must be less than previousCall",
    )
    (previous_call - next_call) / (next_strike - previous_strike)
  } else {
    let without_smile = self.digital_without_smile(
      state, strike, initial, expiry, deflator,
    )
    let slope_s = (
        self.smile_on_expiry.volatility(next_strike) -
        self.smile_on_expiry.volatility(previous_strike)
      ) /
      range_digital_gap
    let slope_t = (
        self.smile_on_payment.volatility(next_strike) -
        self.smile_on_payment.volatility(previous_strike)
      ) /
      range_digital_gap
    let (p, q) = state.weights(expiry)
    let slope = if state.coupon.start_time > 0.0 {
      q * slope_s + p * slope_t
    } else {
      0.0
    }
    let (variance, lambda_before, lambda_after) = self.variance(
      strike, expiry, before, after,
    )
    let std_dev = variance.sqrt()
    let d1 = (@math.ln(adjusted_forward / strike) + 0.5 * variance) / std_dev
    let scale = (before * lambda_before + after * lambda_after) *
      (1.0 / std_dev)
    let correction = -adjusted_forward *
      @distributions.NormalDistribution::new().evaluate(d1) *
      scale *
      slope *
      deflator
    @base.ql_require(
      (correction / deflator).abs() <= 1.0 + tolerance,
      "smileCorrection: abs(result/deflator) exceeds bound",
    )
    without_smile + correction
  }
  @base.ql_require(
    result > -range_digital_gap.sqrt(),
    "digitalPriceWithSmile: result below bound",
  )
  @base.ql_require(
    result / deflator <= 1.0 + tolerance,
    "digitalPriceWithSmile: result/deflator exceeds bound",
  )
  result
}

///|
pub struct RangeAccrualLeg {
  priv schedule : @schedules.Schedule
  priv index : @indexes.IborIndex
  priv mut notionals : Array[Double]
  priv mut fixing_days : Array[Int32]
  priv mut gearings : Array[Double]
  priv mut spreads : Array[Double]
  priv mut lower_triggers : Array[Double]
  priv mut upper_triggers : Array[Double]
  priv mut payment_day_counter : @time.DayCounter
  priv mut payment_adjustment : @time.BusinessDayConvention
  priv mut observation_tenor : @time.Period
  priv mut observation_convention : @time.BusinessDayConvention
}

///|
pub fn RangeAccrualLeg::new(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
) -> Self {
  {
    schedule,
    index,
    notionals: [],
    fixing_days: [],
    gearings: [],
    spreads: [],
    lower_triggers: [],
    upper_triggers: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    observation_tenor: Default::default(),
    observation_convention: @time.ModifiedFollowing,
  }
}

///|
pub fn RangeAccrualLeg::with_notional(self : Self, value : Double) -> Self {
  self.notionals = [value]
  self
}

///|
pub fn RangeAccrualLeg::with_notionals(
  self : Self,
  values : Array[Double],
) -> Self {
  self.notionals = values.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_fixing_day(self : Self, value : Int32) -> Self {
  self.fixing_days = [value]
  self
}

///|
pub fn RangeAccrualLeg::with_fixing_days(
  self : Self,
  values : Array[Int32],
) -> Self {
  self.fixing_days = values.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_gearing(self : Self, value : Double) -> Self {
  self.gearings = [value]
  self
}

///|
pub fn RangeAccrualLeg::with_gearings(
  self : Self,
  values : Array[Double],
) -> Self {
  self.gearings = values.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_spread(self : Self, value : Double) -> Self {
  self.spreads = [value]
  self
}

///|
pub fn RangeAccrualLeg::with_spreads(
  self : Self,
  values : Array[Double],
) -> Self {
  self.spreads = values.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_lower_trigger(self : Self, value : Double) -> Self {
  self.lower_triggers = [value]
  self
}

///|
pub fn RangeAccrualLeg::with_lower_triggers(
  self : Self,
  values : Array[Double],
) -> Self {
  self.lower_triggers = values.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_upper_trigger(self : Self, value : Double) -> Self {
  self.upper_triggers = [value]
  self
}

///|
pub fn RangeAccrualLeg::with_upper_triggers(
  self : Self,
  values : Array[Double],
) -> Self {
  self.upper_triggers = values.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_payment_day_counter(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.payment_day_counter = value
  self
}

///|
pub fn RangeAccrualLeg::with_payment_adjustment(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.payment_adjustment = value
  self
}

///|
pub fn RangeAccrualLeg::with_observation_tenor(
  self : Self,
  value : @time.Period,
) -> Self {
  self.observation_tenor = value.copy()
  self
}

///|
pub fn RangeAccrualLeg::with_observation_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.observation_convention = value
  self
}

///|
pub fn RangeAccrualLeg::build(self : Self) -> @core.Leg raise @base.QlError {
  @base.ql_require(!self.notionals.is_empty(), "no notional given")
  let periods = self.schedule.size() - 1
  for
    (name, count) in [
      ("nominals", self.notionals.length()),
      ("fixingDays", self.fixing_days.length()),
      ("gearings", self.gearings.length()),
      ("spreads", self.spreads.length()),
      ("lowerTriggers", self.lower_triggers.length()),
      ("upperTriggers", self.upper_triggers.length()),
    ] {
    @base.ql_require(count <= periods, "too many " + name)
  }
  let calendar = self.schedule.calendar()
  let convention = self.schedule.business_day_convention()
  let leg : @core.Leg = Array::new(capacity=periods)
  for i = 0; i < periods; i = i + 1 {
    let start = self.schedule[i]
    let end = self.schedule[i + 1]
    let payment = calendar.adjust(end, convention=self.payment_adjustment)
    let irregular = self.schedule.has_is_regular() &&
      !self.schedule.is_regular(i + 1)
    let ref_start = if i == 0 && irregular {
      calendar.adjust(end.sub_period(self.schedule.tenor()), convention~)
    } else {
      start
    }
    let ref_end = if i == periods - 1 && irregular {
      calendar.adjust(start.add_period(self.schedule.tenor()), convention~)
    } else {
      end
    }
    let nominal = @base.get(self.notionals, i, @base.null())
    let gearing = @base.get(self.gearings, i, 1.0)
    let spread = @base.get(self.spreads, i, 0.0)
    if gearing == 0.0 {
      leg.push(
        @core.FixedRateCoupon::new(
          payment,
          nominal,
          spread,
          self.payment_day_counter,
          start,
          end,
          reference_period_start=ref_start,
          reference_period_end=ref_end,
        ),
      )
    } else {
      let observations = @schedules.Schedule::new(
        start,
        end,
        self.observation_tenor,
        calendar,
        self.observation_convention,
        self.observation_convention,
        @time.Forward,
        false,
      )
      leg.push(
        RangeAccrualFloatersCoupon::new(
          payment,
          nominal,
          self.index,
          start,
          end,
          @base.get(self.fixing_days, i, 2),
          self.payment_day_counter,
          observations,
          @base.get(self.lower_triggers, i, @base.null()),
          @base.get(self.upper_triggers, i, @base.null()),
          gearing~,
          spread~,
          reference_period_start=ref_start,
          reference_period_end=ref_end,
        ),
      )
    }
  }
  leg
}
