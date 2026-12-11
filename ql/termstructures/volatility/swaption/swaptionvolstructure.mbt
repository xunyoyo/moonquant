// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2015 Peter Caspers

///|
/// State shared by concrete swaption volatility structures.
pub struct SwaptionVolatilityStructureBase {
  volatility_base_ : @volatility.VolatilityTermStructureBase
}

///|
pub fn SwaptionVolatilityStructureBase::new(
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> SwaptionVolatilityStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::new(
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
pub fn SwaptionVolatilityStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> SwaptionVolatilityStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
pub fn SwaptionVolatilityStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> SwaptionVolatilityStructureBase raise @base.QlError {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
pub fn SwaptionVolatilityStructureBase::volatility_base(
  self : SwaptionVolatilityStructureBase,
) -> @volatility.VolatilityTermStructureBase {
  self.volatility_base_
}

///|
/// The abstract interface for swaption volatility structures.
pub(open) trait SwaptionVolatilityStructure: @volatility.VolatilityTermStructure {
  fn swaption_base(Self) -> SwaptionVolatilityStructureBase
  fn as_swaption_volatility_discrete(Self) -> &SwaptionVolatilityDiscrete? = _
  fn max_swap_tenor_parts(Self) -> (Int32, @time.TimeUnit)
  fn max_swap_tenor(Self) -> @time.Period = _
  fn volatility_impl(Self, Double, Double, Double) -> Double raise @base.QlError
  fn smile_section_impl(Self, Double, Double) -> &@volatility.SmileSection raise @base.QlError
  fn volatility_impl_date_tenor(Self, @time.Date, @time.Period, Double) -> Double raise @base.QlError = _
  fn shift_impl_date_tenor(Self, @time.Date, @time.Period) -> Double raise @base.QlError = _
  fn smile_section_impl_date_tenor(Self, @time.Date, @time.Period) -> &@volatility.SmileSection raise @base.QlError = _
  fn volatility_type(Self) -> @volatility.VolatilityType = _
  fn shift_impl(Self, Double, Double) -> Double raise @base.QlError = _
  fn max_swap_length(Self) -> Double raise @base.QlError = _
  fn swap_length_tenor(Self, @time.Period) -> Double raise @base.QlError = _
  fn swap_length_dates(Self, @time.Date, @time.Date) -> Double raise @base.QlError = _
  fn check_swap_tenor(Self, @time.Period, Bool) -> Unit raise @base.QlError = _
  fn check_swap_length(Self, Double, Bool) -> Unit raise @base.QlError = _
  fn volatility_date_tenor(
    Self,
    @time.Date,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_date_length(
    Self,
    @time.Date,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_period_tenor(
    Self,
    @time.Period,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_period_length(
    Self,
    @time.Period,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_time_tenor(
    Self,
    Double,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_time_length(Self, Double, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_variance_time_length(
    Self,
    Double,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_date_tenor(
    Self,
    @time.Date,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_date_length(
    Self,
    @time.Date,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_time_tenor(
    Self,
    Double,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_period_tenor(
    Self,
    @time.Period,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn black_variance_period_length(
    Self,
    @time.Period,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn shift_time_length(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn shift_date_tenor(Self, @time.Date, @time.Period, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn shift_date_length(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn shift_time_tenor(Self, Double, @time.Period, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn shift_period_tenor(Self, @time.Period, @time.Period, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn shift_period_length(Self, @time.Period, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn smile_section_time_length(Self, Double, Double, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_date_tenor(
    Self,
    @time.Date,
    @time.Period,
    extrapolate? : Bool,
  ) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_date_length(Self, @time.Date, Double, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_time_tenor(Self, Double, @time.Period, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_period_tenor(
    Self,
    @time.Period,
    @time.Period,
    extrapolate? : Bool,
  ) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_period_length(
    Self,
    @time.Period,
    Double,
    extrapolate? : Bool,
  ) -> &@volatility.SmileSection raise @base.QlError = _
}

///|
impl SwaptionVolatilityStructure with fn as_swaption_volatility_discrete(_self) {
  None
}

///|
impl SwaptionVolatilityStructure with fn volatility_type(_self) {
  @volatility.ShiftedLognormal
}

///|
impl SwaptionVolatilityStructure with fn max_swap_tenor(self) {
  let (length, units) = self.max_swap_tenor_parts()
  @time.Period::new(length, units)
}

///|
impl SwaptionVolatilityStructure with fn max_swap_length(self) raise @base.QlError {
  self.swap_length_tenor(self.max_swap_tenor())
}

///|
impl SwaptionVolatilityStructure with fn swap_length_tenor(_self, tenor) raise @base.QlError {
  @base.ql_require(tenor.length() > 0, "non-positive swap tenor given")
  match tenor.units() {
    @time.Months => tenor.length().to_double() / 12.0
    @time.Years => tenor.length().to_double()
    _ => @base.ql_fail("invalid time unit for swap length")
  }
}

///|
impl SwaptionVolatilityStructure with fn swap_length_dates(_self, start, end) raise @base.QlError {
  @base.ql_require(end > start, "swap end date must be greater than start date")
  let months = @time.days_between(start, end) / 365.25 * 12.0
  @ql_math.closest_rounding(0).round(months) / 12.0
}

///|
impl SwaptionVolatilityStructure with fn check_swap_tenor(
  self,
  tenor,
  extrapolate,
) raise @base.QlError {
  @base.ql_require(tenor.length() > 0, "non-positive swap tenor given")
  @base.ql_require(
    extrapolate ||
    self.allows_extrapolation() ||
    tenor.less_equal(self.max_swap_tenor()),
    "swap tenor is past max tenor",
  )
}

///|
impl SwaptionVolatilityStructure with fn check_swap_length(
  self,
  length,
  extrapolate,
) raise @base.QlError {
  @base.ql_require(length > 0.0, "non-positive swap length given")
  @base.ql_require(
    extrapolate ||
    self.allows_extrapolation() ||
    length <= self.max_swap_length(),
    "swap tenor is past max tenor",
  )
}

///|
impl SwaptionVolatilityStructure with fn volatility_date_tenor(
  self,
  option_date,
  tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_tenor(tenor, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, option_date, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .check_strike(self, strike, extrapolate.unwrap_or(false))
  self.volatility_impl_date_tenor(option_date, tenor, strike)
}

///|
impl SwaptionVolatilityStructure with fn volatility_impl_date_tenor(
  self,
  option_date,
  swap_tenor,
  strike,
) raise @base.QlError {
  self.volatility_impl(
    self.time_from_reference(option_date),
    self.swap_length_tenor(swap_tenor),
    strike,
  )
}

///|
impl SwaptionVolatilityStructure with fn shift_impl_date_tenor(
  self,
  option_date,
  swap_tenor,
) raise @base.QlError {
  self.shift_impl(
    self.time_from_reference(option_date),
    self.swap_length_tenor(swap_tenor),
  )
}

///|
impl SwaptionVolatilityStructure with fn smile_section_impl_date_tenor(
  self,
  option_date,
  swap_tenor,
) raise @base.QlError {
  self.smile_section_impl(
    self.time_from_reference(option_date),
    self.swap_length_tenor(swap_tenor),
  )
}

///|
impl SwaptionVolatilityStructure with fn volatility_period_tenor(
  self,
  option_tenor,
  swap_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.volatility_date_tenor(option_date, swap_tenor, strike, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn volatility_period_length(
  self,
  option_tenor,
  swap_length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.volatility_date_length(option_date, swap_length, strike, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn volatility_time_length(
  self,
  option_time,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, option_time, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .check_strike(self, strike, extrapolate.unwrap_or(false))
  self.volatility_impl(option_time, length, strike)
}

///|
impl SwaptionVolatilityStructure with fn volatility_date_length(
  self,
  option_date,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, option_date, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .check_strike(self, strike, extrapolate.unwrap_or(false))
  self.volatility_impl(self.time_from_reference(option_date), length, strike)
}

///|
impl SwaptionVolatilityStructure with fn volatility_time_tenor(
  self,
  option_time,
  tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_tenor(tenor, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, option_time, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .check_strike(self, strike, extrapolate.unwrap_or(false))
  self.volatility_impl(option_time, self.swap_length_tenor(tenor), strike)
}

///|
impl SwaptionVolatilityStructure with fn black_variance_time_length(
  self,
  option_time,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let volatility = self.volatility_time_length(
    option_time,
    length,
    strike,
    extrapolate?,
  )
  volatility * volatility * option_time
}

///|
impl SwaptionVolatilityStructure with fn black_variance_date_tenor(
  self,
  date,
  tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let vol = self.volatility_date_tenor(date, tenor, strike, extrapolate?)
  vol * vol * self.time_from_reference(date)
}

///|
impl SwaptionVolatilityStructure with fn black_variance_date_length(
  self,
  date,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let vol = self.volatility_date_length(date, length, strike, extrapolate?)
  vol * vol * self.time_from_reference(date)
}

///|
impl SwaptionVolatilityStructure with fn black_variance_time_tenor(
  self,
  time,
  tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let vol = self.volatility_time_tenor(time, tenor, strike, extrapolate?)
  vol * vol * time
}

///|
impl SwaptionVolatilityStructure with fn black_variance_period_tenor(
  self,
  option_tenor,
  swap_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.black_variance_date_tenor(date, swap_tenor, strike, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn black_variance_period_length(
  self,
  option_tenor,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.black_variance_date_length(date, length, strike, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn shift_date_tenor(
  self,
  date,
  tenor,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_tenor(tenor, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, date, extrapolate.unwrap_or(false))
  self.shift_impl_date_tenor(date, tenor)
}

///|
impl SwaptionVolatilityStructure with fn shift_date_length(
  self,
  date,
  length,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, date, extrapolate.unwrap_or(false))
  self.shift_impl(self.time_from_reference(date), length)
}

///|
impl SwaptionVolatilityStructure with fn shift_time_tenor(
  self,
  time,
  tenor,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_tenor(tenor, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, time, extrapolate.unwrap_or(false))
  self.shift_impl(time, self.swap_length_tenor(tenor))
}

///|
impl SwaptionVolatilityStructure with fn shift_period_tenor(
  self,
  option_tenor,
  swap_tenor,
  extrapolate?,
) raise @base.QlError {
  let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.shift_date_tenor(date, swap_tenor, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn shift_period_length(
  self,
  option_tenor,
  length,
  extrapolate?,
) raise @base.QlError {
  let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.shift_date_length(date, length, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn smile_section_date_tenor(
  self,
  date,
  tenor,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_tenor(tenor, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, date, extrapolate.unwrap_or(false))
  self.smile_section_impl_date_tenor(date, tenor)
}

///|
impl SwaptionVolatilityStructure with fn smile_section_date_length(
  self,
  date,
  length,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, date, extrapolate.unwrap_or(false))
  self.smile_section_time_length(self.time_from_reference(date), length)
}

///|
impl SwaptionVolatilityStructure with fn smile_section_time_tenor(
  self,
  time,
  tenor,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_tenor(tenor, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, time, extrapolate.unwrap_or(false))
  self.smile_section_time_length(time, self.swap_length_tenor(tenor))
}

///|
impl SwaptionVolatilityStructure with fn smile_section_period_tenor(
  self,
  option_tenor,
  swap_tenor,
  extrapolate?,
) raise @base.QlError {
  let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.smile_section_date_tenor(date, swap_tenor, extrapolate?)
}

///|
impl SwaptionVolatilityStructure with fn smile_section_period_length(
  self,
  option_tenor,
  length,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_date(self, date, extrapolate.unwrap_or(false))
  self.smile_section_date_length(date, length)
}

///|
impl SwaptionVolatilityStructure with fn shift_impl(self, _option_time, _length) raise @base.QlError {
  @base.ql_require(
    self.volatility_type() == @volatility.ShiftedLognormal,
    "shift parameter only makes sense for lognormal volatilities",
  )
  0.0
}

///|
impl SwaptionVolatilityStructure with fn shift_time_length(
  self,
  option_time,
  length,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, option_time, extrapolate.unwrap_or(false))
  self.shift_impl(option_time, length)
}

///|
impl SwaptionVolatilityStructure with fn smile_section_time_length(
  self,
  option_time,
  length,
  extrapolate?,
) raise @base.QlError {
  self.check_swap_length(length, extrapolate.unwrap_or(false))
  self
  .swaption_base()
  .volatility_base()
  .term_structure()
  .check_range_time(self, option_time, extrapolate.unwrap_or(false))
  self.smile_section_impl(option_time, length)
}
