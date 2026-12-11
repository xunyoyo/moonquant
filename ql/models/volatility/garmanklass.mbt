// Ported from QuantLib v1.44 ql/models/volatility/garmanklass.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang

///|
/// Shared annualization state for Garman-Klass estimators.
pub struct GarmanKlassAbstractBase {
  year_fraction_ : Double
}

///|
pub fn GarmanKlassAbstractBase::new(
  year_fraction : Double,
) -> GarmanKlassAbstractBase {
  { year_fraction_: year_fraction, }
}

///|
/// Returns the annualization fraction. This field is protected in C++.
pub fn GarmanKlassAbstractBase::year_fraction(
  self : GarmanKlassAbstractBase,
) -> Double {
  self.year_fraction_
}

///|
/// Abstract point estimator. `calculate_point` corresponds to the protected
/// virtual hook in the C++ base class.
pub(open) trait GarmanKlassAbstract {
  fn base(Self) -> GarmanKlassAbstractBase
  fn calculate_point(Self, @fixings.IntervalPrice) -> Double
  fn calculate(Self, @fixings.TimeSeries[@fixings.IntervalPrice]) -> @fixings.TimeSeries[
    Double,
  ] raise = _
}

///|
impl GarmanKlassAbstract with fn calculate(self, quote_series) {
  let year_fraction = self.base().year_fraction()
  let result = @fixings.TimeSeries::new()
  for (date, price) in quote_series.iter() {
    let point = GarmanKlassAbstract::calculate_point(self, price)
    result.set(date, (point.abs() / year_fraction).sqrt())
  }
  result
}

///|
/// Calculates an annualized volatility series from a point formula and the
/// previous close-to-current open movement.
pub struct GarmanKlassOpenClose {
  year_fraction_ : Double
  market_open_fraction_ : Double
  a_ : Double
  calculate_point_ : (@fixings.IntervalPrice) -> Double
}

///|
pub fn GarmanKlassOpenClose::new(
  year_fraction : Double,
  market_open_fraction : Double,
  a : Double,
  calculate_point : (@fixings.IntervalPrice) -> Double,
) -> GarmanKlassOpenClose {
  {
    year_fraction_: year_fraction,
    market_open_fraction_: market_open_fraction,
    a_: a,
    calculate_point_: calculate_point,
  }
}

///|
pub fn GarmanKlassOpenClose::calculate(
  self : GarmanKlassOpenClose,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] {
  let values = quote_series.values()
  let dates = quote_series.dates()
  let result = @fixings.TimeSeries::new()
  for i in 1..<values.length() {
    let previous_close = @core_math.ln(values[i - 1].close())
    let current_open = @core_math.ln(values[i].open())
    let overnight = current_open - previous_close
    let intraday = (self.calculate_point_)(values[i])
    let variance = self.a_ * overnight * overnight / self.market_open_fraction_ +
      (1.0 - self.a_) * intraday / (1.0 - self.market_open_fraction_)
    result.set(dates[i], (variance / self.year_fraction_).sqrt())
  }
  result
}

