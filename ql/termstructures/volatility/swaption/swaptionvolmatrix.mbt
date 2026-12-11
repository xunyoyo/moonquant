// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolmatrix.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolmatrix.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2015 Peter Caspers

///|
/// Error conversion used at the SwaptionVolatilityStructure trait boundary.
/// Equivalent to @base.ql_wrap, K0057. Replace when @base.ql_wrap is available.
fn[T] wrap_ql(f : () -> T raise) -> T raise @base.QlError {
  f() catch {
    error =>
      match error {
        @base.QlError::Requirement(message) => {
          @base.ql_require(false, message)
          @base.ql_fail(message)
        }
        @base.QlError::Failure(message) => @base.ql_fail(message)
        @base.QlError::Postcondition(message) => {
          @base.ql_ensure(false, message)
          @base.ql_fail(message)
        }
        @base.QlError::Assertion(message) => {
          @base.ql_assert(false, message)
          @base.ql_fail(message)
        }
        _ => @base.ql_fail(error.to_string())
      }
  }
}

///|
/// At-the-money swaption volatility surface backed by a two-dimensional matrix.
pub struct SwaptionVolatilityMatrix {
  priv discrete_ : SwaptionVolatilityDiscreteBase
  priv vol_handles_ : Array[Array[@observe.Handle[&@quotes.Quote]]]
  priv shift_values_ : Array[Array[Double]]
  priv volatilities_ : @linear_algebra.Matrix
  priv shifts_ : @linear_algebra.Matrix
  priv interpolation_ : @interpolations.Interpolation2D
  priv interpolation_shifts_ : @interpolations.Interpolation2D
  priv volatility_type_ : @volatility.VolatilityType
}

///|
fn swaption_matrix_interpolation(
  discrete : SwaptionVolatilityDiscreteBase,
  values : @linear_algebra.Matrix,
  flat_extrapolation : Bool,
) -> @interpolations.Interpolation2D raise @base.QlError {
  // The interpolator observes the axes that the discrete grid updates in place.
  let bilinear = @interpolations.BilinearInterpolation::new(
    discrete.swap_lengths_,
    discrete.option_times_,
    values,
  )
  if flat_extrapolation {
    wrap_ql(fn() raise {
      @interpolations.FlatExtrapolator2D::new(bilinear).as_interpolation()
    })
  } else {
    bilinear
  }
}

///|
fn SwaptionVolatilityMatrix::from_base(
  discrete : SwaptionVolatilityDiscreteBase,
  vol_handles : Array[Array[@observe.Handle[&@quotes.Quote]]],
  shift_values : Array[Array[Double]],
  volatility_type : @volatility.VolatilityType,
  flat_extrapolation : Bool,
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let rows = vol_handles.length()
  let columns = vol_handles[0].length()
  let volatilities = @linear_algebra.Matrix::new(rows, columns)
  let shifts = @linear_algebra.Matrix::new(rows, columns)
  {
    discrete_: discrete,
    vol_handles_: vol_handles,
    shift_values_: shift_values,
    volatilities_: volatilities,
    shifts_: shifts,
    interpolation_: swaption_matrix_interpolation(
      discrete, volatilities, flat_extrapolation,
    ),
    interpolation_shifts_: swaption_matrix_interpolation(
      discrete, shifts, flat_extrapolation,
    ),
    volatility_type_: volatility_type,
  }
}

///|
fn SwaptionVolatilityMatrix::check_inputs(
  discrete : SwaptionVolatilityDiscreteBase,
  vol_rows : Int32,
  vol_columns : Int32,
  shift_rows : Int32,
  shift_columns : Int32,
) -> Unit raise @base.QlError {
  let option_count = discrete.n_option_tenors_
  let swap_count = discrete.n_swap_tenors_
  @base.ql_require(
    option_count == vol_rows,
    "mismatch between number of option dates (\{option_count}) and number of rows (\{vol_rows}) in the vol matrix",
  )
  @base.ql_require(
    swap_count == vol_columns,
    "mismatch between number of swap tenors (\{swap_count}) and number of columns (\{vol_columns}) in the vol matrix",
  )
  @base.ql_require(
    (shift_rows == 0 && shift_columns == 0) || shift_rows == option_count,
    "mismatch between number of option dates (\{option_count}) and number of rows (\{shift_rows}) in the shift matrix",
  )
  @base.ql_require(
    (shift_rows == 0 && shift_columns == 0) || shift_columns == swap_count,
    "mismatch between number of swap tenors (\{swap_count}) and number of columns (\{shift_columns}) in the shift matrix",
  )
}

