// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolmatrix.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionvolmatrix.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2015 Peter Caspers

///|
struct FailingSwaptionMatrixInterpolation {
  base : @interpolations.Template2DImpl
  fail_on_update : Bool
}

///|
suberror SwaptionMatrixInterpolationError {
  SwaptionMatrixInterpolationError(String)
}

///|
struct SwaptionMatrixRegressionDayCounter {}

///|
impl @time.DayCounterImpl for SwaptionMatrixRegressionDayCounter with fn name(_) {
  "SwaptionMatrixRegressionDayCounter"
}

///|
impl @time.DayCounterImpl for SwaptionMatrixRegressionDayCounter with fn year_fraction(
  _,
  first,
  second,
  _,
  _,
) {
  second.days_since(first).to_double() / 365.0
}

///|
impl @interpolations.Interpolation2DImpl for FailingSwaptionMatrixInterpolation with fn base(
  self,
) {
  self.base
}

///|
impl @interpolations.Interpolation2DImpl for FailingSwaptionMatrixInterpolation with fn calculate(
  self,
) raise {
  if self.fail_on_update {
    raise SwaptionMatrixInterpolationError("interpolation update failed")
  }
}

///|
impl @interpolations.Interpolation2DImpl for FailingSwaptionMatrixInterpolation with fn value(
  _,
  _,
  _,
) raise {
  raise SwaptionMatrixInterpolationError("interpolation failed")
}

///|
fn swaption_matrix_for_regression(
  flat_extrapolation : Bool,
) -> SwaptionVolatilityMatrix raise @base.QlError {
  let reference_date = @time.Date::new(2025, 1, 1)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let option_dates = [
    reference_date.add_days(365),
    reference_date.add_days(730),
  ]
  let swap_tenors = [
    @time.Period::new(1, @time.Years),
    @time.Period::new(2, @time.Years),
  ]
  let vols = @linear_algebra.Matrix::from_rows([[0.1, 0.2], [0.3, 0.4]])
  let shifts = @linear_algebra.Matrix::from_rows([[0.01, 0.02], [0.03, 0.04]])
  SwaptionVolatilityMatrix::with_option_dates(
    reference_date,
    calendar,
    @time.Unadjusted,
    option_dates,
    swap_tenors,
    vols,
    @time.DayCounter::new(
      implementation=Some(SwaptionMatrixRegressionDayCounter::{ }),
    ),
    flat_extrapolation~,
    shifts~,
  )
}

///|
test "SwaptionVolatilityMatrix flat extrapolation clamps volatility and shift" {
  let matrix = swaption_matrix_for_regression(true)
  let structure : &SwaptionVolatilityStructure = matrix
  let volatility = structure.volatility_time_length(
    3.0,
    3.0,
    0.05,
    extrapolate=true,
  )
  let shift = structure.shift_time_length(3.0, 3.0, extrapolate=true)
  assert_eq(volatility, 0.4)
  assert_eq(shift, 0.04)
  assert_eq(structure.volatility_time_length(0.5, 0.5, 0.05), 0.1)
  assert_eq(structure.shift_time_length(0.5, 0.5), 0.01)
}

