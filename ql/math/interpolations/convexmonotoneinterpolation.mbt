// Ported from QuantLib v1.44 ql/math/interpolations/convexmonotoneinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Simon Ibbotson

///|
/// The helper used to evaluate one convex-monotone section.
pub(open) trait SectionHelper {
  fn value(Self, Double) -> Double
  fn primitive(Self, Double) -> Double
  fn f_next(Self) -> Double
}

///|
/// Constant section used for final-period extension and one-period curves.
pub struct EverywhereConstantHelper {
  priv value_ : Double
  priv previous_primitive : Double
  priv x_previous : Double
}

///|
pub fn EverywhereConstantHelper::new(
  value_ : Double,
  previous_primitive : Double,
  x_previous : Double,
) -> EverywhereConstantHelper {
  { value_, previous_primitive, x_previous, }
}

///|
impl SectionHelper for EverywhereConstantHelper with fn value(
  self : EverywhereConstantHelper,
  _x : Double,
) -> Double {
  self.value_
}

///|
impl SectionHelper for EverywhereConstantHelper with fn primitive(
  self : EverywhereConstantHelper,
  x : Double,
) -> Double {
  self.previous_primitive + (x - self.x_previous) * self.value_
}

///|
impl SectionHelper for EverywhereConstantHelper with fn f_next(
  self : EverywhereConstantHelper,
) -> Double {
  self.value_
}

///|
/// Linear section used when both endpoint gradients are effectively zero.
pub struct ConstantGradHelper {
  priv f_previous : Double
  priv previous_primitive : Double
  priv x_previous : Double
  priv gradient : Double
  priv f_next_ : Double
}

///|
pub fn ConstantGradHelper::new(
  f_previous : Double,
  previous_primitive : Double,
  x_previous : Double,
  x_next : Double,
  f_next_ : Double,
) -> ConstantGradHelper {
  {
    f_previous,
    previous_primitive,
    x_previous,
    gradient: (f_next_ - f_previous) / (x_next - x_previous),
    f_next_,
  }
}

///|
impl SectionHelper for ConstantGradHelper with fn value(
  self : ConstantGradHelper,
  x : Double,
) -> Double {
  self.f_previous + (x - self.x_previous) * self.gradient
}

///|
impl SectionHelper for ConstantGradHelper with fn primitive(
  self : ConstantGradHelper,
  x : Double,
) -> Double {
  let dx = x - self.x_previous
  self.previous_primitive + dx * (self.f_previous + 0.5 * dx * self.gradient)
}

///|
impl SectionHelper for ConstantGradHelper with fn f_next(
  self : ConstantGradHelper,
) -> Double {
  self.f_next_
}

///|
/// Quadratic section matching endpoint forwards and the average forward.
pub struct QuadraticHelper {
  priv x_previous : Double
  priv x_next : Double
  priv f_previous : Double
  priv f_next_ : Double
  priv previous_primitive : Double
  priv x_scaling : Double
  priv a : Double
  priv b : Double
  priv c : Double
}

///|
pub fn QuadraticHelper::new(
  x_previous : Double,
  x_next : Double,
  f_previous : Double,
  f_next_ : Double,
  f_average : Double,
  previous_primitive : Double,
) -> QuadraticHelper {
  {
    x_previous,
    x_next,
    f_previous,
    f_next_,
    previous_primitive,
    x_scaling: x_next - x_previous,
    a: 3.0 * f_previous + 3.0 * f_next_ - 6.0 * f_average,
    b: -(4.0 * f_previous + 2.0 * f_next_ - 6.0 * f_average),
    c: f_previous,
  }
}

///|
impl SectionHelper for QuadraticHelper with fn value(
  self : QuadraticHelper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  self.a * x_value * x_value + self.b * x_value + self.c
}

///|
impl SectionHelper for QuadraticHelper with fn primitive(
  self : QuadraticHelper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  self.previous_primitive +
  self.x_scaling *
  (self.a / 3.0 * x_value * x_value + self.b / 2.0 * x_value + self.c) *
  x_value
}

///|
impl SectionHelper for QuadraticHelper with fn f_next(self : QuadraticHelper) -> Double {
  self.f_next_
}

///|
/// Convex-monotone section with a flat first part.
pub struct ConvexMonotone2Helper {
  priv x_previous : Double
  priv x_scaling : Double
  priv g_previous : Double
  priv g_next : Double
  priv f_average : Double
  priv eta : Double
  priv previous_primitive : Double
}

///|
pub fn ConvexMonotone2Helper::new(
  x_previous : Double,
  x_next : Double,
  g_previous : Double,
  g_next : Double,
  f_average : Double,
  eta : Double,
  previous_primitive : Double,
) -> ConvexMonotone2Helper {
  {
    x_previous,
    x_scaling: x_next - x_previous,
    g_previous,
    g_next,
    f_average,
    eta,
    previous_primitive,
  }
}

