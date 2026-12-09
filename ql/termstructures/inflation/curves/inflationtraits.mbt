// Ported from QuantLib v1.44 ql/termstructures/inflation/inflationtraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
let inflation_traits_avg_inflation : Double = 0.02

///|
let inflation_traits_max_inflation : Double = 0.5

///|
pub struct ZeroInflationTraits(Unit)

///|
pub struct YoYInflationTraits(Unit)

///|
pub fn ZeroInflationTraits::new() -> ZeroInflationTraits {
  ZeroInflationTraits(())
}

///|
pub fn YoYInflationTraits::new() -> YoYInflationTraits {
  YoYInflationTraits(())
}

///|
fn inflation_traits_minimum(values : Array[Double]) -> Double {
  let mut minimum = values[0]
  for value in values {
    if value < minimum {
      minimum = value
    }
  }
  minimum
}

///|
fn inflation_traits_maximum(values : Array[Double]) -> Double {
  let mut maximum = values[0]
  for value in values {
    if value > maximum {
      maximum = value
    }
  }
  maximum
}

///|
fn inflation_traits_suffix(values : Array[Double]) -> Array[Double] {
  let suffix = Array::make(values.length() - 1, 0.0)
  for i in 1..<values.length() {
    suffix[i - 1] = values[i]
  }
  suffix
}

///|
fn inflation_traits_curve(
  curve : &@piecewise.BootstrapCurve,
) -> &@inflation.InflationTermStructure raise @base.QlError {
  match @inflation.as_inflation_term_structure(curve) {
    Some(inflation_curve) => inflation_curve
    None => @base.ql_fail("bootstrap curve is not an inflation term structure")
  }
}

///|
fn zero_inflation_traits_curve(
  curve : &@piecewise.BootstrapCurve,
) -> &@inflation.ZeroInflationTermStructure raise @base.QlError {
  match @inflation.as_zero_inflation_term_structure(curve) {
    Some(inflation_curve) => inflation_curve
    None =>
      @base.ql_fail("bootstrap curve is not a zero inflation term structure")
  }
}

///|
fn yoy_inflation_traits_curve(
  curve : &@piecewise.BootstrapCurve,
) -> &@inflation.YoYInflationTermStructure raise @base.QlError {
  match @inflation.as_yoy_inflation_term_structure(curve) {
    Some(inflation_curve) => inflation_curve
    None =>
      @base.ql_fail("bootstrap curve is not a YoY inflation term structure")
  }
}

///|
fn inflation_traits_initial_date(
  curve : &@inflation.InflationTermStructure,
) -> @time.Date raise @base.QlError {
  @inflation.InflationTermStructure::base_date(curve)
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn initial_date(
  _,
  curve,
) raise @base.QlError {
  inflation_traits_initial_date(inflation_traits_curve(curve))
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn initial_date(
  _,
  curve,
) raise @base.QlError {
  inflation_traits_initial_date(inflation_traits_curve(curve))
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn initial_value(
  _,
  _,
) {
  inflation_traits_avg_inflation
}

///|
fn YoYInflationTraits::initial_value_checked(
  _ : YoYInflationTraits,
  curve : &@piecewise.BootstrapCurve,
) -> Double raise @base.QlError {
  yoy_inflation_initial_value(inflation_traits_curve(curve))
}

///|
fn yoy_inflation_initial_value(
  curve : &@inflation.InflationTermStructure,
) -> Double raise @base.QlError {
  @inflation.InflationTermStructure::base_rate(curve)
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn initial_value(
  self,
  curve,
) {
  self.initial_value_checked(curve) catch {
    error => abort(error.message())
  }
}

///|
fn inflation_traits_guess(
  i : Int32,
  curve : &@piecewise.BootstrapCurve,
  valid_data : Bool,
) -> Double {
  if valid_data {
    curve.data()[i]
  } else {
    inflation_traits_avg_inflation
  }
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn guess(
  _,
  i,
  curve,
  valid_data,
  _,
) {
  inflation_traits_guess(i, curve, valid_data)
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn guess(
  _,
  i,
  curve,
  valid_data,
  _,
) {
  inflation_traits_guess(i, curve, valid_data)
}

///|
fn inflation_traits_global_guess(
  curve : &@piecewise.BootstrapCurve,
  valid_data : Bool,
) -> (Array[Double], Bool) {
  if valid_data {
    (inflation_traits_suffix(curve.data()), true)
  } else {
    (
      Array::make(curve.times().length() - 1, inflation_traits_avg_inflation),
      true,
    )
  }
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn global_guess(
  _,
  curve,
  valid_data,
) {
  Some(inflation_traits_global_guess(curve, valid_data))
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn global_guess(
  _,
  curve,
  valid_data,
) {
  Some(inflation_traits_global_guess(curve, valid_data))
}

///|
fn inflation_traits_min_value_after(
  curve : &@piecewise.BootstrapCurve,
  valid_data : Bool,
) -> Double {
  if valid_data {
    let minimum = inflation_traits_minimum(curve.data())
    if minimum < 0.0 {
      minimum * 2.0
    } else {
      minimum / 2.0
    }
  } else {
    -inflation_traits_max_inflation
  }
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn min_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  inflation_traits_min_value_after(curve, valid_data)
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn min_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  inflation_traits_min_value_after(curve, valid_data)
}

///|
fn inflation_traits_max_value_after(
  curve : &@piecewise.BootstrapCurve,
  valid_data : Bool,
) -> Double {
  if valid_data {
    let maximum = inflation_traits_maximum(curve.data())
    if maximum < 0.0 {
      maximum / 2.0
    } else {
      maximum * 2.0
    }
  } else {
    inflation_traits_max_inflation
  }
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn max_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  inflation_traits_max_value_after(curve, valid_data)
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn max_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  inflation_traits_max_value_after(curve, valid_data)
}

///|
fn ZeroInflationTraits::update_guess(
  _ : ZeroInflationTraits,
  data : Array[Double],
  level : Double,
  i : Int32,
) -> Unit {
  data[i] = level
  if i == 1 {
    data[0] = level
  }
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn update_guess(
  self,
  data,
  level,
  i,
) {
  self.update_guess(data, level, i)
}

///|
fn YoYInflationTraits::update_guess(
  _ : YoYInflationTraits,
  data : Array[Double],
  level : Double,
  i : Int32,
) -> Unit {
  data[i] = level
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn update_guess(
  self,
  data,
  level,
  i,
) {
  self.update_guess(data, level, i)
}

///|
pub impl @piecewise.BootstrapTraits for ZeroInflationTraits with fn max_iterations(
  _,
) {
  40
}

///|
pub impl @piecewise.BootstrapTraits for YoYInflationTraits with fn max_iterations(
  _,
) {
  40
}
