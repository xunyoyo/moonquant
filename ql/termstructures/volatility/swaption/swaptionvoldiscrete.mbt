// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvoldiscrete.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvoldiscrete.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud

///|
/// Discrete grid state used by concrete swaption volatility surfaces.
pub struct SwaptionVolatilityDiscreteBase {
  priv mut base_ : SwaptionVolatilityStructureBase
  priv n_option_tenors_ : Int32
  priv option_tenors_ : Array[@time.Period]
  priv option_dates_ : Array[@time.Date]
  priv option_times_ : Array[Double]
  priv mut option_interpolator_ : @interpolations.Interpolation
  priv option_dates_as_real_ : Array[Double]
  priv option_interpolator_times_ : Array[Double]
  priv option_interpolator_dates_as_real_ : Array[Double]
  priv n_swap_tenors_ : Int32
  priv swap_tenors_ : Array[@time.Period]
  priv swap_lengths_ : Array[Double]
  priv mut cached_reference_date_ : @time.Date
  priv mut reference_date_ : @time.Date
  priv lazy_ : @observe.LazyObject[Unit]
}

///|
/// Shared interface for concrete discrete swaption volatility structures.
pub(open) trait SwaptionVolatilityDiscrete: SwaptionVolatilityStructure + @observe.LazyObjectBehavior {
  fn discrete_base(Self) -> SwaptionVolatilityDiscreteBase
  /// Implement LazyObjectBehavior::perform_calculations by refreshing this grid
  /// and the concrete surface's own calculation state. See K0055.
  fn refresh_grid(Self) -> Unit raise @base.QlError
  fn option_tenors(Self) -> Array[@time.Period]
  fn option_dates(Self) -> Array[@time.Date]
  fn option_times(Self) -> Array[Double]
  fn swap_tenors(Self) -> Array[@time.Period]
  fn swap_lengths(Self) -> Array[Double]
  fn option_date_from_time(Self, Double) -> @time.Date raise @base.QlError
}

///|
pub fn SwaptionVolatilityDiscreteBase::swaption_base(
  self : SwaptionVolatilityDiscreteBase,
) -> SwaptionVolatilityStructureBase {
  self.base_
}

///|
fn SwaptionVolatilityDiscreteBase::create(
  base : SwaptionVolatilityStructureBase,
  reference_date : @time.Date,
  option_tenors : Array[@time.Period],
  option_dates : Array[@time.Date],
  swap_tenors : Array[@time.Period],
) -> SwaptionVolatilityDiscreteBase raise @base.QlError {
  let n = option_tenors.length()
  let m = swap_tenors.length()
  @base.ql_require(n > 0 && m > 0, "empty option or swap tenor grid")
  let result = {
    base_: base,
    n_option_tenors_: n,
    option_tenors_: option_tenors.map(fn(p) { p.copy() }),
    option_dates_: if option_dates.length() == 0 {
      Array::make(n, reference_date)
    } else {
      option_dates.copy()
    },
    option_times_: Array::make(n, 0.0),
    option_interpolator_: @interpolations.Interpolation::new(),
    option_dates_as_real_: Array::make(n, 0.0),
    option_interpolator_times_: Array::make(n + 1, 0.0),
    option_interpolator_dates_as_real_: Array::make(n + 1, 0.0),
    n_swap_tenors_: m,
    swap_tenors_: swap_tenors.map(fn(p) { p.copy() }),
    swap_lengths_: Array::make(m, 0.0),
    cached_reference_date_: reference_date,
    reference_date_: reference_date,
    lazy_: @observe.LazyObject::new(fn() { () }),
  }
  let lazy_node = @observe.Observable::node(result.lazy_)
  lazy_node.register_with(result.base_.volatility_base().term_structure().node)
  if result.base_.volatility_base().term_structure().moving {
    lazy_node.register_with(@observe.Settings::node())
  }
  if option_dates.length() == 0 {
    result.check_option_tenors()
    result.initialize_option_dates_and_times()
  } else {
    result.check_option_dates(reference_date)
    result.initialize_option_times()
  }
  result.check_swap_tenors()
  result.initialize_swap_lengths()
  result.option_interpolator_ = @interpolations.LinearInterpolation::new(
    result.option_interpolator_times_,
    result.option_interpolator_dates_as_real_,
  )
  result.option_interpolator_.enable_extrapolation()
  result.cached_reference_date_ = reference_date
  result
}

