// Ported from QuantLib v1.44 ql/models/shortrate/calibrationhelpers/swaptionhelper.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/calibrationhelpers/swaptionhelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers

///|
/// Calibration helper for interest-rate swaptions.
pub struct SwaptionHelper {
  priv helper_base : @models.BlackCalibrationHelperBase
  priv exercise_date_ : @time.Date?
  priv end_date_ : @time.Date?
  priv maturity_ : @time.Period
  priv length_ : @time.Period
  priv fixed_leg_tenor_ : @time.Period
  priv index_ : @indexes.IborIndex
  priv term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  priv fixed_leg_day_counter_ : @time.DayCounter
  priv floating_leg_day_counter_ : @time.DayCounter
  priv strike_ : Double
  priv nominal_ : Double
  priv settlement_days_ : Int32
  priv averaging_method_ : @core.RateAveraging
  priv mut swap_ : &@swapbase.FixedVsFloatingSwap?
  priv mut swaption_ : @rates_options.Swaption?
}

///|
fn SwaptionHelper::create(
  maturity : @time.Period,
  length : @time.Period,
  exercise_date : @time.Date?,
  end_date : @time.Date?,
  volatility : @observe.Handle[&@quotes.Quote],
  index : @indexes.IborIndex,
  fixed_leg_tenor : @time.Period,
  fixed_leg_day_counter : @time.DayCounter,
  floating_leg_day_counter : @time.DayCounter,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  error_type : @models.CalibrationErrorType,
  strike : Double,
  nominal : Double,
  volatility_type : @volatility.VolatilityType,
  shift : Double,
  settlement_days : Int32,
  averaging_method : @core.RateAveraging,
) -> SwaptionHelper raise @base.QlError {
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
    exercise_date_: exercise_date.filter(date => !@base.is_null(date)),
    end_date_: end_date.filter(date => !@base.is_null(date)),
    maturity_: maturity.copy(),
    length_: length.copy(),
    fixed_leg_tenor_: fixed_leg_tenor.copy(),
    index_: index,
    term_structure_: term_structure,
    fixed_leg_day_counter_: fixed_leg_day_counter,
    floating_leg_day_counter_: floating_leg_day_counter,
    strike_: strike,
    nominal_: nominal,
    settlement_days_: settlement_days,
    averaging_method_: averaging_method,
    swap_: None,
    swaption_: None,
  }
}

///|
/// Constructs a helper from option maturity and swap length.
pub fn SwaptionHelper::new(
  maturity : @time.Period,
  length : @time.Period,
  volatility : @observe.Handle[&@quotes.Quote],
  index : @indexes.IborIndex,
  fixed_leg_tenor : @time.Period,
  fixed_leg_day_counter : @time.DayCounter,
  floating_leg_day_counter : @time.DayCounter,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  error_type~ : @models.CalibrationErrorType = @models.RelativePriceError,
  strike~ : Double = @base.null(),
  nominal~ : Double = 1.0,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
  settlement_days~ : Int32 = @base.null(),
  averaging_method~ : @core.RateAveraging = @core.Compound,
) -> SwaptionHelper raise @base.QlError {
  SwaptionHelper::create(
    maturity,
    length,
    None,
    None,
    volatility,
    index,
    fixed_leg_tenor,
    fixed_leg_day_counter,
    floating_leg_day_counter,
    term_structure,
    error_type,
    strike,
    nominal,
    volatility_type,
    shift,
    settlement_days,
    averaging_method,
  )
}

///|
/// Constructs a helper from an explicit exercise date and swap length.
pub fn SwaptionHelper::with_exercise_date(
  exercise_date : @time.Date,
  length : @time.Period,
  volatility : @observe.Handle[&@quotes.Quote],
  index : @indexes.IborIndex,
  fixed_leg_tenor : @time.Period,
  fixed_leg_day_counter : @time.DayCounter,
  floating_leg_day_counter : @time.DayCounter,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  error_type~ : @models.CalibrationErrorType = @models.RelativePriceError,
  strike~ : Double = @base.null(),
  nominal~ : Double = 1.0,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
  settlement_days~ : Int32 = @base.null(),
  averaging_method~ : @core.RateAveraging = @core.Compound,
) -> SwaptionHelper raise @base.QlError {
  SwaptionHelper::create(
    @time.Period::new(0, @time.Days),
    length,
    Some(exercise_date),
    None,
    volatility,
    index,
    fixed_leg_tenor,
    fixed_leg_day_counter,
    floating_leg_day_counter,
    term_structure,
    error_type,
    strike,
    nominal,
    volatility_type,
    shift,
    settlement_days,
    averaging_method,
  )
}

