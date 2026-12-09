// Ported from QuantLib v1.44 ql/termstructures/yield/bootstraptraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2019 SoftSolutions! S.r.l.

///|
/// QuantLib `detail::avgRate` and `detail::maxRate`.
let bootstrap_avg_rate : Double = 0.05

///|
let bootstrap_max_rate : Double = 1.0

///|
/// The C++ nested `curve<Interpolator>::type` aliases map to these existing
/// non-generic interpolated curve types. The interpolator is supplied at
/// construction in MoonBit.
pub type DiscountCurve = @yield.InterpolatedDiscountCurve

///|
pub type ZeroCurve = @yield.InterpolatedZeroCurve

///|
pub type ForwardCurve = @yield.InterpolatedForwardCurve

///|
pub type SimpleZeroCurve = @yield.InterpolatedSimpleZeroCurve

///|
/// C++ `Discount::helper`, erased to the shared bootstrap-helper trait.
pub type DiscountHelper = &@termstructures.BootstrapHelper

///|
/// C++ `ZeroYield::helper`, erased to the shared bootstrap-helper trait.
pub type ZeroYieldHelper = &@termstructures.BootstrapHelper

///|
/// C++ `ForwardRate::helper`, erased to the shared bootstrap-helper trait.
pub type ForwardRateHelper = &@termstructures.BootstrapHelper

///|
/// C++ `SimpleZeroYield::helper`, erased to the shared bootstrap-helper trait.
pub type SimpleZeroYieldHelper = &@termstructures.BootstrapHelper

///|
pub struct Discount(Unit)

///|
pub struct ZeroYield(Unit)

///|
pub struct ForwardRate(Unit)

///|
pub struct SimpleZeroYield(Unit)

///|
/// Creates the stateless discount-curve traits value.
pub fn Discount::new() -> Discount {
  Discount(())
}

///|
/// Creates the stateless zero-yield traits value.
pub fn ZeroYield::new() -> ZeroYield {
  ZeroYield(())
}

///|
/// Creates the stateless forward-rate traits value.
pub fn ForwardRate::new() -> ForwardRate {
  ForwardRate(())
}

///|
/// Creates the stateless simple-zero-yield traits value.
pub fn SimpleZeroYield::new() -> SimpleZeroYield {
  SimpleZeroYield(())
}

///|
fn minimum_value(values : Array[Double]) -> Double {
  let mut result = values[0]
  for value in values {
    if value < result {
      result = value
    }
  }
  result
}

///|
fn maximum_value(values : Array[Double]) -> Double {
  let mut result = values[0]
  for value in values {
    if value > result {
      result = value
    }
  }
  result
}

///|
fn suffix(values : Array[Double]) -> Array[Double] {
  let result = Array::make(values.length() - 1, 0.0)
  for i in 1..<values.length() {
    result[i - 1] = values[i]
  }
  result
}

///|
fn yield_curve(
  curve : &BootstrapCurve,
) -> &@yield.YieldTermStructure raise @base.QlError {
  match @yield.as_yield_term_structure(curve) {
    Some(value) => value
    None => @base.ql_fail("bootstrap curve is not a yield term structure")
  }
}

///|
fn Discount::global_guess(
  self : Discount,
  curve : &BootstrapCurve,
  valid_data : Bool,
) -> (Array[Double], Bool) {
  if valid_data {
    (suffix(curve.data()), true)
  } else {
    let guess = suffix(curve.times())
    for i in 0..<guess.length() {
      guess[i] = -bootstrap_avg_rate * guess[i]
    }
    (guess, false)
  }
}