///|
pub fn SwaptionVolatilityDiscreteBase::with_settlement_days(
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
) -> SwaptionVolatilityDiscreteBase raise @base.QlError {
  SwaptionVolatilityDiscreteBase::create(
    SwaptionVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    calendar.advance(
      match @observe.Settings::current().evaluation_date() {
        Some(date) => date
        None => @base.ql_fail("evaluation date not set")
      },
      settlement_days,
      @time.Days,
    ),
    option_tenors,
    [],
    swap_tenors,
  )
}

///|
pub fn SwaptionVolatilityDiscreteBase::with_reference_date(
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
) -> SwaptionVolatilityDiscreteBase raise @base.QlError {
  SwaptionVolatilityDiscreteBase::create(
    SwaptionVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    reference_date,
    option_tenors,
    [],
    swap_tenors,
  )
}

///|
pub fn SwaptionVolatilityDiscreteBase::with_option_dates(
  option_dates : Array[@time.Date],
  swap_tenors : Array[@time.Period],
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
) -> SwaptionVolatilityDiscreteBase raise @base.QlError {
  SwaptionVolatilityDiscreteBase::create(
    SwaptionVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    reference_date,
    Array::make(option_dates.length(), @time.Period::new(0, @time.Days)),
    option_dates,
    swap_tenors,
  )
}

///|
pub fn SwaptionVolatilityDiscreteBase::option_tenors(
  self : SwaptionVolatilityDiscreteBase,
) -> Array[@time.Period] {
  self.option_tenors_.map(fn(p) { p.copy() })
}

///|
pub fn SwaptionVolatilityDiscreteBase::option_dates(
  self : SwaptionVolatilityDiscreteBase,
) -> Array[@time.Date] {
  self.option_dates_.copy()
}

///|
pub fn SwaptionVolatilityDiscreteBase::option_times(
  self : SwaptionVolatilityDiscreteBase,
) -> Array[Double] {
  self.option_times_.copy()
}

///|
pub fn SwaptionVolatilityDiscreteBase::swap_tenors(
  self : SwaptionVolatilityDiscreteBase,
) -> Array[@time.Period] {
  self.swap_tenors_.map(fn(p) { p.copy() })
}

///|
pub fn SwaptionVolatilityDiscreteBase::swap_lengths(
  self : SwaptionVolatilityDiscreteBase,
) -> Array[Double] {
  self.swap_lengths_.copy()
}

///|
pub fn SwaptionVolatilityDiscreteBase::option_date_from_time(
  self : SwaptionVolatilityDiscreteBase,
  option_time : Double,
) -> @time.Date raise @base.QlError {
  @time.Date::from_serial(self.option_interpolator_.call(option_time).to_int())
}

///|
fn SwaptionVolatilityDiscreteBase::check_option_tenors(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.option_tenors_[0].length() > 0,
    "first option tenor must be positive",
  )
  @base.ql_require(
    self.swap_tenors_[0].length() > 0,
    "first swap tenor must be positive",
  )
  for i in 1..<self.n_option_tenors_ {
    @base.ql_require(
      self.option_tenors_[i].greater_than(self.option_tenors_[i - 1]),
      "non increasing option tenors",
    )
  }
  for i in 1..<self.n_swap_tenors_ {
    @base.ql_require(
      self.swap_tenors_[i].greater_than(self.swap_tenors_[i - 1]),
      "non increasing swap tenors",
    )
  }
}