///|
/// Constructs a helper from explicit exercise and underlying end dates.
pub fn SwaptionHelper::with_dates(
  exercise_date : @time.Date,
  end_date : @time.Date,
  volatility : @observe.Handle[&@quotes.Quote],
  index : @indexes.IborIndex,
  fixed_leg_tenor : @time.Period,
  fixed_leg_day_counter : @time.DayCounter,
  floating_leg_day_counter : @time.DayCounter,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  error_type~ : @models.CalibrationErrorType = @models.RelativePriceError,
  strike~ : Double = @base.null(),
  nominal~ : Double = 1.0,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
  settlement_days~ : Int32 = @base.null(),
  averaging_method~ : @core.RateAveraging = @core.Compound,
) -> SwaptionHelper raise @base.QlError {
  SwaptionHelper::create(
    @time.Period::new(0, @time.Days),
    @time.Period::new(0, @time.Days),
    Some(exercise_date),
    Some(end_date),
    volatility,
    index,
    fixed_leg_tenor,
    fixed_leg_day_counter,
    floating_leg_day_counter,
    term_structure,
    error_type,
    strike,
    nominal,
    volatility_type,
    shift,
    settlement_days,
    averaging_method,
  )
}

///|
pub fn SwaptionHelper::swaption(
  self : SwaptionHelper,
) -> @rates_options.Swaption raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  match self.swaption_ {
    Some(swaption) => swaption
    None => @base.ql_fail("swaption not initialized")
  }
}

///|
pub fn SwaptionHelper::underlying(
  self : SwaptionHelper,
) -> &@swapbase.FixedVsFloatingSwap raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  match self.swap_ {
    Some(swap) => swap
    None => @base.ql_fail("underlying swap not initialized")
  }
}

///|
pub fn SwaptionHelper::add_times_to(
  self : SwaptionHelper,
  times : Array[Double],
) -> Unit raise @base.QlError {
  let swaption = self.swaption()
  let arguments = @rates_options.SwaptionArguments::new()
  @rates_options.Swaption::setupArguments(swaption, arguments)
  let term_structure = self.term_structure_.get()
  let discretized = @swaption_basic.DiscretizedSwaption::new(
    arguments,
    @curvebase.TermStructure::reference_date(term_structure),
    @curvebase.TermStructure::day_counter(term_structure),
  )
  for time in @lattice.DiscretizedAsset::mandatory_times(discretized) {
    times.push(time)
  }
}

///|
pub fn SwaptionHelper::model_value(
  self : SwaptionHelper,
) -> Double raise @base.QlError {
  let swaption = self.swaption()
  guard self.bind_model_engine(swaption) else {
    @base.ql_fail("pricing engine type not supported for swaptions")
  }
  @base.ql_wrap(fn() raise { @valuation.Instrument::npv(swaption) })
}

///|
pub fn SwaptionHelper::black_price(
  self : SwaptionHelper,
  sigma : Double,
) -> Double raise @base.QlError {
  let swaption = self.swaption()
  let volatility = @quotes.make_quote_handle(sigma)
  let engine : &@rates_options.SwaptionEngine = match
    self.helper_base.volatility_kind() {
    @volatility.ShiftedLognormal => {
      let black : &@rates_options.SwaptionEngine = @swaption_basic.BlackSwaptionEngine::with_quote(
        self.term_structure_,
        volatility,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
        displacement=self.helper_base.shift(),
      )
      black
    }
    @volatility.Normal => {
      let bachelier : &@rates_options.SwaptionEngine = @swaption_basic.BachelierSwaptionEngine::with_quote(
        self.term_structure_,
        volatility,
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      )
      bachelier
    }
  }
  @rates_options.Swaption::set_pricing_engine(swaption, engine)
  let value = @base.ql_wrap(fn() raise { @valuation.Instrument::npv(swaption) })
  ignore(self.bind_model_engine(swaption))
  value
}

///|
fn SwaptionHelper::bind_model_engine(
  self : SwaptionHelper,
  swaption : @rates_options.Swaption,
) -> Bool raise @base.QlError {
  let model_engine = self.helper_base.pricing_engine()
  if model_engine is Some(engine) &&
    @rates_options.as_swaption_engine(engine) is Some(typed_engine) {
    swaption.set_pricing_engine(typed_engine)
    return true
  }
  @valuation.Instrument::set_pricing_engine(swaption, None)
  model_engine is None
}

