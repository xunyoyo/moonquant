// Ported from QuantLib v1.44 ql/instruments/makecapfloor.hpp.
// Ported from QuantLib v1.44 ql/instruments/makecapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub using @capfloor {type CapFloor}

///|
/// Builds standard market caps and floors from an Ibor floating leg.
pub struct MakeCapFloor {
  priv type_ : @capfloor.CapFloorType
  priv swap_builder : @coupons.MakeVanillaSwap
  priv mut strike : Double
  priv mut first_caplet_excluded : Bool
  priv mut as_optionlet : Bool
  priv mut engine : &@capfloor.CapFloorEngine?
}

///|
pub fn MakeCapFloor::new(
  type_ : @capfloor.CapFloorType,
  tenor : @time.Period,
  ibor_index : @indexes.IborIndex,
) -> Self {
  // Explicit fixed-leg conventions avoid inferring them from the index currency.
  let swap_builder = @coupons.MakeVanillaSwap::new(tenor, ibor_index)
    .with_fixed_rate(0.0)
    .with_fixed_leg_tenor(@time.Period::new(1, @time.Years))
    .with_fixed_leg_day_count(
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
  {
    type_,
    swap_builder,
    strike: @base.null(),
    first_caplet_excluded: true,
    as_optionlet: false,
    engine: None,
  }
}

///|
#deprecated("Use new with with_strike and/or with_forward_start")
pub fn MakeCapFloor::new_with_strike(
  type_ : @capfloor.CapFloorType,
  tenor : @time.Period,
  ibor_index : @indexes.IborIndex,
  strike : Double,
  forward_start~ : @time.Period = Default::default(),
) -> Self {
  MakeCapFloor::new(type_, tenor, ibor_index)
  .with_strike(strike)
  .with_forward_start(forward_start)
}

///|
pub fn MakeCapFloor::with_nominal(self : Self, value : Double) -> Self {
  ignore(self.swap_builder.with_nominal(value))
  self
}

///|
pub fn MakeCapFloor::with_strike(self : Self, value : Double) -> Self {
  self.strike = value
  self
}

///|
pub fn MakeCapFloor::with_forward_start(
  self : Self,
  period : @time.Period,
) -> Self {
  ignore(self.swap_builder.with_forward_start(period.copy()))
  self.first_caplet_excluded = period.length() == 0
  self
}

///|
pub fn MakeCapFloor::with_effective_date(
  self : Self,
  date : @time.Date,
  first_caplet_excluded : Bool,
) -> Self {
  ignore(self.swap_builder.with_effective_date(date))
  self.first_caplet_excluded = first_caplet_excluded
  self
}

///|
pub fn MakeCapFloor::with_tenor(self : Self, tenor : @time.Period) -> Self {
  ignore(self.swap_builder.with_floating_leg_tenor(tenor.copy()))
  self
}

///|
pub fn MakeCapFloor::with_calendar(
  self : Self,
  calendar : @time.Calendar,
) -> Self {
  ignore(self.swap_builder.with_floating_leg_calendar(calendar))
  self
}

///|
pub fn MakeCapFloor::with_convention(
  self : Self,
  convention : @time.BusinessDayConvention,
) -> Self {
  ignore(self.swap_builder.with_floating_leg_convention(convention))
  self
}

///|
pub fn MakeCapFloor::with_termination_date_convention(
  self : Self,
  convention : @time.BusinessDayConvention,
) -> Self {
  ignore(
    self.swap_builder.with_floating_leg_termination_date_convention(convention),
  )
  self
}

///|
pub fn MakeCapFloor::with_rule(
  self : Self,
  rule : @time.DateGeneration,
) -> Self {
  ignore(self.swap_builder.with_floating_leg_rule(rule))
  self
}

///|
pub fn MakeCapFloor::with_end_of_month(
  self : Self,
  flag~ : Bool = true,
) -> Self {
  ignore(self.swap_builder.with_floating_leg_end_of_month(value=flag))
  self
}

///|
pub fn MakeCapFloor::with_first_date(self : Self, date : @time.Date) -> Self {
  ignore(self.swap_builder.with_floating_leg_first_date(date))
  self
}

///|
pub fn MakeCapFloor::with_next_to_last_date(
  self : Self,
  date : @time.Date,
) -> Self {
  ignore(self.swap_builder.with_floating_leg_next_to_last_date(date))
  self
}

///|
pub fn MakeCapFloor::with_day_count(
  self : Self,
  day_counter : @time.DayCounter,
) -> Self {
  ignore(self.swap_builder.with_floating_leg_day_count(day_counter))
  self
}

///|
/// Keeps only the final coupon when enabled.
pub fn MakeCapFloor::as_optionlet(self : Self, flag~ : Bool = true) -> Self {
  self.as_optionlet = flag
  self
}

///|
pub fn MakeCapFloor::with_pricing_engine(
  self : Self,
  engine : &@capfloor.CapFloorEngine?,
) -> Self {
  self.engine = engine
  self
}

///|
pub fn MakeCapFloor::build(self : Self) -> CapFloor raise @base.QlError {
  let swap = @base.ql_wrap(() => self.swap_builder.build())
  let mut leg = @swapbase.FixedVsFloatingSwap::floating_leg(swap)
  if self.first_caplet_excluded && !leg.is_empty() {
    ignore(leg.remove(0))
  }
  if self.as_optionlet && leg.length() > 1 {
    leg = [leg[leg.length() - 1]]
  }
  let strike = if @base.is_null(self.strike) {
    // K0053 maps the dynamic casts in makecapfloor.cpp:76-91 to a trait method.
    let discount_curve = self.engine.bind(engine => {
      @capfloor.CapFloorEngine::atm_discount_curve(engine)
    })
    guard discount_curve is Some(handle) else {
      @base.ql_fail(
        "cannot calculate ATM without a BlackCapFloorEngine or BachelierCapFloorEngine",
      )
    }
    let curve = handle.get()
    @core.CashFlows::atmRate(
      leg,
      curve,
      include_settlement_date_flows=Some(false),
      settlement_date=@curvebase.TermStructure::reference_date(curve),
    )
  } else {
    self.strike
  }
  let cap_floor = CapFloor::with_strikes(self.type_, leg, [strike])
  if self.engine is Some(engine) {
    cap_floor.set_pricing_engine(engine)
  }
  cap_floor
}
