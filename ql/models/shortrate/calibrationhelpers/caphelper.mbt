// Ported from QuantLib v1.44 ql/models/shortrate/calibrationhelpers/caphelper.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/calibrationhelpers/caphelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2007 StatPro Italia srl

///|
/// Calibration helper for an at-the-money cap.
pub struct CapHelper {
  priv helper_base : @models.BlackCalibrationHelperBase
  priv mut cap_ : @capfloor.Cap?
  priv length_ : @time.Period
  priv index_ : @indexes.IborIndex
  priv term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  priv fixed_leg_frequency_ : @time.Frequency
  priv fixed_leg_day_counter_ : @time.DayCounter
  priv include_first_swaplet_ : Bool
}

///|
pub fn CapHelper::new(
  length : @time.Period,
  volatility : @observe.Handle[&@quotes.Quote],
  index : @indexes.IborIndex,
  fixed_leg_frequency : @time.Frequency,
  fixed_leg_day_counter : @time.DayCounter,
  include_first_swaplet : Bool,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  error_type~ : @models.CalibrationErrorType = @models.RelativePriceError,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
) -> CapHelper raise @base.QlError {
  let helper_base = @models.BlackCalibrationHelperBase::new(
    volatility,
    calibration_error_type=error_type,
    volatility_type~,
    shift~,
  )
  let node = helper_base.lazy_base().node()
  node.register_with(@observe.Observable::node(index))
  node.register_with(@observe.Observable::node(term_structure))
  {
    helper_base,
    cap_: None,
    length_: length.copy(),
    index_: index,
    term_structure_: term_structure,
    fixed_leg_frequency_: fixed_leg_frequency,
    fixed_leg_day_counter_: fixed_leg_day_counter,
    include_first_swaplet_: include_first_swaplet,
  }
}

///|
pub fn CapHelper::add_times_to(
  self : CapHelper,
  times : Array[Double],
) -> Unit raise {
  @observe.LazyObjectBehavior::calculate(self)
  let cap = CapHelper::cap_helper_instrument(self)
  let arguments = @capfloor.CapFloorArguments::new()
  @capfloor.Cap::setupArguments(cap, arguments)
  let term_structure = self.term_structure_.get()
  let discretized = @capfloor_models.DiscretizedCapFloor::new(
    arguments,
    @curvebase.TermStructure::reference_date(term_structure),
    @curvebase.TermStructure::day_counter(term_structure),
  )
  for time in @lattice.DiscretizedAsset::mandatory_times(discretized) {
    times.push(time)
  }
}

///|
pub fn CapHelper::model_value(self : CapHelper) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let cap = CapHelper::cap_helper_instrument(self)
  @base.ql_require(self.bind_model_engine(cap), "wrong argument type")
  @valuation.Instrument::npv(cap)
}

///|
fn CapHelper::bind_model_engine(
  self : CapHelper,
  cap : @capfloor.Cap,
) -> Bool raise @base.QlError {
  let model_engine = self.helper_base.pricing_engine()
  if model_engine is Some(engine) &&
    @capfloor.as_cap_floor_engine(engine) is Some(typed_engine) {
    cap.set_pricing_engine(typed_engine)
    return true
  }
  @valuation.Instrument::set_pricing_engine(cap, None)
  model_engine is None
}

///|
pub fn CapHelper::black_price(self : CapHelper, sigma : Double) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let cap = CapHelper::cap_helper_instrument(self)
  let volatility = @quotes.make_quote_handle(sigma)
  let engine : &@capfloor.CapFloorEngine = match
    self.helper_base.volatility_kind() {
    @volatility.ShiftedLognormal => {
      let engine : &@capfloor.CapFloorEngine = @capfloor.BlackCapFloorEngine::with_quote(
        self.term_structure_,
        volatility,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
        displacement=self.helper_base.shift(),
      )
      engine
    }
    @volatility.Normal => {
      let engine : &@capfloor.CapFloorEngine = @capfloor.BachelierCapFloorEngine::with_quote(
        self.term_structure_,
        volatility,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      )
      engine
    }
  }
  @capfloor.Cap::set_pricing_engine(cap, engine)
  let value = @valuation.Instrument::npv(cap)
  // Only model valuation requires a compatible model engine.
  ignore(self.bind_model_engine(cap))
  value
}