///|
impl SectionHelper for ConvexMonotone2Helper with fn value(
  self : ConvexMonotone2Helper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  if x_value <= self.eta {
    self.f_average + self.g_previous
  } else {
    self.f_average +
    self.g_previous +
    (self.g_next - self.g_previous) /
    ((1.0 - self.eta) * (1.0 - self.eta)) *
    (x_value - self.eta) *
    (x_value - self.eta)
  }
}

///|
impl SectionHelper for ConvexMonotone2Helper with fn primitive(
  self : ConvexMonotone2Helper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  if x_value <= self.eta {
    self.previous_primitive +
    self.x_scaling * (self.f_average * x_value + self.g_previous * x_value)
  } else {
    self.previous_primitive +
    self.x_scaling *
    (
      self.f_average * x_value +
      self.g_previous * x_value +
      (self.g_next - self.g_previous) /
      ((1.0 - self.eta) * (1.0 - self.eta)) *
      (
        1.0 /
        3.0 *
        (x_value * x_value * x_value - self.eta * self.eta * self.eta) -
        self.eta * x_value * x_value +
        self.eta * self.eta * x_value
      )
    )
  }
}

///|
impl SectionHelper for ConvexMonotone2Helper with fn f_next(
  self : ConvexMonotone2Helper,
) -> Double {
  self.f_average + self.g_next
}

///|
/// Convex-monotone section with a flat final part.
pub struct ConvexMonotone3Helper {
  priv x_previous : Double
  priv x_scaling : Double
  priv g_previous : Double
  priv g_next : Double
  priv f_average : Double
  priv eta : Double
  priv previous_primitive : Double
}

///|
pub fn ConvexMonotone3Helper::new(
  x_previous : Double,
  x_next : Double,
  g_previous : Double,
  g_next : Double,
  f_average : Double,
  eta : Double,
  previous_primitive : Double,
) -> ConvexMonotone3Helper {
  {
    x_previous,
    x_scaling: x_next - x_previous,
    g_previous,
    g_next,
    f_average,
    eta,
    previous_primitive,
  }
}

///|
impl SectionHelper for ConvexMonotone3Helper with fn value(
  self : ConvexMonotone3Helper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  if x_value <= self.eta {
    self.f_average +
    self.g_next +
    (self.g_previous - self.g_next) /
    (self.eta * self.eta) *
    (self.eta - x_value) *
    (self.eta - x_value)
  } else {
    self.f_average + self.g_next
  }
}

///|
impl SectionHelper for ConvexMonotone3Helper with fn primitive(
  self : ConvexMonotone3Helper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  let integrated_shape = if x_value <= self.eta {
    1.0 / 3.0 * x_value * x_value * x_value -
    self.eta * x_value * x_value +
    self.eta * self.eta * x_value
  } else {
    1.0 / 3.0 * self.eta * self.eta * self.eta
  }
  self.previous_primitive +
  self.x_scaling *
  (
    self.f_average * x_value +
    self.g_next * x_value +
    (self.g_previous - self.g_next) / (self.eta * self.eta) * integrated_shape
  )
}

///|
impl SectionHelper for ConvexMonotone3Helper with fn f_next(
  self : ConvexMonotone3Helper,
) -> Double {
  self.f_average + self.g_next
}

///|
/// Four-part convex-monotone section. Its fields are protected in QuantLib.
pub struct ConvexMonotone4Helper {
  priv x_previous : Double
  priv x_scaling : Double
  priv mut g_previous : Double
  priv mut g_next : Double
  priv mut f_average : Double
  priv eta : Double
  priv previous_primitive : Double
  priv mut a : Double
}

///|
pub fn ConvexMonotone4Helper::new(
  x_previous : Double,
  x_next : Double,
  g_previous : Double,
  g_next : Double,
  f_average : Double,
  eta : Double,
  previous_primitive : Double,
) -> ConvexMonotone4Helper {
  {
    x_previous,
    x_scaling: x_next - x_previous,
    g_previous,
    g_next,
    f_average,
    eta,
    previous_primitive,
    a: -0.5 * (eta * g_previous + (1.0 - eta) * g_next),
  }
}

///|
impl SectionHelper for ConvexMonotone4Helper with fn value(
  self : ConvexMonotone4Helper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  if x_value <= self.eta {
    self.f_average +
    self.a +
    (self.g_previous - self.a) *
    (self.eta - x_value) *
    (self.eta - x_value) /
    (self.eta * self.eta)
  } else {
    self.f_average +
    self.a +
    (self.g_next - self.a) *
    (x_value - self.eta) *
    (x_value - self.eta) /
    ((1.0 - self.eta) * (1.0 - self.eta))
  }
}

