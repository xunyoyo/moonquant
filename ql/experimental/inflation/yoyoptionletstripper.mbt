// Ported from QuantLib v1.44 ql/experimental/inflation/yoyoptionletstripper.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// State corresponding to the C++ protected members, shared with derived
/// strippers under K0016.
pub(all) struct YoYOptionletStripperBase {
  mut price_surface_ : &YoYCapFloorTermPriceSurface?
  mut pricer_ : &@inflation_engine.YoYInflationCapFloorEngine?
  mut lag_ : @time.Period
  mut frequency_ : @time.Frequency
  mut index_is_interpolated_ : Bool
}

///|
/// Creates base state for a stripper before initialization.
pub fn YoYOptionletStripperBase::new() -> YoYOptionletStripperBase {
  {
    price_surface_: None,
    pricer_: None,
    lag_: Default::default(),
    frequency_: @time.NoFrequency,
    index_is_interpolated_: false,
  }
}

///|
/// Strips YoY inflation optionlet volatilities from cap/floor price surfaces.
pub(open) trait YoYOptionletStripper {
  fn base(Self) -> YoYOptionletStripperBase
  /// Strips a volatility curve for each strike using the initial slope assumption.
  fn initialize(
    Self,
    &YoYCapFloorTermPriceSurface,
    &@inflation_engine.YoYInflationCapFloorEngine,
    Double,
  ) -> Unit raise
  fn min_strike(Self) -> Double
  fn max_strike(Self) -> Double
  fn strikes(Self) -> Array[Double]
  /// Returns the strikes and their corresponding volatilities at the given date.
  fn slice(Self, @time.Date) -> (Array[Double], Array[Double]) raise @base.QlError
}