///|
pub impl BootstrapTraits for Discount with fn initial_date(_, curve) raise {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub impl BootstrapTraits for Discount with fn initial_value(_, _) {
  1.0
}

///|
pub impl BootstrapTraits for Discount with fn min_value_after(
  _,
  i,
  curve,
  valid_data,
  _,
) {
  let data = curve.data()
  if valid_data {
    minimum_value(data) / 2.0
  } else {
    let times = curve.times()
    let dt = times[i] - times[i - 1]
    data[i - 1] * @math.exp(-bootstrap_max_rate * dt)
  }
}

///|
pub impl BootstrapTraits for Discount with fn max_value_after(_, i, curve, _, _) {
  let times = curve.times()
  let data = curve.data()
  let dt = times[i] - times[i - 1]
  data[i - 1] * @math.exp(bootstrap_max_rate * dt)
}

///|
pub impl BootstrapTraits for Discount with fn guess(_, i, curve, valid_data, _) {
  let data = curve.data()
  if valid_data {
    data[i]
  } else if i == 1 {
    1.0 / (1.0 + bootstrap_avg_rate * curve.times()[i])
  } else {
    let times = curve.times()
    let rate = -@math.ln(data[i - 1]) / times[i - 1]
    @math.exp(-rate * times[i])
  }
}

///|
pub impl BootstrapTraits for Discount with fn global_guess(self, curve, valid) {
  Some(self.global_guess(curve, valid))
}

///|
pub impl BootstrapTraits for Discount with fn transform_direct(_, value, _, _) {
  @math.exp(value)
}

///|
pub impl BootstrapTraits for Discount with fn transform_inverse(_, value, _, _) {
  @math.ln(value)
}

///|
pub impl BootstrapTraits for Discount with fn update_guess(_, data, discount, i) {
  data[i] = discount
}

///|
pub impl BootstrapTraits for Discount with fn max_iterations(_) {
  100
}

///|
pub impl BootstrapTraits for ZeroYield with fn initial_date(_, curve) raise {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub impl BootstrapTraits for ZeroYield with fn initial_value(_, _) {
  bootstrap_avg_rate
}

///|
pub impl BootstrapTraits for ZeroYield with fn min_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  if valid_data {
    let r = minimum_value(curve.data())
    if r < 0.0 {
      r * 2.0
    } else {
      r / 2.0
    }
  } else {
    -bootstrap_max_rate
  }
}

///|
pub impl BootstrapTraits for ZeroYield with fn max_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  if valid_data {
    let r = maximum_value(curve.data())
    if r < 0.0 {
      r / 2.0
    } else {
      r * 2.0
    }
  } else {
    bootstrap_max_rate
  }
}

///|
pub impl BootstrapTraits for ZeroYield with fn guess(_, i, curve, valid_data, _) {
  BootstrapTraits::guess_checked(ZeroYield::new(), i, curve, valid_data, 0) catch {
    error => abort(error.message())
  }
}

///|
pub impl BootstrapTraits for ZeroYield with fn guess_checked(
  _,
  i,
  curve,
  valid_data,
  first_alive_helper,
) raise @base.QlError {
  if valid_data {
    curve.data()[i]
  } else if i == 1 {
    bootstrap_avg_rate
  } else {
    let date = curve.dates()[i]
    @yield.YieldTermStructure::zero_rate_date(
      yield_curve(curve),
      date,
      @curvebase.TermStructure::day_counter(curve),
      @curvebase.Continuous,
      frequency=@time.Annual,
      extrapolate=true,
    ).rate()
  }
}

///|
pub impl BootstrapTraits for ZeroYield with fn global_guess(self, curve, valid) {
  if valid {
    Some((suffix(curve.data()), true))
  } else {
    Some((Array::make(curve.times().length() - 1, bootstrap_avg_rate), true))
  }
}

///|
pub impl BootstrapTraits for ZeroYield with fn update_guess(_, data, rate, i) {
  data[i] = rate
  if i == 1 {
    data[0] = rate
  }
}

///|
pub impl BootstrapTraits for ZeroYield with fn max_iterations(_) {
  100
}

///|
pub impl BootstrapTraits for ForwardRate with fn initial_date(_, curve) raise {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub impl BootstrapTraits for ForwardRate with fn initial_value(_, _) {
  bootstrap_avg_rate
}

///|
pub impl BootstrapTraits for ForwardRate with fn min_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  if valid_data {
    let r = minimum_value(curve.data())
    if r < 0.0 {
      r * 2.0
    } else {
      r / 2.0
    }
  } else {
    -bootstrap_max_rate
  }
}