///|
fn SwaptionVolatilityMatrix::with_fixed_market_data(
  discrete : SwaptionVolatilityDiscreteBase,
  volatilities : @linear_algebra.Matrix,
  shifts : @linear_algebra.Matrix,
  volatility_type : @volatility.VolatilityType,
  flat_extrapolation : Bool,
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let rows = volatilities.rows()
  let columns = volatilities.columns()
  SwaptionVolatilityMatrix::check_inputs(
    discrete,
    rows,
    columns,
    shifts.rows(),
    shifts.columns(),
  )
  let vol_handles = Array::makei(rows, i => {
    Array::makei(columns, j => @quotes.make_quote_handle(volatilities[(i, j)]))
  })
  let shift_values = Array::makei(shifts.rows(), i => {
    Array::makei(shifts.columns(), j => shifts[(i, j)])
  })
  SwaptionVolatilityMatrix::from_base(
    discrete, vol_handles, shift_values, volatility_type, flat_extrapolation,
  )
}

///|
fn SwaptionVolatilityMatrix::with_tenors_quote(
  discrete : SwaptionVolatilityDiscreteBase,
  vol_handles : Array[Array[@observe.Handle[&@quotes.Quote]]],
  shifts : Array[Array[Double]],
  volatility_type : @volatility.VolatilityType,
  flat_extrapolation : Bool,
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let columns = if vol_handles.is_empty() { 0 } else { vol_handles[0].length() }
  for row in vol_handles {
    @base.ql_require(row.length() == columns, "ragged volatility matrix")
  }
  let shift_rows = shifts.length()
  let shift_columns = if shift_rows == 0 { 0 } else { shifts[0].length() }
  for row in shifts {
    @base.ql_require(row.length() == shift_columns, "ragged shift matrix")
  }
  SwaptionVolatilityMatrix::check_inputs(
    discrete,
    vol_handles.length(),
    columns,
    shift_rows,
    shift_columns,
  )
  // Copy the grid containers while retaining the shared quote links.
  let result = SwaptionVolatilityMatrix::from_base(
    discrete,
    vol_handles.map(row => row.copy()),
    shifts.map(row => row.copy()),
    volatility_type,
    flat_extrapolation,
  )
  let node = @observe.Observable::node(result)
  for row in vol_handles {
    for handle in row {
      node.register_with(@observe.Observable::node(handle))
    }
  }
  result
}

///|
/// Floating reference date and quote-backed volatility matrix.
pub fn SwaptionVolatilityMatrix::with_settlement_days_quote(
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  volatilities : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter : @time.DayCounter,
  flat_extrapolation~ : Bool = false,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shifts~ : Array[Array[Double]] = [],
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let discrete = SwaptionVolatilityDiscreteBase::with_settlement_days(
    option_tenors, swap_tenors, 0, calendar, business_day_convention, day_counter,
  )
  SwaptionVolatilityMatrix::with_tenors_quote(
    discrete, volatilities, shifts, volatility_type, flat_extrapolation,
  )
}

///|
/// Fixed reference date and quote-backed volatility matrix.
pub fn SwaptionVolatilityMatrix::with_reference_date_quote(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  volatilities : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter : @time.DayCounter,
  flat_extrapolation~ : Bool = false,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shifts~ : Array[Array[Double]] = [],
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let discrete = SwaptionVolatilityDiscreteBase::with_reference_date(
    option_tenors, swap_tenors, reference_date, calendar, business_day_convention,
    day_counter,
  )
  SwaptionVolatilityMatrix::with_tenors_quote(
    discrete, volatilities, shifts, volatility_type, flat_extrapolation,
  )
}

///|
/// Floating reference date and fixed volatility matrix.
pub fn SwaptionVolatilityMatrix::with_settlement_days(
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  volatilities : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  flat_extrapolation~ : Bool = false,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shifts~ : @linear_algebra.Matrix = Default::default(),
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let discrete = SwaptionVolatilityDiscreteBase::with_settlement_days(
    option_tenors, swap_tenors, 0, calendar, business_day_convention, day_counter,
  )
  SwaptionVolatilityMatrix::with_fixed_market_data(
    discrete, volatilities, shifts, volatility_type, flat_extrapolation,
  )
}

///|
/// Fixed reference date and fixed volatility matrix.
pub fn SwaptionVolatilityMatrix::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  volatilities : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  flat_extrapolation~ : Bool = false,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shifts~ : @linear_algebra.Matrix = Default::default(),
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let discrete = SwaptionVolatilityDiscreteBase::with_reference_date(
    option_tenors, swap_tenors, reference_date, calendar, business_day_convention,
    day_counter,
  )
  SwaptionVolatilityMatrix::with_fixed_market_data(
    discrete, volatilities, shifts, volatility_type, flat_extrapolation,
  )
}

