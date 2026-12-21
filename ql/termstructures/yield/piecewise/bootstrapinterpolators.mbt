// Ported from QuantLib v1.44 ql/termstructures/credit/piecewisedefaultcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2016 Jose Aparicio
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl

///|
/// Selects a standard bootstrap interpolator from another package (D0239).
/// The interpolation factory types themselves have read-only constructors.
/// Parameterized Cubic and LogCubic factories are deferred.
pub(all) enum StandardBootstrapInterpolator {
  Linear
  LogLinear
  BackwardFlat
  ForwardFlat
  ConvexMonotone(@interpolations.ConvexMonotone)
}

///|
pub impl BootstrapInterpolator for StandardBootstrapInterpolator with fn global(
  self,
) {
  match self {
    Linear => @interpolations.LINEAR_GLOBAL
    LogLinear => @interpolations.LOG_LINEAR_GLOBAL
    BackwardFlat => @interpolations.BACKWARD_FLAT_GLOBAL
    ForwardFlat => @interpolations.FORWARD_FLAT_GLOBAL
    ConvexMonotone(_) => @interpolations.CONVEX_MONOTONE_GLOBAL
  }
}

///|
pub impl BootstrapInterpolator for StandardBootstrapInterpolator with fn required_points(
  self,
) {
  match self {
    Linear => @interpolations.LINEAR_REQUIRED_POINTS
    LogLinear => @interpolations.LOG_LINEAR_REQUIRED_POINTS
    BackwardFlat => @interpolations.BACKWARD_FLAT_REQUIRED_POINTS
    ForwardFlat => @interpolations.FORWARD_FLAT_REQUIRED_POINTS
    ConvexMonotone(_) => @interpolations.CONVEX_MONOTONE_REQUIRED_POINTS
  }
}

///|
pub impl BootstrapInterpolator for StandardBootstrapInterpolator with fn factory(
  self,
) {
  @interpolations.InterpolationFactory::with_update_flag(
    (x, y, update) => {
      match self {
        Linear => @interpolations.Linear::interpolate(x, y, update~)
        LogLinear => @interpolations.LogLinear::interpolate(x, y, update~)
        BackwardFlat => @interpolations.BackwardFlat::interpolate(x, y, update~)
        ForwardFlat => @interpolations.ForwardFlat::interpolate(x, y, update~)
        ConvexMonotone(interpolator) => interpolator.interpolate(x, y, update~)
      }
    },
    kind=match self {
      Linear => @interpolations.InterpolationKind::LinearKind
      LogLinear => @interpolations.InterpolationKind::LogLinearKind
      BackwardFlat => @interpolations.InterpolationKind::BackwardFlatKind
      ForwardFlat => @interpolations.InterpolationKind::ForwardFlatKind
      ConvexMonotone(_) => @interpolations.InterpolationKind::ConvexMonotoneKind
    },
  )
}

///|

///|
// QuantLib linearinterpolation.hpp:65.
pub impl BootstrapInterpolator for @interpolations.Linear with fn global(_) {
  @interpolations.LINEAR_GLOBAL
}

///|
pub impl BootstrapInterpolator for @interpolations.Linear with fn required_points(
  _,
) {
  @interpolations.LINEAR_REQUIRED_POINTS
}

///|
pub impl BootstrapInterpolator for @interpolations.Linear with fn factory(_) {
  BootstrapInterpolator::factory(StandardBootstrapInterpolator::Linear)
}

///|
// QuantLib loginterpolation.hpp:66.
pub impl BootstrapInterpolator for @interpolations.LogLinear with fn global(_) {
  @interpolations.LOG_LINEAR_GLOBAL
}

///|
pub impl BootstrapInterpolator for @interpolations.LogLinear with fn required_points(
  _,
) {
  @interpolations.LOG_LINEAR_REQUIRED_POINTS
}

///|
pub impl BootstrapInterpolator for @interpolations.LogLinear with fn factory(_) {
  BootstrapInterpolator::factory(StandardBootstrapInterpolator::LogLinear)
}

///|
// QuantLib backwardflatinterpolation.hpp:64.
pub impl BootstrapInterpolator for @interpolations.BackwardFlat with fn global(
  _,
) {
  @interpolations.BACKWARD_FLAT_GLOBAL
}

///|
pub impl BootstrapInterpolator for @interpolations.BackwardFlat with fn required_points(
  _,
) {
  @interpolations.BACKWARD_FLAT_REQUIRED_POINTS
}

///|
pub impl BootstrapInterpolator for @interpolations.BackwardFlat with fn factory(
  _,
) {
  BootstrapInterpolator::factory(StandardBootstrapInterpolator::BackwardFlat)
}

///|
// QuantLib forwardflatinterpolation.hpp:64.
pub impl BootstrapInterpolator for @interpolations.ForwardFlat with fn global(_) {
  @interpolations.FORWARD_FLAT_GLOBAL
}

///|
pub impl BootstrapInterpolator for @interpolations.ForwardFlat with fn required_points(
  _,
) {
  @interpolations.FORWARD_FLAT_REQUIRED_POINTS
}

///|
pub impl BootstrapInterpolator for @interpolations.ForwardFlat with fn factory(
  _,
) {
  BootstrapInterpolator::factory(StandardBootstrapInterpolator::ForwardFlat)
}