///|
pub impl BootstrapTraits for ForwardRate with fn max_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  if valid_data {
    let r = maximum_value(curve.data())
    if r < 0.0 {
      r / 2.0
    } else {
      r * 2.0
    }
  } else {
    bootstrap_max_rate
  }
}

///|
pub impl BootstrapTraits for ForwardRate with fn guess(
  _,
  i,
  curve,
  valid_data,
  first_alive_helper,
) {
  BootstrapTraits::guess_checked(
    ForwardRate::new(),
    i,
    curve,
    valid_data,
    first_alive_helper,
  ) catch {
    error => abort(error.message())
  }
}

///|
pub impl BootstrapTraits for ForwardRate with fn guess_checked(
  _,
  i,
  curve,
  valid_data,
  _,
) raise @base.QlError {
  if valid_data {
    curve.data()[i]
  } else if i == 1 {
    bootstrap_avg_rate
  } else {
    let date = curve.dates()[i]
    @yield.YieldTermStructure::forward_rate_dates(
      yield_curve(curve),
      date,
      date,
      @curvebase.TermStructure::day_counter(curve),
      @curvebase.Continuous,
      frequency=@time.Annual,
      extrapolate=true,
    ).rate()
  }
}

///|
pub impl BootstrapTraits for ForwardRate with fn global_guess(
  self,
  curve,
  valid,
) {
  if valid {
    Some((suffix(curve.data()), true))
  } else {
    Some((Array::make(curve.times().length() - 1, bootstrap_avg_rate), true))
  }
}

///|
pub impl BootstrapTraits for ForwardRate with fn update_guess(_, data, rate, i) {
  data[i] = rate
  if i == 1 {
    data[0] = rate
  }
}

///|
pub impl BootstrapTraits for ForwardRate with fn max_iterations(_) {
  100
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn initial_date(_, curve) raise {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn initial_value(_, _) {
  bootstrap_avg_rate
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn min_value_after(
  _,
  i,
  curve,
  valid_data,
  _,
) {
  let result = if valid_data {
    let r = minimum_value(curve.data())
    if r < 0.0 {
      r * 2.0
    } else {
      r / 2.0
    }
  } else {
    -bootstrap_max_rate
  }
  let lower_bound = -1.0 / curve.times()[i] + 1.0e-8
  if result > lower_bound {
    result
  } else {
    lower_bound
  }
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn max_value_after(
  _,
  _,
  curve,
  valid_data,
  _,
) {
  if valid_data {
    let r = maximum_value(curve.data())
    if r < 0.0 {
      r / 2.0
    } else {
      r * 2.0
    }
  } else {
    bootstrap_max_rate
  }
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn guess(
  _,
  i,
  curve,
  valid_data,
  first_alive_helper,
) {
  BootstrapTraits::guess_checked(
    SimpleZeroYield::new(),
    i,
    curve,
    valid_data,
    first_alive_helper,
  ) catch {
    error => abort(error.message())
  }
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn guess_checked(
  _,
  i,
  curve,
  valid_data,
  _,
) raise @base.QlError {
  if valid_data {
    curve.data()[i]
  } else if i == 1 {
    bootstrap_avg_rate
  } else {
    let date = curve.dates()[i]
    @yield.YieldTermStructure::zero_rate_date(
      yield_curve(curve),
      date,
      @curvebase.TermStructure::day_counter(curve),
      @curvebase.Simple,
      frequency=@time.Annual,
      extrapolate=true,
    ).rate()
  }
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn global_guess(
  self,
  curve,
  valid,
) {
  if valid {
    Some((suffix(curve.data()), true))
  } else {
    Some((Array::make(curve.times().length() - 1, bootstrap_avg_rate), true))
  }
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn transform_direct(
  _,
  value,
  i,
  curve,
) {
  @math.exp(value) + (-1.0 / curve.times()[i] + 1.0e-8)
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn transform_inverse(
  _,
  value,
  i,
  curve,
) {
  @math.ln(value - (-1.0 / curve.times()[i] + 1.0e-8))
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn update_guess(
  _,
  data,
  rate,
  i,
) {
  data[i] = rate
  if i == 1 {
    data[0] = rate
  }
}

///|
pub impl BootstrapTraits for SimpleZeroYield with fn max_iterations(_) {
  100
}