///|
impl SectionHelper for ConvexMonotone4Helper with fn primitive(
  self : ConvexMonotone4Helper,
  x : Double,
) -> Double {
  let x_value = (x - self.x_previous) / self.x_scaling
  if x_value <= self.eta {
    self.previous_primitive +
    self.x_scaling *
    (
      self.f_average +
      self.a +
      (self.g_previous - self.a) /
      (self.eta * self.eta) *
      (self.eta * self.eta - self.eta * x_value + 1.0 / 3.0 * x_value * x_value)
    ) *
    x_value
  } else {
    self.previous_primitive +
    self.x_scaling *
    (
      self.f_average * x_value +
      self.a * x_value +
      (self.g_previous - self.a) * (1.0 / 3.0 * self.eta) +
      (self.g_next - self.a) /
      ((1.0 - self.eta) * (1.0 - self.eta)) *
      (
        1.0 / 3.0 * x_value * x_value * x_value -
        self.eta * x_value * x_value +
        self.eta * self.eta * x_value -
        1.0 / 3.0 * self.eta * self.eta * self.eta
      )
    )
  }
}

///|
impl SectionHelper for ConvexMonotone4Helper with fn f_next(
  self : ConvexMonotone4Helper,
) -> Double {
  self.f_average + self.g_next
}

///|
/// Positive-preserving four-part convex-monotone section.
pub struct ConvexMonotone4MinHelper {
  priv base : ConvexMonotone4Helper
  priv split_region : Bool
  priv x_ratio : Double
  priv x2 : Double
  priv x3 : Double
}

///|
pub fn ConvexMonotone4MinHelper::new(
  x_previous : Double,
  x_next : Double,
  g_previous : Double,
  g_next : Double,
  f_average : Double,
  eta : Double,
  previous_primitive : Double,
) -> ConvexMonotone4MinHelper {
  let base = ConvexMonotone4Helper::new(
    x_previous, x_next, g_previous, g_next, f_average, eta, previous_primitive,
  )
  if base.a + base.f_average <= 0.0 {
    let f_previous = base.g_previous + base.f_average
    let f_next = base.g_next + base.f_average
    let required_shift = (base.eta * f_previous + (1.0 - base.eta) * f_next) /
      3.0 -
      base.f_average
    let required_period = required_shift *
      base.x_scaling /
      (base.f_average + required_shift)
    let x_adjust = base.x_scaling - required_period
    let x_ratio = x_adjust / base.x_scaling
    base.f_average = base.f_average + required_shift
    base.g_next = f_next - base.f_average
    base.g_previous = f_previous - base.f_average
    base.a = -(base.eta * base.g_previous + (1.0 - base.eta) * base.g_next) /
      2.0
    {
      base,
      split_region: true,
      x_ratio,
      x2: base.x_previous + x_adjust * base.eta,
      x3: base.x_previous + base.x_scaling - x_adjust * (1.0 - base.eta),
    }
  } else {
    { base, split_region: false, x_ratio: 1.0, x2: 0.0, x3: 0.0, }
  }
}

///|
impl SectionHelper for ConvexMonotone4MinHelper with fn value(
  self : ConvexMonotone4MinHelper,
  x : Double,
) -> Double {
  if !self.split_region {
    SectionHelper::value(self.base, x)
  } else {
    let x_value = (x - self.base.x_previous) / self.base.x_scaling
    if x <= self.x2 {
      let adjusted = x_value / self.x_ratio
      self.base.f_average +
      self.base.a +
      (self.base.g_previous - self.base.a) *
      (self.base.eta - adjusted) *
      (self.base.eta - adjusted) /
      (self.base.eta * self.base.eta)
    } else if x < self.x3 {
      0.0
    } else {
      let adjusted = 1.0 - (1.0 - x_value) / self.x_ratio
      self.base.f_average +
      self.base.a +
      (self.base.g_next - self.base.a) *
      (adjusted - self.base.eta) *
      (adjusted - self.base.eta) /
      ((1.0 - self.base.eta) * (1.0 - self.base.eta))
    }
  }
}