///|
fn SwaptionVolatilityDiscreteBase::check_option_dates(
  self : SwaptionVolatilityDiscreteBase,
  reference_date : @time.Date,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.option_dates_[0] > reference_date,
    "first option date must follow reference date",
  )
  for i in 1..<self.n_option_tenors_ {
    @base.ql_require(
      self.option_dates_[i] > self.option_dates_[i - 1],
      "non increasing option dates",
    )
  }
}

///|
fn SwaptionVolatilityDiscreteBase::initialize_option_dates_and_times(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit raise @base.QlError {
  let reference_date = self.reference_date_
  self.option_interpolator_dates_as_real_[0] = reference_date
    .serial_number()
    .to_double()
  for i in 0..<self.n_option_tenors_ {
    if self.option_tenors_[i].length() != 0 {
      self.option_dates_[i] = self.base_
        .volatility_base()
        .term_structure()
        .calendar()
        .advance_period(
          reference_date,
          self.option_tenors_[i],
          convention=@volatility.VolatilityTermStructureBase::business_day_convention(
            self.base_.volatility_base(),
          ),
        )
    }
    let serial = self.option_dates_[i].serial_number().to_double()
    self.option_dates_as_real_[i] = serial
    self.option_interpolator_dates_as_real_[i + 1] = serial
    let time = self.base_
      .volatility_base()
      .term_structure()
      .day_counter()
      .year_fraction(reference_date, self.option_dates_[i])
    self.option_times_[i] = time
    self.option_interpolator_times_[i + 1] = time
  }
}

///|
fn SwaptionVolatilityDiscreteBase::initialize_option_times(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit raise @base.QlError {
  self.option_interpolator_times_[0] = 0.0
  for i in 0..<self.n_option_tenors_ {
    let time = self.base_
      .volatility_base()
      .term_structure()
      .day_counter()
      .year_fraction(self.reference_date_, self.option_dates_[i])
    self.option_times_[i] = time
    self.option_interpolator_times_[i + 1] = time
  }
}

///|
fn SwaptionVolatilityDiscreteBase::check_swap_tenors(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.swap_tenors_[0].length() > 0,
    "first swap tenor must be positive",
  )
  for i in 1..<self.n_swap_tenors_ {
    @base.ql_require(
      self.swap_tenors_[i].greater_than(self.swap_tenors_[i - 1]),
      "non increasing swap tenors",
    )
  }
}

///|
fn SwaptionVolatilityDiscreteBase::initialize_swap_lengths(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit raise @base.QlError {
  for i in 0..<self.n_swap_tenors_ {
    let tenor = self.swap_tenors_[i]
    self.swap_lengths_[i] = match tenor.units() {
      @time.Months => tenor.length().to_double() / 12.0
      @time.Years => tenor.length().to_double()
      _ => @base.ql_fail("invalid time unit for swap length")
    }
  }
}

///|
pub fn SwaptionVolatilityDiscreteBase::refresh_grid(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit raise @base.QlError {
  let term = self.base_.volatility_base().term_structure()
  let reference_date = if term.moving {
    let evaluation_date = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @base.ql_fail("evaluation date not set")
    }
    term.calendar().advance(evaluation_date, term.settlement_days(), @time.Days)
  } else {
    self.reference_date_
  }
  if self.cached_reference_date_ != reference_date {
    self.reference_date_ = reference_date
    self.cached_reference_date_ = reference_date
    self.initialize_option_dates_and_times()
    self.initialize_swap_lengths()
    self.option_interpolator_.update()
  }
}

///|
pub fn SwaptionVolatilityDiscreteBase::update(
  self : SwaptionVolatilityDiscreteBase,
) -> Unit {
  self.lazy_.update()
  self.base_.volatility_base().term_structure().update()
  self.base_.volatility_base().term_structure().node.touch()
}

///|
pub impl @observe.Observable for SwaptionVolatilityDiscreteBase with fn node(
  self,
) {
  @observe.Observable::node(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionVolatilityDiscreteBase with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.lazy_)
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionVolatilityDiscreteBase with fn perform_calculations(
  self,
) raise {
  self.refresh_grid()
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionVolatilityDiscreteBase with fn update(
  self,
) {
  self.update()
}

///|