///|
test "SwaptionVolatilityMatrix converts interpolation errors on public query" {
  let base = @interpolations.Template2DImpl::new(
    [1.0, 2.0],
    [1.0, 2.0],
    @linear_algebra.Matrix::new(2, 2),
  )
  for fail_on_update in [false, true] {
    let matrix = swaption_matrix_for_regression(false)
    let implementation : &@interpolations.Interpolation2DImpl = FailingSwaptionMatrixInterpolation::{
      base,
      fail_on_update,
    }
    let failing_interpolation = @interpolations.Interpolation2D::new(
      implementation=Some(implementation),
    )
    let volatility_matrix : SwaptionVolatilityMatrix = {
      ..matrix,
      interpolation_: failing_interpolation,
    }
    let matrix = swaption_matrix_for_regression(false)
    let shift_matrix : SwaptionVolatilityMatrix = {
      ..matrix,
      interpolation_shifts_: failing_interpolation,
    }
    let volatility_surface : &SwaptionVolatilityStructure = volatility_matrix
    let shift_surface : &SwaptionVolatilityStructure = shift_matrix
    let source_error : Error = SwaptionMatrixInterpolationError(
      if fail_on_update {
        "interpolation update failed"
      } else {
        "interpolation failed"
      },
    )
    let expected_message = source_error.to_string()
    let volatility_result = Ok(
      volatility_surface.volatility_time_length(0.5, 1.5, 0.05),
    ) catch {
      error => Err(error)
    }
    let shift_result = Ok(shift_surface.shift_time_length(0.5, 1.5)) catch {
      error => Err(error)
    }
    assert_true(
      volatility_result is Err(@base.QlError::Failure(message)) &&
      message == expected_message,
    )
    assert_true(
      shift_result is Err(@base.QlError::Failure(message)) &&
      message == expected_message,
    )
  }
}

///|
test "SwaptionVolatilityMatrix preserves quote links and lazy calculation" {
  let quote = @quotes.SimpleQuote::new(Some(0.1))
  let handle = @quotes.quote_handle(quote)
  let handles = [
    [handle, @quotes.make_quote_handle(0.2)],
    [@quotes.make_quote_handle(0.3), @quotes.make_quote_handle(0.4)],
  ]
  let tenors = [
    @time.Period::new(1, @time.Years),
    @time.Period::new(2, @time.Years),
  ]
  let matrix = SwaptionVolatilityMatrix::with_reference_date_quote(
    @time.Date::new(2025, 1, 1),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @time.Unadjusted,
    tenors,
    tenors,
    handles,
    @time.DayCounter::new(
      implementation=Some(SwaptionMatrixRegressionDayCounter::{ }),
    ),
  )
  let surface : &SwaptionVolatilityStructure = matrix
  assert_eq(surface.volatility_time_length(1.0, 1.0, 0.05), 0.1)
  handles[0][0] = @quotes.make_quote_handle(0.9)
  @observe.LazyObjectBehavior::freeze(matrix)
  quote.set_value(0.15)
  assert_eq(surface.volatility_time_length(1.0, 1.0, 0.05), 0.1)
  @observe.LazyObjectBehavior::unfreeze(matrix)
  assert_eq(surface.volatility_time_length(1.0, 1.0, 0.05), 0.15)
  handle.link_to(Some(@quotes.SimpleQuote::new(Some(0.18))))
  assert_eq(surface.volatility_time_length(1.0, 1.0, 0.05), 0.18)
  assert_eq(surface.shift_time_length(1.0, 1.0), 0.0)
}

///|
test "SwaptionVolatilityMatrix uses the refreshed option times for both interpolators" {
  @observe.with_saved_settings(() => {
    let first = @time.Date::new(2023, 1, 1)
    let later = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(first))
    let tenors = [
      @time.Period::new(1, @time.Years),
      @time.Period::new(2, @time.Years),
    ]
    let matrix = SwaptionVolatilityMatrix::with_settlement_days(
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      tenors,
      tenors,
      @linear_algebra.Matrix::from_rows([[0.1, 0.2], [0.3, 0.4]]),
      @time.DayCounter::new(
        implementation=Some(SwaptionMatrixRegressionDayCounter::{ }),
      ),
      shifts=@linear_algebra.Matrix::from_rows([[0.01, 0.02], [0.03, 0.04]]),
    )
    let surface : &SwaptionVolatilityStructure = matrix
    assert_eq(surface.volatility_time_length(1.0, 1.0, 0.05), 0.1)
    @observe.Settings::set(evaluation_date=Some(later))
    let first_option_time = 366.0 / 365.0
    assert_eq(surface.volatility_time_length(first_option_time, 1.0, 0.05), 0.1)
    assert_eq(surface.shift_time_length(first_option_time, 1.0), 0.01)
  })
}