///|
fn CapHelper::cap_helper_instrument(self : CapHelper) -> @capfloor.Cap raise {
  match self.cap_ {
    Some(cap) => cap
    None => @base.ql_fail("cap not initialized")
  }
}

///|
fn CapHelper::rebuild(self : CapHelper) -> Unit raise {
  let index_tenor = @indexes.InterestRateIndex::tenor(self.index_)
  let reference_date = @curvebase.TermStructure::reference_date(
    self.term_structure_.get(),
  )
  let start_date = if self.include_first_swaplet_ {
    reference_date
  } else {
    reference_date.add_period(index_tenor)
  }
  let maturity = reference_date.add_period(self.length_)
  let dummy_index = @indexes.IborIndex::new(
    "dummy",
    index_tenor,
    @indexes.InterestRateIndex::fixing_days(self.index_),
    @indexes.InterestRateIndex::currency(self.index_),
    @indexes.InterestRateIndex::fixing_calendar(self.index_),
    @indexes.IborIndex::business_day_convention(self.index_),
    @indexes.IborIndex::end_of_month(self.index_),
    @curvebase.TermStructure::day_counter(self.term_structure_.get()),
    forwarding=self.term_structure_,
  )
  let nominal = [1.0]
  let float_schedule = @schedules.Schedule::new(
    start_date,
    maturity,
    index_tenor,
    @indexes.InterestRateIndex::fixing_calendar(self.index_),
    @indexes.IborIndex::business_day_convention(self.index_),
    @indexes.IborIndex::business_day_convention(self.index_),
    @time.Forward,
    false,
  )
  let floating_leg = @coupons.IborLeg::new(float_schedule, dummy_index)
    .with_notionals(nominal)
    .with_payment_adjustment(
      @indexes.IborIndex::business_day_convention(self.index_),
    )
    .with_fixing_days(0)
    .build()
  let fixed_schedule = @schedules.Schedule::new(
    start_date,
    maturity,
    @time.Period::from_frequency(self.fixed_leg_frequency_),
    @indexes.InterestRateIndex::fixing_calendar(self.index_),
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Forward,
    false,
  )
  let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
    .with_notionals(nominal)
    .with_coupon_rates([0.04], self.fixed_leg_day_counter_)
    .with_payment_adjustment(
      @indexes.IborIndex::business_day_convention(self.index_),
    )
    .build()
  let swap = @swapbase.SwapBase::new(floating_leg, fixed_leg)
  let engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=self.term_structure_,
    include_settlement_date_flows=false,
  )
  @swapbase.set_swap_pricing_engine(swap, engine)
  let fair_rate = 0.04 -
    @valuation.Instrument::npv(swap) /
    (@swapbase.Swap::leg_bps(swap, 1) / 1.0e-4)
  self.cap_ = Some(@capfloor.Cap::new(floating_leg, [fair_rate]))
  let quote = self.helper_base.volatility_handle().get()
  self.helper_base.set_market_value(self.black_price(quote.value()))
}

///|
pub impl @models.CalibrationHelper for CapHelper with fn calibration_error(self) raise {
  @models.BlackCalibrationHelper::calibration_error(self)
}

///|
pub impl @observe.Observable for CapHelper with fn node(self) {
  self.helper_base.lazy_base().node()
}

///|
pub impl @observe.LazyObjectBehavior for CapHelper with fn base(self) {
  self.helper_base.lazy_base()
}

///|
pub impl @observe.LazyObjectBehavior for CapHelper with fn perform_calculations(
  self,
) raise {
  self.rebuild()
}

///|
pub impl @models.BlackCalibrationHelper for CapHelper with fn black_helper_base(
  self,
) {
  self.helper_base
}

///|
pub impl @models.BlackCalibrationHelper for CapHelper with fn perform_calculations(
  self,
) raise {
  self.rebuild()
}

///|
pub impl @models.BlackCalibrationHelper for CapHelper with fn model_value(self) raise {
  CapHelper::model_value(self)
}

///|
pub impl @models.BlackCalibrationHelper for CapHelper with fn add_times_to(
  self,
  times,
) raise {
  CapHelper::add_times_to(self, times)
}

///|
pub impl @models.BlackCalibrationHelper for CapHelper with fn black_price(
  self,
  sigma,
) raise {
  CapHelper::black_price(self, sigma)
}