///|
impl SectionHelper for ConvexMonotone4MinHelper with fn primitive(
  self : ConvexMonotone4MinHelper,
  x : Double,
) -> Double {
  if !self.split_region {
    SectionHelper::primitive(self.base, x)
  } else {
    let x_value = (x - self.base.x_previous) / self.base.x_scaling
    if x <= self.x2 {
      let adjusted = x_value / self.x_ratio
      self.base.previous_primitive +
      self.base.x_scaling *
      self.x_ratio *
      (
        self.base.f_average +
        self.base.a +
        (self.base.g_previous - self.base.a) /
        (self.base.eta * self.base.eta) *
        (
          self.base.eta * self.base.eta -
          self.base.eta * adjusted +
          1.0 / 3.0 * adjusted * adjusted
        )
      ) *
      adjusted
    } else if x <= self.x3 {
      self.base.previous_primitive +
      self.base.x_scaling *
      self.x_ratio *
      (
        self.base.f_average * self.base.eta +
        self.base.a * self.base.eta +
        (self.base.g_previous - self.base.a) /
        (self.base.eta * self.base.eta) *
        (1.0 / 3.0 * self.base.eta * self.base.eta * self.base.eta)
      )
    } else {
      let adjusted = 1.0 - (1.0 - x_value) / self.x_ratio
      self.base.previous_primitive +
      self.base.x_scaling *
      self.x_ratio *
      (
        self.base.f_average * adjusted +
        self.base.a * adjusted +
        (self.base.g_previous - self.base.a) * (1.0 / 3.0 * self.base.eta) +
        (self.base.g_next - self.base.a) /
        ((1.0 - self.base.eta) * (1.0 - self.base.eta)) *
        (
          1.0 / 3.0 * adjusted * adjusted * adjusted -
          self.base.eta * adjusted * adjusted +
          self.base.eta * self.base.eta * adjusted -
          1.0 / 3.0 * self.base.eta * self.base.eta * self.base.eta
        )
      )
    }
  }
}

///|
impl SectionHelper for ConvexMonotone4MinHelper with fn f_next(
  self : ConvexMonotone4MinHelper,
) -> Double {
  SectionHelper::f_next(self.base)
}

///|
/// Quadratic section adjusted to avoid negative values.
pub struct QuadraticMinHelper {
  priv x1 : Double
  priv x2 : Double
  priv x3 : Double
  priv x4 : Double
  priv a : Double
  priv b : Double
  priv c : Double
  priv primitive1 : Double
  priv primitive2 : Double
  priv f_next_ : Double
  priv x_scaling : Double
  priv x_ratio : Double
  priv split_region : Bool
}

///|
pub fn QuadraticMinHelper::new(
  x_previous : Double,
  x_next : Double,
  f_previous : Double,
  f_next_ : Double,
  f_average : Double,
  previous_primitive : Double,
) -> QuadraticMinHelper {
  let a = 3.0 * f_previous + 3.0 * f_next_ - 6.0 * f_average
  let b = -(4.0 * f_previous + 2.0 * f_next_ - 6.0 * f_average)
  let c = f_previous
  let discriminant = b * b - 4.0 * a * c
  let width = x_next - x_previous
  if discriminant > 0.0 {
    let av_a = 36.0
    let av_b = -24.0 * (f_previous + f_next_)
    let av_c = 4.0 *
      (f_previous * f_previous + f_previous * f_next_ + f_next_ * f_next_)
    let av_discriminant = av_b * av_b - 4.0 * av_a * av_c
    if av_discriminant >= 0.0 {
      let average_root = (-av_b - av_discriminant.sqrt()) / (2.0 * av_a)
      let ratio = f_average / average_root
      let adjusted_width = width * ratio
      let adjusted_a = 3.0 * f_previous + 3.0 * f_next_ - 6.0 * average_root
      let adjusted_b = -(4.0 * f_previous + 2.0 * f_next_ - 6.0 * average_root)
      let root = -adjusted_b / (2.0 * adjusted_a)
      let x2 = x_previous + ratio * width * root
      let x3 = x_next - ratio * width * (1.0 - root)
      {
        x1: x_previous,
        x2,
        x3,
        x4: x_next,
        a: adjusted_a,
        b: adjusted_b,
        c,
        primitive1: previous_primitive,
        primitive2: previous_primitive +
        adjusted_width *
        (adjusted_a / 3.0 * root * root + adjusted_b / 2.0 * root + c) *
        root,
        f_next_,
        x_scaling: adjusted_width,
        x_ratio: ratio,
        split_region: true,
      }
    } else {
      {
        x1: x_previous,
        x2: 0.0,
        x3: 0.0,
        x4: x_next,
        a,
        b,
        c,
        primitive1: previous_primitive,
        primitive2: 0.0,
        f_next_,
        x_scaling: width,
        x_ratio: 1.0,
        split_region: false,
      }
    }
  } else {
    {
      x1: x_previous,
      x2: 0.0,
      x3: 0.0,
      x4: x_next,
      a,
      b,
      c,
      primitive1: previous_primitive,
      primitive2: 0.0,
      f_next_,
      x_scaling: width,
      x_ratio: 1.0,
      split_region: false,
    }
  }
}

///|
impl SectionHelper for QuadraticMinHelper with fn value(
  self : QuadraticMinHelper,
  x : Double,
) -> Double {
  let mut x_value = (x - self.x1) / (self.x4 - self.x1)
  if self.split_region {
    if x <= self.x2 {
      x_value = x_value / self.x_ratio
    } else if x < self.x3 {
      return 0.0
    } else {
      x_value = 1.0 - (1.0 - x_value) / self.x_ratio
    }
  }
  self.c + self.b * x_value + self.a * x_value * x_value
}

