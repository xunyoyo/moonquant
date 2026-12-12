// Ported from QuantLib v1.44 ql/instruments/makeyoyinflationcapfloor.hpp.
// Ported from QuantLib v1.44 ql/instruments/makeyoyinflationcapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2009 Chris Kenyon

///|
pub struct MakeYoYInflationCapFloor {
  priv type_ : @rates_options.YoYInflationCapFloorType
  priv index : @inflation_index.YoYInflationIndex
  priv length : Int32
  priv calendar : @time.Calendar
  priv observation_lag : @time.Period
  priv interpolation : @inflation_index.InterpolationType
  priv mut strike : Double
  priv mut first_caplet_excluded : Bool
  priv mut as_optionlet : Bool
  priv mut effective_date : @time.Date
  priv mut forward_start : @time.Period
  priv mut payment_day_counter : @time.DayCounter
  priv mut payment_adjustment : @time.BusinessDayConvention
  priv mut fixing_days : UInt32
  priv mut nominal : Double
  priv mut nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv mut pricing_engine : &@rates_options.YoYInflationCapFloorEngine?
}

///|
pub fn MakeYoYInflationCapFloor::new(
  type_ : @rates_options.YoYInflationCapFloorType,
  index : @inflation_index.YoYInflationIndex,
  length : Int32,
  calendar : @time.Calendar,
  observation_lag : @time.Period,
  interpolation : @inflation_index.InterpolationType,
) -> MakeYoYInflationCapFloor {
  let empty_nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  {
    type_,
    index,
    length,
    calendar,
    observation_lag: observation_lag.copy(),
    interpolation,
    strike: @base.null(),
    first_caplet_excluded: false,
    as_optionlet: false,
    effective_date: @base.null(),
    forward_start: Default::default(),
    payment_day_counter: @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
    payment_adjustment: @time.ModifiedFollowing,
    fixing_days: 0U,
    nominal: 1_000_000.0,
    nominal_term_structure: empty_nominal_term_structure,
    pricing_engine: None,
  }
}

///|
pub fn MakeYoYInflationCapFloor::with_nominal(
  self : MakeYoYInflationCapFloor,
  value : Double,
) -> MakeYoYInflationCapFloor {
  self.nominal = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_effective_date(
  self : MakeYoYInflationCapFloor,
  value : @time.Date,
) -> MakeYoYInflationCapFloor {
  self.effective_date = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_first_caplet_excluded(
  self : MakeYoYInflationCapFloor,
) -> MakeYoYInflationCapFloor {
  self.first_caplet_excluded = true
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_payment_day_counter(
  self : MakeYoYInflationCapFloor,
  value : @time.DayCounter,
) -> MakeYoYInflationCapFloor {
  self.payment_day_counter = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_payment_adjustment(
  self : MakeYoYInflationCapFloor,
  value : @time.BusinessDayConvention,
) -> MakeYoYInflationCapFloor {
  self.payment_adjustment = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_fixing_days(
  self : MakeYoYInflationCapFloor,
  value : UInt32,
) -> MakeYoYInflationCapFloor {
  self.fixing_days = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_pricing_engine(
  self : MakeYoYInflationCapFloor,
  engine : &@rates_options.YoYInflationCapFloorEngine?,
) -> MakeYoYInflationCapFloor {
  self.pricing_engine = engine
  self
}

///|
pub fn MakeYoYInflationCapFloor::as_optionlet(
  self : MakeYoYInflationCapFloor,
  value~ : Bool = true,
) -> MakeYoYInflationCapFloor {
  self.as_optionlet = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_strike(
  self : MakeYoYInflationCapFloor,
  value : Double,
) -> MakeYoYInflationCapFloor raise @base.QlError {
  @base.ql_require(
    self.nominal_term_structure.empty(),
    "ATM strike already given",
  )
  self.strike = value
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_atm_strike(
  self : MakeYoYInflationCapFloor,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> MakeYoYInflationCapFloor raise @base.QlError {
  @base.ql_require(@base.is_null(self.strike), "explicit strike already given")
  self.nominal_term_structure = curve
  self
}

///|
pub fn MakeYoYInflationCapFloor::with_forward_start(
  self : MakeYoYInflationCapFloor,
  value : @time.Period,
) -> MakeYoYInflationCapFloor {
  self.forward_start = value.copy()
  self
}

///|
pub fn MakeYoYInflationCapFloor::build(
  self : MakeYoYInflationCapFloor,
) -> @rates_options.YoYInflationCapFloor raise @base.QlError {
  let start_date = if !@base.is_null(self.effective_date) {
    self.effective_date
  } else {
    let reference_date = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
    let spot_date = self.calendar.advance(
      reference_date,
      self.fixing_days.reinterpret_as_int(),
      @time.Days,
    )
    spot_date.add_period(self.forward_start)
  }
  let end_date = self.calendar.advance(
    start_date,
    self.length,
    @time.Years,
    convention=@time.Unadjusted,
  )
  let schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    @time.Period::new(1, @time.Years),
    self.calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Forward,
    false,
  )
  let mut leg = @inflation_cashflows.yoyInflationLeg(
      schedule,
      self.calendar,
      self.index,
      self.observation_lag,
      self.interpolation,
    )
    .withPaymentAdjustment(self.payment_adjustment)
    .withPaymentDayCounter(self.payment_day_counter)
    .withNotionals(self.nominal)
    .build()
  if self.first_caplet_excluded && !leg.is_empty() {
    ignore(leg.remove(0))
  }
  if self.as_optionlet && leg.length() > 1 {
    leg = [leg[leg.length() - 1]]
  }
  let strike = if @base.is_null(self.strike) {
    let curve = self.nominal_term_structure.get()
    @core.CashFlows::atmRate(
      leg,
      curve,
      include_settlement_date_flows=Some(false),
      settlement_date=@curvebase.TermStructure::reference_date(curve),
    )
  } else {
    self.strike
  }
  let cap_floor = @rates_options.YoYInflationCapFloor::with_strikes(
    self.type_,
    leg,
    [strike],
  )
  match self.pricing_engine {
    Some(engine) => cap_floor.set_pricing_engine(engine)
    None => ()
  }
  cap_floor
}

///|
pub using @rates_options {type YoYInflationCapFloor}
