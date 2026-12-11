// Ported from QuantLib v1.44 ql/termstructures/yield/piecewiseyieldcurve.hpp.
// Ported from QuantLib v1.44 ql/termstructures/localbootstrap.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2008 Simon Ibbotson

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn instruments(
  self,
) {
  BootstrapCurve::instruments(self)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn set_instruments(
  self,
  instruments,
) {
  BootstrapCurve::set_instruments(self, instruments)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn dates(
  self,
) {
  BootstrapCurve::dates(self)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn set_dates(
  self,
  dates,
) {
  self.curve.interpolated().set_max_date(dates[dates.length() - 1])
  BootstrapCurve::set_dates(self, dates)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn times(
  self,
) {
  BootstrapCurve::times(self)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn set_times(
  self,
  times,
) {
  BootstrapCurve::set_times(self, times)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn data(
  self,
) {
  BootstrapCurve::data(self)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn data_buffer(
  self,
) {
  self.curve.interpolated().data()
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn set_data(
  self,
  data,
) {
  BootstrapCurve::set_data(self, data)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn accuracy(
  self,
) {
  BootstrapCurve::accuracy(self)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn interpolation(
  self,
) {
  BootstrapCurve::interpolation(self)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn set_interpolation(
  self,
  interpolation,
) {
  BootstrapCurve::set_interpolation(self, interpolation)
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn interpolator(
  self,
) {
  match self.bootstrap {
    Local(_, interpolator) => interpolator
    _ => abort("local bootstrap interpolator not configured")
  }
}

///|
pub impl @termstructures.LocalBootstrapCurve for PiecewiseYieldCurve with fn traits(
  self,
) {
  let traits : &@termstructures.LocalBootstrapTraits = self
  traits
}

///|
pub impl @termstructures.LocalBootstrapTraits for PiecewiseYieldCurve with fn initial_date(
  self,
  _,
) raise {
  BootstrapTraits::initial_date(BootstrapCurve::traits(self), self)
}

///|
pub impl @termstructures.LocalBootstrapTraits for PiecewiseYieldCurve with fn initial_value(
  self,
  _,
) {
  BootstrapTraits::initial_value(BootstrapCurve::traits(self), self)
}

///|
pub impl @termstructures.LocalBootstrapTraits for PiecewiseYieldCurve with fn guess(
  self,
  index,
  _,
  valid_data,
  first_alive_helper,
) raise @base.QlError {
  BootstrapTraits::guess_checked(
    BootstrapCurve::traits(self),
    index,
    self,
    valid_data,
    first_alive_helper,
  )
}

///|
pub impl @termstructures.LocalBootstrapTraits for PiecewiseYieldCurve with fn update_guess(
  self,
  data,
  value,
  index,
) {
  BootstrapTraits::update_guess(
    BootstrapCurve::traits(self),
    data,
    value,
    index,
  )
}

///|
test "local bootstrap piecewise constructor installs its bootstrapper" {
  let reference_date = @time.Date::new(2024, 1, 2)
  let result = Ok(
    PiecewiseYieldCurve::new_with_local_bootstrap(
      reference_date,
      [],
      @daycounters.Actual360::new().to_day_counter(),
      traits=ForwardRate,
      interpolator=@interpolations.ConvexMonotone::new(),
      bootstrap=@termstructures.LocalBootstrap::new(),
    ),
  ) catch {
    error => Err(error)
  }
  match result {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "not enough instruments: 0 provided, 2 required")
    _ => fail("local bootstrap setup was not called")
  }
}