///|
impl SectionHelper for QuadraticMinHelper with fn primitive(
  self : QuadraticMinHelper,
  x : Double,
) -> Double {
  let mut x_value = (x - self.x1) / (self.x4 - self.x1)
  if self.split_region {
    if x < self.x2 {
      x_value = x_value / self.x_ratio
    } else if x < self.x3 {
      return self.primitive2
    } else {
      x_value = 1.0 - (1.0 - x_value) / self.x_ratio
    }
  }
  self.primitive1 +
  self.x_scaling *
  (self.a / 3.0 * x_value * x_value + self.b / 2.0 * x_value + self.c) *
  x_value
}

///|
impl SectionHelper for QuadraticMinHelper with fn f_next(
  self : QuadraticMinHelper,
) -> Double {
  self.f_next_
}

///|
/// A weighted combination of a quadratic and convex-monotone section.
pub struct ComboHelper {
  priv quadratic_helper : &SectionHelper
  priv convex_monotone_helper : &SectionHelper
  priv quadraticity : Double
}

///|
pub fn ComboHelper::new(
  quadratic_helper : &SectionHelper,
  convex_monotone_helper : &SectionHelper,
  quadraticity : Double,
) -> ComboHelper raise @base.QlError {
  @base.ql_require(
    quadraticity > 0.0 && quadraticity < 1.0,
    "Quadratic value must lie between 0 and 1",
  )
  { quadratic_helper, convex_monotone_helper, quadraticity, }
}

///|
impl SectionHelper for ComboHelper with fn value(self : ComboHelper, x : Double) -> Double {
  self.quadraticity * SectionHelper::value(self.quadratic_helper, x) +
  (1.0 - self.quadraticity) *
  SectionHelper::value(self.convex_monotone_helper, x)
}

///|
impl SectionHelper for ComboHelper with fn primitive(
  self : ComboHelper,
  x : Double,
) -> Double {
  self.quadraticity * SectionHelper::primitive(self.quadratic_helper, x) +
  (1.0 - self.quadraticity) *
  SectionHelper::primitive(self.convex_monotone_helper, x)
}

///|
impl SectionHelper for ComboHelper with fn f_next(self : ComboHelper) -> Double {
  self.quadraticity * SectionHelper::f_next(self.quadratic_helper) +
  (1.0 - self.quadraticity) * SectionHelper::f_next(self.convex_monotone_helper)
}

///|
/// The classification of a convex-monotone section.
#derive(Eq)
pub(all) enum SectionType {
  EverywhereConstant
  ConstantGradient
  QuadraticMinimum
  QuadraticMaximum
}

///|
/// Internal section construction and evaluation state.
pub struct ConvexMonotoneImpl {
  priv template : TemplateImpl
  priv quadraticity : Double
  priv monotonicity : Double
  priv force_positive : Bool
  priv constant_last_period : Bool
  priv pre_section_helpers : @sorted_map.SortedMap[Double, &SectionHelper]
  priv mut section_helpers : @sorted_map.SortedMap[Double, &SectionHelper]
  priv mut extrapolation_helper : &SectionHelper?
}

///|
pub fn ConvexMonotoneImpl::new(
  x : Array[Double],
  y : Array[Double],
  quadraticity : Double,
  monotonicity : Double,
  force_positive : Bool,
  constant_last_period : Bool,
  pre_section_helpers : @sorted_map.SortedMap[Double, &SectionHelper],
) -> ConvexMonotoneImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=2)
  let length = x.length()
  @base.ql_require(
    monotonicity >= 0.0 && monotonicity <= 1.0,
    "Monotonicity must lie between 0 and 1",
  )
  @base.ql_require(
    quadraticity >= 0.0 && quadraticity <= 1.0,
    "Quadraticity must lie between 0 and 1",
  )
  @base.ql_require(
    length >= 2,
    "Single point provided, not supported by convex monotone method as first point is ignored",
  )
  @base.ql_require(
    length - pre_section_helpers.length() > 1,
    "Too many existing helpers have been supplied",
  )
  {
    template,
    quadraticity,
    monotonicity,
    force_positive,
    constant_last_period,
    pre_section_helpers: pre_section_helpers.copy(),
    section_helpers: @sorted_map.SortedMap([]),
    extrapolation_helper: None,
  }
}