///|
fn SwaptionHelper::make_swap(
  self : SwaptionHelper,
  fixed_schedule : @schedules.Schedule,
  float_schedule : @schedules.Schedule,
  exercise_rate : Double,
  swap_type : @swapbase.SwapType,
) -> &@swapbase.FixedVsFloatingSwap raise @base.QlError {
  match @indexes.OvernightIndex::from_ibor_index(self.index_) {
    Some(on_index) => {
      let swap : &@swapbase.FixedVsFloatingSwap = @coupons.OvernightIndexedSwap::new(
        swap_type,
        self.nominal_,
        fixed_schedule,
        exercise_rate,
        self.fixed_leg_day_counter_,
        on_index,
        overnight_schedule=float_schedule,
        spread=0.0,
        payment_lag=0,
        payment_adjustment=@time.Following,
        telescopic_value_dates=true,
        averaging_method=self.averaging_method_,
      )
      swap
    }
    None => {
      let swap : &@swapbase.FixedVsFloatingSwap = @coupons.VanillaSwap::new(
        swap_type,
        self.nominal_,
        fixed_schedule,
        exercise_rate,
        self.fixed_leg_day_counter_,
        float_schedule,
        self.index_,
        0.0,
        self.floating_leg_day_counter_,
      )
      swap
    }
  }
}

///|
fn SwaptionHelper::rebuild(self : SwaptionHelper) -> Unit raise @base.QlError {
  let calendar = @indexes.InterestRateIndex::fixing_calendar(self.index_)
  let curve = self.term_structure_.get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let exercise_date = match self.exercise_date_ {
    Some(date) => date
    None =>
      calendar.advance_period(
        reference_date,
        self.maturity_,
        convention=@indexes.IborIndex::business_day_convention(self.index_),
      )
  }
  let start_date = if self.settlement_days_ == @base.null() {
    @indexes.IborIndex::value_date(self.index_, calendar.adjust(exercise_date))
  } else {
    calendar.advance(
      exercise_date,
      @indexes.InterestRateIndex::fixing_days(self.index_),
      @time.Days,
      convention=@indexes.IborIndex::business_day_convention(self.index_),
    )
  }
  let end_date = match self.end_date_ {
    Some(date) => date
    None =>
      calendar.advance_period(
        start_date,
        self.length_,
        convention=@indexes.IborIndex::business_day_convention(self.index_),
      )
  }
  let convention = @indexes.IborIndex::business_day_convention(self.index_)
  let fixed_schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    self.fixed_leg_tenor_,
    calendar,
    convention,
    convention,
    @time.Forward,
    false,
  )
  let float_schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    @indexes.InterestRateIndex::tenor(self.index_),
    calendar,
    convention,
    convention,
    @time.Forward,
    false,
  )
  let swap_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=self.term_structure_,
    include_settlement_date_flows=false,
  )
  let exercise = @valuation.EuropeanExercise::new(exercise_date)
  let mut swap_type = @swapbase.Receiver
  let temporary = self.make_swap(fixed_schedule, float_schedule, 0.0, swap_type)
  @swapbase.set_swap_pricing_engine(temporary, swap_engine)
  let forward = @base.ql_wrap(fn() raise {
    @swapbase.FixedVsFloatingSwap::fair_rate(temporary)
  })
  let exercise_rate = if @base.is_null(self.strike_) {
    forward
  } else {
    swap_type = if self.strike_ <= forward {
      @swapbase.Receiver
    } else {
      @swapbase.Payer
    }
    self.strike_
  }
  let swap = self.make_swap(
    fixed_schedule, float_schedule, exercise_rate, swap_type,
  )
  @swapbase.set_swap_pricing_engine(swap, swap_engine)
  self.swap_ = Some(swap)
  self.swaption_ = Some(@rates_options.Swaption::new(swap, exercise))
  let quote = self.helper_base.volatility_handle().get()
  self.helper_base.set_market_value(self.black_price(quote.value()))
}

///|
pub impl @models.CalibrationHelper for SwaptionHelper with fn calibration_error(
  self,
) raise {
  @models.BlackCalibrationHelper::calibration_error(self)
}

///|
pub impl @observe.Observable for SwaptionHelper with fn node(self) {
  self.helper_base.lazy_base().node()
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionHelper with fn base(self) {
  self.helper_base.lazy_base()
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionHelper with fn perform_calculations(
  self,
) raise {
  self.rebuild()
}

///|
pub impl @models.BlackCalibrationHelper for SwaptionHelper with fn black_helper_base(
  self,
) {
  self.helper_base
}

///|
pub impl @models.BlackCalibrationHelper for SwaptionHelper with fn perform_calculations(
  self,
) raise {
  self.rebuild()
}

///|
pub impl @models.BlackCalibrationHelper for SwaptionHelper with fn model_value(
  self,
) raise {
  SwaptionHelper::model_value(self)
}

///|
pub impl @models.BlackCalibrationHelper for SwaptionHelper with fn add_times_to(
  self,
  times,
) raise {
  SwaptionHelper::add_times_to(self, times)
}

///|
pub impl @models.BlackCalibrationHelper for SwaptionHelper with fn black_price(
  self,
  sigma,
) raise {
  SwaptionHelper::black_price(self, sigma)
}