///|
pub impl GarmanKlassAbstract for GarmanKlassOpenClose with fn base(self) {
  GarmanKlassAbstractBase::new(self.year_fraction_)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassOpenClose with fn calculate_point(
  self,
  price,
) {
  (self.calculate_point_)(price)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassOpenClose with fn calculate(
  self,
  quote_series,
) {
  self.calculate(quote_series)
}

///|
/// Close-to-open log-return estimator.
pub struct GarmanKlassSimpleSigma {
  base_ : GarmanKlassAbstractBase
}

///|
pub fn GarmanKlassSimpleSigma::new(
  year_fraction : Double,
) -> GarmanKlassSimpleSigma {
  { base_: GarmanKlassAbstractBase::new(year_fraction), }
}

///|
pub fn GarmanKlassSimpleSigma::calculate(
  self : GarmanKlassSimpleSigma,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] raise {
  GarmanKlassAbstract::calculate(self, quote_series)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSimpleSigma with fn base(self) {
  self.base_
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSimpleSigma with fn calculate_point(
  _,
  price,
) {
  let close_to_open = @core_math.ln(price.close() / price.open())
  close_to_open * close_to_open
}

///|
/// Garman-Klass sigma estimator including overnight movement.
pub struct GarmanKlassSigma1 {
  estimator_ : GarmanKlassOpenClose
}

///|
pub fn GarmanKlassSigma1::new(
  year_fraction : Double,
  market_open_fraction : Double,
) -> GarmanKlassSigma1 {
  let intraday = (price : @fixings.IntervalPrice) => {
    let close_to_open = @core_math.ln(price.close() / price.open())
    close_to_open * close_to_open
  }
  {
    estimator_: GarmanKlassOpenClose::new(
      year_fraction, market_open_fraction, 0.5, intraday,
    ),
  }
}

///|
pub fn GarmanKlassSigma1::calculate(
  self : GarmanKlassSigma1,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] {
  self.estimator_.calculate(quote_series)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma1 with fn base(self) {
  GarmanKlassAbstractBase::new(self.estimator_.year_fraction_)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma1 with fn calculate_point(
  _,
  price,
) {
  let close_to_open = @core_math.ln(price.close() / price.open())
  close_to_open * close_to_open
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma1 with fn calculate(
  self,
  quote_series,
) {
  self.estimator_.calculate(quote_series)
}

///|
/// Parkinson high-low point estimator.
pub struct ParkinsonSigma {
  base_ : GarmanKlassAbstractBase
}

///|
pub fn ParkinsonSigma::new(year_fraction : Double) -> ParkinsonSigma {
  { base_: GarmanKlassAbstractBase::new(year_fraction), }
}

///|
pub fn ParkinsonSigma::calculate(
  self : ParkinsonSigma,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] raise {
  GarmanKlassAbstract::calculate(self, quote_series)
}

///|
pub impl GarmanKlassAbstract for ParkinsonSigma with fn base(self) {
  self.base_
}

///|
pub impl GarmanKlassAbstract for ParkinsonSigma with fn calculate_point(
  _,
  price,
) {
  let high = @core_math.ln(price.high() / price.open())
  let low = @core_math.ln(price.low() / price.open())
  let range = high - low
  range * range / 4.0 / @core_math.ln(2.0)
}

///|
/// Parkinson estimator including overnight movement.
pub struct GarmanKlassSigma3 {
  estimator_ : GarmanKlassOpenClose
}

///|
pub fn GarmanKlassSigma3::new(
  year_fraction : Double,
  market_open_fraction : Double,
) -> GarmanKlassSigma3 {
  let intraday = (price : @fixings.IntervalPrice) => {
    let high = @core_math.ln(price.high() / price.open())
    let low = @core_math.ln(price.low() / price.open())
    let range = high - low
    range * range / 4.0 / @core_math.ln(2.0)
  }
  {
    estimator_: GarmanKlassOpenClose::new(
      year_fraction, market_open_fraction, 0.17, intraday,
    ),
  }
}

///|
pub fn GarmanKlassSigma3::calculate(
  self : GarmanKlassSigma3,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] {
  self.estimator_.calculate(quote_series)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma3 with fn base(self) {
  GarmanKlassAbstractBase::new(self.estimator_.year_fraction_)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma3 with fn calculate_point(
  _,
  price,
) {
  let high = @core_math.ln(price.high() / price.open())
  let low = @core_math.ln(price.low() / price.open())
  let range = high - low
  range * range / 4.0 / @core_math.ln(2.0)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma3 with fn calculate(
  self,
  quote_series,
) {
  self.estimator_.calculate(quote_series)
}

///|
/// Garman-Klass four-price point estimator.
pub struct GarmanKlassSigma4 {
  base_ : GarmanKlassAbstractBase
}

///|
pub fn GarmanKlassSigma4::new(year_fraction : Double) -> GarmanKlassSigma4 {
  { base_: GarmanKlassAbstractBase::new(year_fraction), }
}

///|
pub fn GarmanKlassSigma4::calculate(
  self : GarmanKlassSigma4,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] raise {
  GarmanKlassAbstract::calculate(self, quote_series)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma4 with fn base(self) {
  self.base_
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma4 with fn calculate_point(
  _,
  price,
) {
  let high = @core_math.ln(price.high() / price.open())
  let low = @core_math.ln(price.low() / price.open())
  let close = @core_math.ln(price.close() / price.open())
  0.511 * (high - low) * (high - low) -
  0.019 * (close * (high + low) - 2.0 * high * low) -
  0.383 * close * close
}

///|
/// Garman-Klass sigma estimator with the Rogers-Satchell correction.
pub struct GarmanKlassSigma5 {
  base_ : GarmanKlassAbstractBase
}

///|
pub fn GarmanKlassSigma5::new(year_fraction : Double) -> GarmanKlassSigma5 {
  { base_: GarmanKlassAbstractBase::new(year_fraction), }
}

///|
pub fn GarmanKlassSigma5::calculate(
  self : GarmanKlassSigma5,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] raise {
  GarmanKlassAbstract::calculate(self, quote_series)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma5 with fn base(self) {
  self.base_
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma5 with fn calculate_point(
  _,
  price,
) {
  let high = @core_math.ln(price.high() / price.open())
  let low = @core_math.ln(price.low() / price.open())
  let close = @core_math.ln(price.close() / price.open())
  0.5 * (high - low) * (high - low) -
  (2.0 * @core_math.ln(2.0) - 1.0) * close * close
}

///|
/// Garman-Klass sigma 6 estimator including overnight movement.
pub struct GarmanKlassSigma6 {
  estimator_ : GarmanKlassOpenClose
}

///|
pub fn GarmanKlassSigma6::new(
  year_fraction : Double,
  market_open_fraction : Double,
) -> GarmanKlassSigma6 {
  let intraday = (price : @fixings.IntervalPrice) => {
    let high = @core_math.ln(price.high() / price.open())
    let low = @core_math.ln(price.low() / price.open())
    let close = @core_math.ln(price.close() / price.open())
    0.511 * (high - low) * (high - low) -
    0.019 * (close * (high + low) - 2.0 * high * low) -
    0.383 * close * close
  }
  {
    estimator_: GarmanKlassOpenClose::new(
      year_fraction, market_open_fraction, 0.012, intraday,
    ),
  }
}

///|
pub fn GarmanKlassSigma6::calculate(
  self : GarmanKlassSigma6,
  quote_series : @fixings.TimeSeries[@fixings.IntervalPrice],
) -> @fixings.TimeSeries[Double] {
  self.estimator_.calculate(quote_series)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma6 with fn base(self) {
  GarmanKlassAbstractBase::new(self.estimator_.year_fraction_)
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma6 with fn calculate_point(
  _,
  price,
) {
  let high = @core_math.ln(price.high() / price.open())
  let low = @core_math.ln(price.low() / price.open())
  let close = @core_math.ln(price.close() / price.open())
  0.511 * (high - low) * (high - low) -
  0.019 * (close * (high + low) - 2.0 * high * low) -
  0.383 * close * close
}

///|
pub impl GarmanKlassAbstract for GarmanKlassSigma6 with fn calculate(
  self,
  quote_series,
) {
  self.estimator_.calculate(quote_series)
}