///|
/// Builds or reuses helpers, preserving QuantLib's update ordering.
impl InterpolationImpl for ConvexMonotoneImpl with fn update(
  self : ConvexMonotoneImpl,
) -> Unit raise @base.QlError {
  let x = self.template.x_values()
  let y = self.template.y_values()
  let length = x.length()
  self.section_helpers = @sorted_map.SortedMap([])
  if length == 2 {
    let helper : &SectionHelper = EverywhereConstantHelper::new(y[1], 0.0, x[0])
    self.section_helpers.set(x[1], helper)
    self.extrapolation_helper = Some(helper)
    return
  }
  self.section_helpers = self.pre_section_helpers.copy()
  let start_point = self.section_helpers.length() + 1
  let forwards = Array::make(length, 0.0)
  for i in start_point..<(length - 1) {
    let dx_previous = x[i] - x[i - 1]
    let dx = x[i + 1] - x[i]
    forwards[i] = dx / (dx + dx_previous) * y[i] +
      dx_previous / (dx + dx_previous) * y[i + 1]
  }
  if start_point > 1 {
    let (_, last_helper) = self.pre_section_helpers.last().unwrap()
    forwards[start_point - 1] = SectionHelper::f_next(last_helper)
  }
  if start_point == 1 {
    forwards[0] = 1.5 * y[1] - 0.5 * forwards[1]
  }
  forwards[length - 1] = 1.5 * y[length - 1] - 0.5 * forwards[length - 2]
  if self.force_positive {
    if forwards[0] < 0.0 {
      forwards[0] = 0.0
    }
    if forwards[length - 1] < 0.0 {
      forwards[length - 1] = 0.0
    }
  }
  let mut primitive = 0.0
  for i in 0..<(start_point - 1) {
    primitive = primitive + y[i + 1] * (x[i + 1] - x[i])
  }
  let end_point = if self.constant_last_period { length - 1 } else { length }
  for i in start_point..<end_point {
    let g_previous = forwards[i - 1] - y[i]
    let g_next = forwards[i] - y[i]
    if g_previous.abs() < 1.0e-14 && g_next.abs() < 1.0e-14 {
      let helper : &SectionHelper = ConstantGradHelper::new(
        forwards[i - 1],
        primitive,
        x[i - 1],
        x[i],
        forwards[i],
      )
      self.section_helpers.set(x[i], helper)
    } else {
      let mut quadraticity = self.quadraticity
      let mut quadratic_helper : &SectionHelper? = None
      let mut convex_helper : &SectionHelper? = None
      if self.quadraticity > 0.0 {
        if g_previous >= -2.0 * g_next &&
          g_previous > -0.5 * g_next &&
          self.force_positive {
          quadratic_helper = Some(
            QuadraticMinHelper::new(
              x[i - 1],
              x[i],
              forwards[i - 1],
              forwards[i],
              y[i],
              primitive,
            ),
          )
        } else {
          quadratic_helper = Some(
            QuadraticHelper::new(
              x[i - 1],
              x[i],
              forwards[i - 1],
              forwards[i],
              y[i],
              primitive,
            ),
          )
        }
      }
      if self.quadraticity < 1.0 {
        if (
            g_previous > 0.0 &&
            -0.5 * g_previous >= g_next &&
            g_next >= -2.0 * g_previous
          ) ||
          (
            g_previous < 0.0 &&
            -0.5 * g_previous <= g_next &&
            g_next <= -2.0 * g_previous
          ) {
          quadraticity = 1.0
          if self.quadraticity == 0.0 {
            if self.force_positive {
              quadratic_helper = Some(
                QuadraticMinHelper::new(
                  x[i - 1],
                  x[i],
                  forwards[i - 1],
                  forwards[i],
                  y[i],
                  primitive,
                ),
              )
            } else {
              quadratic_helper = Some(
                QuadraticHelper::new(
                  x[i - 1],
                  x[i],
                  forwards[i - 1],
                  forwards[i],
                  y[i],
                  primitive,
                ),
              )
            }
          }
        } else if (g_previous < 0.0 && g_next > -2.0 * g_previous) ||
          (g_previous > 0.0 && g_next < -2.0 * g_previous) {
          let eta = (g_next + 2.0 * g_previous) / (g_next - g_previous)
          let boundary = (1.0 + self.monotonicity) / 2.0
          if eta < boundary {
            convex_helper = Some(
              ConvexMonotone2Helper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                eta,
                primitive,
              ),
            )
          } else if self.force_positive {
            convex_helper = Some(
              ConvexMonotone4MinHelper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                boundary,
                primitive,
              ),
            )
          } else {
            convex_helper = Some(
              ConvexMonotone4Helper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                boundary,
                primitive,
              ),
            )
          }
        } else if (
            g_previous > 0.0 && g_next < 0.0 && g_next > -0.5 * g_previous
          ) ||
          (g_previous < 0.0 && g_next > 0.0 && g_next < -0.5 * g_previous) {
          let eta = g_next / (g_next - g_previous) * 3.0
          let boundary = (1.0 - self.monotonicity) / 2.0
          if eta > boundary {
            convex_helper = Some(
              ConvexMonotone3Helper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                eta,
                primitive,
              ),
            )
          } else if self.force_positive {
            convex_helper = Some(
              ConvexMonotone4MinHelper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                boundary,
                primitive,
              ),
            )
          } else {
            convex_helper = Some(
              ConvexMonotone4Helper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                boundary,
                primitive,
              ),
            )
          }
        } else {
          let mut eta = g_next / (g_previous + g_next)
          let upper = (1.0 + self.monotonicity) / 2.0
          let lower = (1.0 - self.monotonicity) / 2.0
          if eta > upper {
            eta = upper
          }
          if eta < lower {
            eta = lower
          }
          if self.force_positive {
            convex_helper = Some(
              ConvexMonotone4MinHelper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                eta,
                primitive,
              ),
            )
          } else {
            convex_helper = Some(
              ConvexMonotone4Helper::new(
                x[i - 1],
                x[i],
                g_previous,
                g_next,
                y[i],
                eta,
                primitive,
              ),
            )
          }
        }
      }
      let helper : &SectionHelper = if quadraticity == 1.0 {
        quadratic_helper.unwrap()
      } else if quadraticity == 0.0 {
        convex_helper.unwrap()
      } else {
        ComboHelper::new(
          quadratic_helper.unwrap(),
          convex_helper.unwrap(),
          quadraticity,
        )
      }
      self.section_helpers.set(x[i], helper)
    }
    primitive = primitive + y[i] * (x[i] - x[i - 1])
  }
  if self.constant_last_period {
    let helper : &SectionHelper = EverywhereConstantHelper::new(
      y[length - 1],
      primitive,
      x[length - 2],
    )
    self.section_helpers.set(x[length - 1], helper)
    self.extrapolation_helper = Some(helper)
  } else {
    let (_, last_helper) = self.section_helpers.last().unwrap()
    let helper : &SectionHelper = EverywhereConstantHelper::new(
      SectionHelper::value(last_helper, x[length - 1]),
      primitive,
      x[length - 1],
    )
    self.extrapolation_helper = Some(helper)
  }
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn x_min(
  self : ConvexMonotoneImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn x_max(
  self : ConvexMonotoneImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn x_values(
  self : ConvexMonotoneImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn y_values(
  self : ConvexMonotoneImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn is_in_range(
  self : ConvexMonotoneImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn value(
  self : ConvexMonotoneImpl,
  x : Double,
) -> Double raise @base.QlError {
  let points = self.template.x_values()
  if x >= points[points.length() - 1] {
    SectionHelper::value(self.extrapolation_helper.unwrap(), x)
  } else {
    let (_, helper) = self.section_helpers.first_gt(x).unwrap()
    SectionHelper::value(helper, x)
  }
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn primitive(
  self : ConvexMonotoneImpl,
  x : Double,
) -> Double raise @base.QlError {
  let points = self.template.x_values()
  if x >= points[points.length() - 1] {
    SectionHelper::primitive(self.extrapolation_helper.unwrap(), x)
  } else {
    let (_, helper) = self.section_helpers.first_gt(x).unwrap()
    SectionHelper::primitive(helper, x)
  }
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn derivative(
  self : ConvexMonotoneImpl,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("Convex-monotone spline derivative not implemented")
}

///|
impl InterpolationImpl for ConvexMonotoneImpl with fn second_derivative(
  self : ConvexMonotoneImpl,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("Convex-monotone spline second derivative not implemented")
}

///|
/// Returns cached section helpers, excluding a flat final period like QuantLib.
pub fn ConvexMonotoneImpl::get_existing_helpers(
  self : ConvexMonotoneImpl,
) -> @sorted_map.SortedMap[Double, &SectionHelper] {
  let result = @sorted_map.SortedMap([])
  let points = self.template.x_values()
  for key in self.section_helpers.keys() {
    if !self.constant_last_period || key != points[points.length() - 1] {
      result.set(key, self.section_helpers.get(key).unwrap())
    }
  }
  result
}

///|
/// A convex-monotone interpolation retaining access to its reusable helpers.
pub struct ConvexMonotoneInterpolation {
  priv implementation : ConvexMonotoneImpl
  priv interpolation : Interpolation
}

///|
pub fn ConvexMonotoneInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  quadraticity : Double,
  monotonicity : Double,
  force_positive : Bool,
  flat_final_period~ : Bool = false,
  pre_existing_helpers~ : @sorted_map.SortedMap[Double, &SectionHelper] = @sorted_map.SortedMap([],
  ),
  update~ : Bool = true,
) -> ConvexMonotoneInterpolation raise @base.QlError {
  let implementation = ConvexMonotoneImpl::new(
    x, y, quadraticity, monotonicity, force_positive, flat_final_period, pre_existing_helpers,
  )
  if update {
    InterpolationImpl::update(implementation)
  }
  let interpolation = Interpolation::new_convex_monotone(implementation)
  { implementation, interpolation, }
}

///|
/// Copies the interpolation wrapper while sharing its convex-monotone sections.
pub fn ConvexMonotoneInterpolation::from_interpolation(
  interpolation : Interpolation,
) -> ConvexMonotoneInterpolation raise @base.QlError {
  let implementation = interpolation.convex_monotone_implementation()
  { implementation, interpolation: interpolation.copy(), }
}

///|
pub fn ConvexMonotoneInterpolation::get_existing_helpers(
  self : ConvexMonotoneInterpolation,
) -> @sorted_map.SortedMap[Double, &SectionHelper] {
  self.implementation.get_existing_helpers()
}

///|
pub fn ConvexMonotoneInterpolation::as_interpolation(
  self : ConvexMonotoneInterpolation,
) -> Interpolation {
  self.interpolation.copy()
}

///|
/// Evaluates this interpolation through the common range-checked wrapper.
pub fn ConvexMonotoneInterpolation::value(
  self : ConvexMonotoneInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(x, allow_extrapolation~)
}

///|
pub fn ConvexMonotoneInterpolation::primitive(
  self : ConvexMonotoneInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(x, allow_extrapolation~)
}

///|
pub fn ConvexMonotoneInterpolation::derivative(
  self : ConvexMonotoneInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(x, allow_extrapolation~)
}

///|
pub fn ConvexMonotoneInterpolation::second_derivative(
  self : ConvexMonotoneInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(x, allow_extrapolation~)
}

///|
pub fn ConvexMonotoneInterpolation::update(
  self : ConvexMonotoneInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
pub fn ConvexMonotoneInterpolation::empty(
  self : ConvexMonotoneInterpolation,
) -> Bool {
  self.interpolation.empty()
}

///|
pub fn ConvexMonotoneInterpolation::call(
  self : ConvexMonotoneInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(x, allow_extrapolation~)
}

///|
pub fn ConvexMonotoneInterpolation::is_in_range(
  self : ConvexMonotoneInterpolation,
  x : Double,
) -> Bool raise @base.QlError {
  self.interpolation.is_in_range(x)
}

///|
pub fn ConvexMonotoneInterpolation::x_min(
  self : ConvexMonotoneInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_min()
}

///|
pub fn ConvexMonotoneInterpolation::x_max(
  self : ConvexMonotoneInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_max()
}

///|
pub fn ConvexMonotoneInterpolation::x_values(
  self : ConvexMonotoneInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.x_values()
}

///|
pub fn ConvexMonotoneInterpolation::y_values(
  self : ConvexMonotoneInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.y_values()
}

///|
pub fn ConvexMonotoneInterpolation::allows_extrapolation(
  self : ConvexMonotoneInterpolation,
) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn ConvexMonotoneInterpolation::enable_extrapolation(
  self : ConvexMonotoneInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn ConvexMonotoneInterpolation::disable_extrapolation(
  self : ConvexMonotoneInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
/// Factory for convex-monotone yield-curve interpolation.
pub struct ConvexMonotone {
  quadraticity : Double
  monotonicity : Double
  force_positive : Bool
}

///|
pub const CONVEX_MONOTONE_GLOBAL : Bool = true

///|
pub const CONVEX_MONOTONE_REQUIRED_POINTS : Int32 = 2

///|
pub const CONVEX_MONOTONE_DATA_SIZE_ADJUSTMENT : Int32 = 1

///|
pub fn ConvexMonotone::new(
  quadraticity~ : Double = 0.3,
  monotonicity~ : Double = 0.7,
  force_positive~ : Bool = true,
) -> ConvexMonotone {
  { quadraticity, monotonicity, force_positive, }
}

///|
pub fn ConvexMonotone::interpolate(
  self : ConvexMonotone,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  ConvexMonotoneInterpolation::new(
    x,
    y,
    self.quadraticity,
    self.monotonicity,
    self.force_positive,
    update~,
  ).as_interpolation()
}

///|
/// Extends an existing convex-monotone curve by reusing complete sections.
pub fn ConvexMonotone::local_interpolate(
  self : ConvexMonotone,
  x : Array[Double],
  y : Array[Double],
  localisation : Int32,
  previous_interpolation : Interpolation,
  final_size : Int32,
) -> Interpolation raise @base.QlError {
  let length = x.length()
  if length - localisation == 1 {
    ConvexMonotoneInterpolation::new(
      x,
      y,
      self.quadraticity,
      self.monotonicity,
      self.force_positive,
      flat_final_period=length != final_size,
    ).as_interpolation()
  } else {
    let previous_implementation = previous_interpolation.convex_monotone_implementation()
    ConvexMonotoneInterpolation::new(
      x,
      y,
      self.quadraticity,
      self.monotonicity,
      self.force_positive,
      flat_final_period=length != final_size,
      pre_existing_helpers=previous_implementation.get_existing_helpers(),
    ).as_interpolation()
  }
}
