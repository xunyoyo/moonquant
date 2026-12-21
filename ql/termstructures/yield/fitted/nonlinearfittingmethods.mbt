// Ported from QuantLib v1.44 ql/termstructures/yield/nonlinearfittingmethods.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/nonlinearfittingmethods.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Allen Kuo
// Copyright (C) 2010 Alessandro Roveda
// Copyright (C) 2015 Andres Hernandez

///|
/// Fits discount factors to a sum of exponentials with a common decay parameter.
pub struct ExponentialSplinesFitting {
  priv fitting_base : FittingMethodBase
  priv num_coeffs : Int32
  priv fixed_kappa : Double
}

///|
/// Omit `fixed_kappa` to fit the decay parameter along with the coefficients.
/// With fixed kappa, all `size()` entries are coefficient parameters.
pub fn ExponentialSplinesFitting::new(
  constrain_at_zero~ : Bool = true,
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  num_coeffs~ : Int32 = 9,
  fixed_kappa~ : Double = @base.null(),
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self raise @base.QlError {
  let fitting_base = FittingMethodBase::new(
    constrain_at_zero~,
    weights~,
    optimization_method?,
    l2~,
    min_cutoff_time~,
    max_cutoff_time~,
    constraint~,
  )
  let fitting = { fitting_base, num_coeffs, fixed_kappa, }
  @base.ql_require(
    FittingMethod::size(fitting) > 0,
    "At least 1 unconstrained coefficient required",
  )
  fitting
}

///|
pub impl FittingMethod for ExponentialSplinesFitting with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for ExponentialSplinesFitting with fn size(self) {
  let size = if self.fitting_base.constrain_at_zero_ {
    self.num_coeffs
  } else {
    self.num_coeffs + 1
  }
  if @base.is_null(self.fixed_kappa) {
    size
  } else {
    size - 1
  }
}

///|
pub impl FittingMethod for ExponentialSplinesFitting with fn clone(self) {
  ExponentialSplinesFitting::{ ..self, fitting_base: self.fitting_base.copy(), }
}

///|
pub extend ExponentialSplinesFitting with FittingMethod::{clone}

///|
pub impl FittingMethod for ExponentialSplinesFitting with fn discount_function(
  self,
  x,
  t,
) {
  let size = FittingMethod::size(self)
  let kappa = if @base.is_null(self.fixed_kappa) {
    x.get_checked(size - 1)
  } else {
    self.fixed_kappa
  }
  let mut discount = 0.0
  let coefficient_count = if @base.is_null(self.fixed_kappa) {
    size - 1
  } else {
    size
  }
  if !self.fitting_base.constrain_at_zero_ {
    for i in 0..<coefficient_count {
      discount += x.get_checked(i) * @math.exp(-kappa * (i + 1).to_double() * t)
    }
  } else {
    let mut sum = 0.0
    for i in 0..<coefficient_count {
      let coefficient = x.get_checked(i)
      discount += coefficient * @math.exp(-kappa * (i + 2).to_double() * t)
      sum += coefficient
    }
    discount += (1.0 - sum) * @math.exp(-kappa * t)
  }
  discount
}

///|
/// Fits the Nelson–Siegel parametric zero-rate curve.
pub struct NelsonSiegelFitting {
  priv fitting_base : FittingMethodBase
}

///|
pub fn NelsonSiegelFitting::new(
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self {
  let fitting_base = FittingMethodBase::new(
    weights~,
    optimization_method?,
    l2~,
    min_cutoff_time~,
    max_cutoff_time~,
    constraint~,
  )
  { fitting_base, }
}

///|
pub impl FittingMethod for NelsonSiegelFitting with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for NelsonSiegelFitting with fn size(_) {
  4
}

///|
pub impl FittingMethod for NelsonSiegelFitting with fn clone(self) {
  NelsonSiegelFitting::{ fitting_base: self.fitting_base.copy(), }
}

///|
pub extend NelsonSiegelFitting with FittingMethod::{clone}

///|
fn nelson_siegel_zero_rate(
  x : @linear_algebra.QlArray,
  kappa : Double,
  t : Double,
) -> Double raise @base.QlError {
  let c0 = x.get_checked(0)
  let c1 = x.get_checked(1)
  let c2 = x.get_checked(2)
  let decay = @math.exp(-kappa * t)
  c0 +
  (c1 + c2) *
  (1.0 - decay) /
  ((kappa + @base.QL_EPSILON) * (t + @base.QL_EPSILON)) -
  c2 * decay
}

///|
pub impl FittingMethod for NelsonSiegelFitting with fn discount_function(
  _,
  x,
  t,
) {
  let kappa = x.get_checked(3)
  @math.exp(-nelson_siegel_zero_rate(x, kappa, t) * t)
}

///|
/// Extends the Nelson–Siegel zero-rate curve with a second curvature term.
pub struct SvenssonFitting {
  priv fitting_base : FittingMethodBase
}

///|
pub fn SvenssonFitting::new(
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self {
  let fitting_base = FittingMethodBase::new(
    weights~,
    optimization_method?,
    l2~,
    min_cutoff_time~,
    max_cutoff_time~,
    constraint~,
  )
  { fitting_base, }
}

///|
pub impl FittingMethod for SvenssonFitting with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for SvenssonFitting with fn size(_) {
  6
}

///|
pub impl FittingMethod for SvenssonFitting with fn clone(self) {
  SvenssonFitting::{ fitting_base: self.fitting_base.copy(), }
}

///|
pub extend SvenssonFitting with FittingMethod::{clone}

///|
pub impl FittingMethod for SvenssonFitting with fn discount_function(_, x, t) {
  let kappa = x.get_checked(4)
  let kappa_1 = x.get_checked(5)
  let zero_rate = nelson_siegel_zero_rate(x, kappa, t)
  let decay_1 = @math.exp(-kappa_1 * t)
  let zero_rate = zero_rate +
    x.get_checked(3) *
    (
      (1.0 - decay_1) / ((kappa_1 + @base.QL_EPSILON) * (t + @base.QL_EPSILON)) -
      decay_1
    )
  @math.exp(-zero_rate * t)
}

///|
/// Fits discount factors to a linear combination of cubic B-splines.
pub struct CubicBSplinesFitting {
  priv fitting_base : FittingMethodBase
  priv splines : @qlmath.BSpline
  priv size_ : Int32
  priv normalization_index : Int32
}

///|
pub fn CubicBSplinesFitting::new(
  knots : ArrayView[Double],
  constrain_at_zero~ : Bool = true,
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self raise @base.QlError {
  let fitting_base = FittingMethodBase::new(
    constrain_at_zero~,
    weights~,
    optimization_method?,
    l2~,
    min_cutoff_time~,
    max_cutoff_time~,
    constraint~,
  )
  // Validate knot order before the B-spline constructor. The C++ constructor
  // checks the minimum size after constructing the spline, while MoonBit uses
  // signed lengths and can report the intended requirement directly.
  if knots.length() < 8 {
    for i in 1..<knots.length() {
      @base.ql_require(
        knots[i - 1] <= knots[i],
        "knots points must be nondecreasing",
      )
    }
    @base.ql_require(false, "At least 8 knots are required")
  }
  let splines = @qlmath.BSpline::new(3, knots.length() - 5, knots)
  let basis_count = knots.length() - 4
  let (size_, normalization_index) = if constrain_at_zero {
    let index = 1
    @base.ql_require(
      splines.evaluate(index, 0.0).abs() > @base.QL_EPSILON,
      "N_th cubic B-spline must be nonzero at t=0",
    )
    (basis_count - 1, index)
  } else {
    (basis_count, 0)
  }
  { fitting_base, splines, size_, normalization_index, }
}

///|
pub fn CubicBSplinesFitting::basisFunction(
  self : Self,
  i : Int32,
  t : Double,
) -> Double raise @base.QlError {
  self.splines.evaluate(i, t)
}

///|
pub impl FittingMethod for CubicBSplinesFitting with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for CubicBSplinesFitting with fn size(self) {
  self.size_
}

///|
pub impl FittingMethod for CubicBSplinesFitting with fn clone(self) {
  CubicBSplinesFitting::{ ..self, fitting_base: self.fitting_base.copy(), }
}

///|
pub extend CubicBSplinesFitting with FittingMethod::{clone}

///|
pub impl FittingMethod for CubicBSplinesFitting with fn discount_function(
  self,
  x,
  t,
) {
  let mut discount = 0.0
  if !self.fitting_base.constrain_at_zero_ {
    for i in 0..<self.size_ {
      discount += x.get_checked(i) * self.basisFunction(i, t)
    }
  } else {
    let index = self.normalization_index
    let mut sum = 0.0
    for i in 0..<self.size_ {
      let basis_index = if i < index { i } else { i + 1 }
      let coefficient = x.get_checked(i)
      discount += coefficient * self.basisFunction(basis_index, t)
      sum += coefficient * self.basisFunction(basis_index, 0.0)
    }
    let coefficient = (1.0 - sum) / self.basisFunction(index, 0.0)
    discount += coefficient * self.basisFunction(index, t)
  }
  discount
}

///|
/// Fits nodal discount values using a natural cubic spline.
pub struct NaturalCubicFitting {
  priv fitting_base : FittingMethodBase
  priv knot_times : Array[Double]
}

///|
pub fn NaturalCubicFitting::new(
  knots : ArrayView[Double],
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self raise @base.QlError {
  let fitting_base = FittingMethodBase::new(
    weights~,
    optimization_method?,
    l2~,
    min_cutoff_time~,
    max_cutoff_time~,
    constraint~,
  )
  let sorted = knots.to_owned()
  sorted.push(0.0)
  sorted.sort()
  let knot_times = [sorted[0]]
  for i in 1..<sorted.length() {
    let knot = sorted[i]
    let previous = knot_times[knot_times.length() - 1]
    if !((knot - previous).abs() <= 1.0e-14) {
      knot_times.push(knot)
    }
  }
  @base.ql_require(
    knot_times.length() >= 2,
    "NaturalCubicFitting: at least two knot times required",
  )
  for i in 0..<(knot_times.length() - 1) {
    let h = knot_times[i + 1] - knot_times[i]
    @base.ql_require(
      h > 1.0e-14,
      "NaturalCubicFitting: knot times must be strictly increasing (non-zero spacing)",
    )
    @base.ql_require(
      h.is_finite(),
      "NaturalCubicFitting: non-finite knot spacing",
    )
  }
  { fitting_base, knot_times, }
}

///|
pub impl FittingMethod for NaturalCubicFitting with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for NaturalCubicFitting with fn size(self) {
  self.knot_times.length() - 1
}

///|
pub impl FittingMethod for NaturalCubicFitting with fn clone(self) {
  NaturalCubicFitting::{ ..self, fitting_base: self.fitting_base.copy(), }
}

///|
pub extend NaturalCubicFitting with FittingMethod::{clone}

///|
pub impl FittingMethod for NaturalCubicFitting with fn discount_function(
  self,
  x,
  t,
) {
  let expected = FittingMethod::size(self)
  @base.ql_require(
    x.length() == expected,
    "NaturalCubicFitting::discountFunction(): parameter size mismatch: expected \{expected} got \{x.length()}",
  )
  let y = [1.0]
  for value in x {
    y.push(value)
  }
  for value in y {
    @base.ql_require(
      value.is_finite(),
      "NaturalCubicFitting::discountFunction(): non-finite nodal value",
    )
  }
  let spline = @interpolations.CubicNaturalSpline::new(self.knot_times, y)
  let first = self.knot_times[0]
  let last = self.knot_times[expected]
  let clamped = if t < first { first } else if t > last { last } else { t }
  spline.call(clamped)
}

///|
/// Fits discount factors to a polynomial of the requested degree.
pub struct SimplePolynomialFitting {
  priv fitting_base : FittingMethodBase
  priv size_ : Int32
}

///|
pub fn SimplePolynomialFitting::new(
  degree : UInt32,
  constrain_at_zero~ : Bool = true,
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self {
  let fitting_base = FittingMethodBase::new(
    constrain_at_zero~,
    weights~,
    optimization_method?,
    l2~,
    min_cutoff_time~,
    max_cutoff_time~,
    constraint~,
  )
  let size_ = degree.reinterpret_as_int() +
    (if constrain_at_zero { 0 } else { 1 })
  { fitting_base, size_, }
}

///|
pub impl FittingMethod for SimplePolynomialFitting with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for SimplePolynomialFitting with fn size(self) {
  self.size_
}

///|
pub impl FittingMethod for SimplePolynomialFitting with fn clone(self) {
  SimplePolynomialFitting::{ ..self, fitting_base: self.fitting_base.copy(), }
}

///|
pub extend SimplePolynomialFitting with FittingMethod::{clone}

///|
pub impl FittingMethod for SimplePolynomialFitting with fn discount_function(
  self,
  x,
  t,
) {
  let constrained = self.fitting_base.constrain_at_zero_
  let mut discount = if constrained { 1.0 } else { 0.0 }
  let offset = if constrained { 1 } else { 0 }
  for i in 0..<self.size_ {
    let degree = (i + offset).reinterpret_as_uint()
    discount += x.get_checked(i) *
      @distributions.BernsteinPolynomial::get(degree, degree, t)
  }
  discount
}

///|
/// Applies the fitted spread to a discount curve, rebased to the fitted curve's reference date.
pub struct SpreadFittingMethod {
  priv fitting_base : FittingMethodBase
  priv spread_model : &FittingMethod
  priv discounting_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv mut rebase : Double?
}

///|
pub fn SpreadFittingMethod::new(
  spread_model : &FittingMethod?,
  discounting_curve : @observe.Handle[&@yield.YieldTermStructure],
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
) -> Self raise @base.QlError {
  @base.ql_require(spread_model is Some(_), "Fitting method is empty")
  let spread_model = spread_model.unwrap()
  let fitting_base = FittingMethodBase::new(
    constrain_at_zero=spread_model.constrainAtZero(),
    weights=spread_model.weights(),
    optimization_method?=spread_model.optimizationMethod(),
    l2=spread_model.l2(),
    min_cutoff_time~,
    max_cutoff_time~,
  )
  @base.ql_require(
    !discounting_curve.empty(),
    "Discounting curve cannot be empty",
  )
  { fitting_base, spread_model, discounting_curve, rebase: None, }
}

///|
pub impl FittingMethod for SpreadFittingMethod with fn base(self) {
  self.fitting_base
}

///|
pub impl FittingMethod for SpreadFittingMethod with fn size(self) {
  self.spread_model.size()
}

///|
pub impl FittingMethod for SpreadFittingMethod with fn clone(self) {
  SpreadFittingMethod::{ ..self, fitting_base: self.fitting_base.copy(), }
}

///|
pub extend SpreadFittingMethod with FittingMethod::{clone}

///|
pub impl FittingMethod for SpreadFittingMethod with fn init(self) {
  let reference_date = self.fitting_base.attached_curve().referenceDate()
  let discount_curve = self.discounting_curve.get()
  self.rebase = Some(
    if reference_date !=
      @curvebase.TermStructure::reference_date(discount_curve) {
      @yield.YieldTermStructure::discount(discount_curve, reference_date)
    } else {
      1.0
    },
  )
  self.fitting_base.init_base(self)
}

///|
pub impl FittingMethod for SpreadFittingMethod with fn discount_function(
  self,
  x,
  t,
) {
  let rebase = match self.rebase {
    Some(rebase) => rebase
    // QuantLib reads rebase_ before initialization on this path (D0317).
    None =>
      @base.ql_fail(
        "SpreadFittingMethod::discountFunction(): rebase is uninitialized",
      )
  }
  let spread = self.spread_model.discount(x, t)
  let discount = @yield.YieldTermStructure::discount_time(
    self.discounting_curve.get(),
    t,
    extrapolate=true,
  )
  spread * discount / rebase
}
