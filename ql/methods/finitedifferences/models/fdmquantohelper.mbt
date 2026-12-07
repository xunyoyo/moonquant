// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmquantohelper.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmquantohelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
/// Stores the market data used to calculate a finite-difference quanto adjustment.
pub struct FdmQuantoHelper {
  r_ts_ : &@yield.YieldTermStructure
  f_ts_ : &@yield.YieldTermStructure
  fx_vol_ts_ : &@equityfx.BlackVolTermStructure
  equity_fx_correlation_ : Double
  exch_rate_atm_level_ : Double
  priv node_ : @observe.Node
}

///|
/// Creates a helper from domestic and foreign yield curves and an FX volatility curve.
pub fn FdmQuantoHelper::new(
  r_ts : &@yield.YieldTermStructure,
  f_ts : &@yield.YieldTermStructure,
  fx_vol_ts : &@equityfx.BlackVolTermStructure,
  equity_fx_correlation : Double,
  exch_rate_atm_level : Double,
) -> FdmQuantoHelper {
  {
    r_ts_: r_ts,
    f_ts_: f_ts,
    fx_vol_ts_: fx_vol_ts,
    equity_fx_correlation_: equity_fx_correlation,
    exch_rate_atm_level_: exch_rate_atm_level,
    node_: @observe.Node::new(),
  }
}

///|
/// Returns the domestic yield term structure (`rTS_` in QuantLib).
pub fn FdmQuantoHelper::r_ts(
  self : FdmQuantoHelper,
) -> &@yield.YieldTermStructure {
  self.r_ts_
}

///|
/// Returns the foreign yield term structure (`fTS_` in QuantLib).
pub fn FdmQuantoHelper::f_ts(
  self : FdmQuantoHelper,
) -> &@yield.YieldTermStructure {
  self.f_ts_
}

///|
/// Returns the FX Black volatility term structure (`fxVolTS_` in QuantLib).
pub fn FdmQuantoHelper::fx_vol_ts(
  self : FdmQuantoHelper,
) -> &@equityfx.BlackVolTermStructure {
  self.fx_vol_ts_
}

///|
/// Returns the equity/FX correlation (`equityFxCorrelation_` in QuantLib).
pub fn FdmQuantoHelper::equity_fx_correlation(self : FdmQuantoHelper) -> Double {
  self.equity_fx_correlation_
}

///|
/// Returns the exchange-rate ATM level (`exchRateATMlevel_` in QuantLib).
pub fn FdmQuantoHelper::exch_rate_atm_level(self : FdmQuantoHelper) -> Double {
  self.exch_rate_atm_level_
}

///|
/// Returns the quanto adjustment for one equity volatility.
pub fn FdmQuantoHelper::quanto_adjustment(
  self : FdmQuantoHelper,
  equity_vol : Double,
  t1 : Double,
  t2 : Double,
) -> Double raise @base.QlError {
  let r_domestic = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let r_foreign = @yield.YieldTermStructure::forward_rate_times(
    self.f_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let fx_vol = @equityfx.BlackVolTermStructure::black_forward_vol_time(
    self.fx_vol_ts_,
    t1,
    t2,
    self.exch_rate_atm_level_,
  )
  r_domestic - r_foreign + equity_vol * fx_vol * self.equity_fx_correlation_
}

///|
/// Returns the quanto adjustment for each equity volatility.
pub fn FdmQuantoHelper::quanto_adjustment_array(
  self : FdmQuantoHelper,
  equity_vol : @linear_algebra.QlArray,
  t1 : Double,
  t2 : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  let r_domestic = @yield.YieldTermStructure::forward_rate_times(
    self.r_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let r_foreign = @yield.YieldTermStructure::forward_rate_times(
    self.f_ts_,
    t1,
    t2,
    @curvebase.Continuous,
  ).rate()
  let fx_vol = @equityfx.BlackVolTermStructure::black_forward_vol_time(
    self.fx_vol_ts_,
    t1,
    t2,
    self.exch_rate_atm_level_,
  )
  @linear_algebra.QlArray::from_iter(
    equity_vol
    .iter()
    .map(vol => {
      r_domestic - r_foreign + vol * fx_vol * self.equity_fx_correlation_
    }),
  )
}

///|
pub impl @observe.Observable for FdmQuantoHelper with fn node(self) {
  self.node_
}