///|
/// Fixed reference date and option dates with fixed volatility matrix.
pub fn SwaptionVolatilityMatrix::with_option_dates(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_dates : Array[@time.Date],
  swap_tenors : Array[@time.Period],
  volatilities : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  flat_extrapolation~ : Bool = false,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shifts~ : @linear_algebra.Matrix = Default::default(),
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let discrete = SwaptionVolatilityDiscreteBase::with_option_dates(
    option_dates, swap_tenors, reference_date, calendar, business_day_convention,
    day_counter,
  )
  SwaptionVolatilityMatrix::with_fixed_market_data(
    discrete, volatilities, shifts, volatility_type, flat_extrapolation,
  )
}

///|
pub fn SwaptionVolatilityMatrix::max_date(
  self : SwaptionVolatilityMatrix,
) -> @time.Date {
  self.discrete_.option_dates_[self.discrete_.n_option_tenors_ - 1]
}

///|
pub fn SwaptionVolatilityMatrix::min_strike(
  _self : SwaptionVolatilityMatrix,
) -> Double {
  -@base.QL_MAX_REAL
}

///|
pub fn SwaptionVolatilityMatrix::max_strike(
  _self : SwaptionVolatilityMatrix,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn SwaptionVolatilityMatrix::max_swap_tenor(
  self : SwaptionVolatilityMatrix,
) -> @time.Period {
  // Copy QuantLib's const Period reference (K0033).
  self.discrete_.swap_tenors_[self.discrete_.n_swap_tenors_ - 1].copy()
}

///|
pub fn SwaptionVolatilityMatrix::volatility_type(
  self : SwaptionVolatilityMatrix,
) -> @volatility.VolatilityType {
  self.volatility_type_
}

///|
pub fn SwaptionVolatilityMatrix::locate(
  self : SwaptionVolatilityMatrix,
  option_time : Double,
  swap_length : Double,
) -> (Int32, Int32) raise @base.QlError {
  let option_index = wrap_ql(fn() raise {
    self.interpolation_.locate_y(option_time)
  })
  let swap_index = wrap_ql(fn() raise {
    self.interpolation_.locate_x(swap_length)
  })
  (option_index, swap_index)
}

///|
pub fn SwaptionVolatilityMatrix::locate_date(
  self : SwaptionVolatilityMatrix,
  option_date : @time.Date,
  swap_tenor : @time.Period,
) -> (Int32, Int32) raise @base.QlError {
  self.locate(
    @curvebase.TermStructure::time_from_reference(self, option_date),
    SwaptionVolatilityStructure::swap_length_tenor(self, swap_tenor),
  )
}

///|
pub fn SwaptionVolatilityMatrix::perform_calculations(
  self : SwaptionVolatilityMatrix,
) -> Unit raise @base.QlError {
  self.discrete_.refresh_grid()
  for i in 0..<self.vol_handles_.length() {
    for j in 0..<self.vol_handles_[i].length() {
      self.volatilities_[(i, j)] = @quotes.Quote::value(
        self.vol_handles_[i][j].get(),
      )
      if self.shift_values_.length() > 0 {
        self.shifts_[(i, j)] = self.shift_values_[i][j]
      }
    }
  }
  // Errors are narrowed at the trait boundary, see K0057.
  wrap_ql(fn() raise { self.interpolation_.update() })
  wrap_ql(fn() raise { self.interpolation_shifts_.update() })
}

///|
/// Protected volatility hook in QuantLib.
pub fn SwaptionVolatilityMatrix::volatility_impl(
  self : SwaptionVolatilityMatrix,
  option_time : Double,
  swap_length : Double,
  _strike : Double,
) -> Double raise @base.QlError {
  // Errors are narrowed at the trait boundary, see K0057.
  wrap_ql(fn() raise {
    @observe.LazyObjectBehavior::calculate(self)
    self.interpolation_.call(swap_length, option_time, allow_extrapolation=true)
  })
}

///|
/// Protected shift hook in QuantLib.
pub fn SwaptionVolatilityMatrix::shift_impl(
  self : SwaptionVolatilityMatrix,
  option_time : Double,
  swap_length : Double,
) -> Double raise @base.QlError {
  // Errors are narrowed at the trait boundary, see K0057.
  wrap_ql(fn() raise {
    @observe.LazyObjectBehavior::calculate(self)
    self.interpolation_shifts_.call(
      swap_length,
      option_time,
      allow_extrapolation=true,
    )
  })
}

///|
pub impl @observe.Observable for SwaptionVolatilityMatrix with fn node(self) {
  @observe.Observable::node(self.discrete_)
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionVolatilityMatrix with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.discrete_)
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionVolatilityMatrix with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for SwaptionVolatilityMatrix with fn update(
  self,
) {
  @observe.LazyObjectBehavior::update(self.discrete_)
}

///|
pub impl @curvebase.TermStructure for SwaptionVolatilityMatrix with fn base(
  self,
) {
  self.discrete_.swaption_base().volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for SwaptionVolatilityMatrix with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for SwaptionVolatilityMatrix with fn update(
  self,
) {
  self.discrete_.update()
}

///|
pub impl @volatility.VolatilityTermStructure for SwaptionVolatilityMatrix with fn volatility_base(
  self,
) {
  self.discrete_.swaption_base().volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for SwaptionVolatilityMatrix with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for SwaptionVolatilityMatrix with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn swaption_base(
  self,
) {
  self.discrete_.swaption_base()
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn as_swaption_volatility_discrete(
  self,
) {
  Some(self)
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn max_swap_tenor_parts(
  self,
) {
  let max_tenor = self.max_swap_tenor()
  (max_tenor.length(), max_tenor.units())
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  self.volatility_impl(option_time, swap_length, strike)
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn shift_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  self.shift_impl(option_time, swap_length)
}

///|
pub impl SwaptionVolatilityStructure for SwaptionVolatilityMatrix with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  let atm_volatility = self.volatility_impl(option_time, swap_length, 0.05)
  @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    atm_volatility,
    @curvebase.TermStructure::day_counter(self),
    volatility_type=self.volatility_type(),
    shift=SwaptionVolatilityStructure::shift_time_length(
      self,
      option_time,
      swap_length,
      extrapolate=true,
    ),
  )
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn discrete_base(
  self,
) {
  self.discrete_
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn refresh_grid(
  self,
) raise @base.QlError {
  self.perform_calculations()
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn option_tenors(
  self,
) {
  self.discrete_.option_tenors()
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn option_dates(
  self,
) {
  self.discrete_.option_dates()
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn option_times(
  self,
) {
  self.discrete_.option_times()
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn swap_tenors(
  self,
) {
  self.discrete_.swap_tenors()
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn swap_lengths(
  self,
) {
  self.discrete_.swap_lengths()
}

///|
pub impl SwaptionVolatilityDiscrete for SwaptionVolatilityMatrix with fn option_date_from_time(
  self,
  option_time,
) raise @base.QlError {
  self.discrete_.option_date_from_time(option_time)
}

///|
priv struct DiscreteQueryDayCounter(Unit)

///|
impl @time.DayCounterImpl for DiscreteQueryDayCounter with fn name(_self) raise @base.QlError {
  "Actual/365 (Fixed)"
}

///|
impl @time.DayCounterImpl for DiscreteQueryDayCounter with fn year_fraction(
  _self,
  start,
  end,
  _ref_start,
  _ref_end,
) raise @base.QlError {
  (end.serial_number() - start.serial_number()).to_double() / 365.0
}

///|
test "discrete swaption volatility query through a relinkable handle" {
  let today = @time.Date::new(2026, 1, 2)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @time.DayCounter::new(
    implementation=Some(DiscreteQueryDayCounter(())),
  )
  let tenors = [1, 2].map(years => @time.Period::new(years, Years))
  let handle : @observe.Handle[&SwaptionVolatilityStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  let flat = ConstantSwaptionVolatility::with_reference_date(
    today,
    calendar,
    Following,
    0.2,
    day_counter,
  )
  handle.link_to(Some(flat))
  assert_true(
    SwaptionVolatilityStructure::as_swaption_volatility_discrete(handle.get())
    is None,
  )
  let matrix = SwaptionVolatilityMatrix::with_reference_date(
    today,
    calendar,
    Following,
    tenors,
    tenors,
    @linear_algebra.Matrix::new(2, 2, fill=0.2),
    day_counter,
  )
  handle.link_to(Some(matrix))
  let discrete = SwaptionVolatilityStructure::as_swaption_volatility_discrete(
    handle.get(),
  )
  guard discrete is Some(discrete) else {
    fail("expected a discrete ATM matrix")
  }
  assert_eq(SwaptionVolatilityDiscrete::option_times(discrete).length(), 2)
  assert_eq(SwaptionVolatilityDiscrete::swap_lengths(discrete), [1.0, 2.0])
}
