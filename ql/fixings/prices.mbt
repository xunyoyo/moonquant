// Ported from QuantLib v1.44 ql/prices.hpp.
// Ported from QuantLib v1.44 ql/prices.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Joseph Wang

///|
/// Price classifications used by market data feeds.
#derive(Eq, @debug.Debug)
pub(all) enum PriceType {
  Bid
  Ask
  Last
  Close
  Mid
  MidEquivalent
  MidSafe
}

///|
/// Selects a component of an interval price.
#derive(Eq, @debug.Debug)
pub(all) enum IntervalPriceType {
  Open
  Close
  High
  Low
}

///|
/// Alias for the C++ nested `IntervalPrice::Type` enumeration.
pub type Type = IntervalPriceType

///|
/// Returns the mid price, falling back through bid, ask, last and close.
pub fn mid_equivalent(
  bid : Double,
  ask : Double,
  last : Double,
  close : Double,
) -> Double raise @base.QlError {
  if !@base.is_null(bid) && bid > 0.0 {
    if !@base.is_null(ask) && ask > 0.0 {
      (bid + ask) / 2.0
    } else {
      bid
    }
  } else if !@base.is_null(ask) && ask > 0.0 {
    ask
  } else if !@base.is_null(last) && last > 0.0 {
    last
  } else {
    @base.ql_require(
      !@base.is_null(close) && close > 0.0,
      "all input prices are invalid",
    )
    close
  }
}

///|
/// Returns the mid price when both bid and ask are valid.
pub fn mid_safe(bid : Double, ask : Double) -> Double raise @base.QlError {
  @base.ql_require(!@base.is_null(bid) && bid > 0.0, "invalid bid price")
  @base.ql_require(!@base.is_null(ask) && ask > 0.0, "invalid ask price")
  (bid + ask) / 2.0
}

///|
/// Open, close, high and low values for one observation.
pub struct IntervalPrice {
  priv open_ : Double
  priv close_ : Double
  priv high_ : Double
  priv low_ : Double
}

///|
/// Creates an interval price whose components are all null.
pub fn IntervalPrice::new() -> IntervalPrice {
  let missing = @base.null()
  { open_: missing, close_: missing, high_: missing, low_: missing, }
}

///|
/// Creates an interval price from its components.
pub fn IntervalPrice::from_values(
  open : Double,
  close : Double,
  high : Double,
  low : Double,
) -> IntervalPrice {
  { open_: open, close_: close, high_: high, low_: low, }
}

///|
pub impl @base.QlNull for IntervalPrice with fn ql_null() {
  IntervalPrice::new()
}

///|
pub fn IntervalPrice::open(self : IntervalPrice) -> Double {
  self.open_
}

///|
pub fn IntervalPrice::close(self : IntervalPrice) -> Double {
  self.close_
}

///|
pub fn IntervalPrice::high(self : IntervalPrice) -> Double {
  self.high_
}

///|
pub fn IntervalPrice::low(self : IntervalPrice) -> Double {
  self.low_
}

///|
pub fn IntervalPrice::value(
  self : IntervalPrice,
  component : IntervalPriceType,
) -> Double {
  match component {
    Open => self.open_
    Close => self.close_
    High => self.high_
    Low => self.low_
  }
}

///|
pub fn IntervalPrice::set_value(
  self : IntervalPrice,
  value : Double,
  component : IntervalPriceType,
) -> IntervalPrice {
  match component {
    Open =>
      IntervalPrice::from_values(value, self.close_, self.high_, self.low_)
    Close =>
      IntervalPrice::from_values(self.open_, value, self.high_, self.low_)
    High =>
      IntervalPrice::from_values(self.open_, self.close_, value, self.low_)
    Low =>
      IntervalPrice::from_values(self.open_, self.close_, self.high_, value)
  }
}

///|
pub fn IntervalPrice::set_values(
  _self : IntervalPrice,
  open : Double,
  close : Double,
  high : Double,
  low : Double,
) -> IntervalPrice {
  IntervalPrice::from_values(open, close, high, low)
}

///|
/// Builds a date-indexed series from equally sized component sequences.
pub fn IntervalPrice::make_series(
  dates : ArrayView[@time.Date],
  open : ArrayView[Double],
  close : ArrayView[Double],
  high : ArrayView[Double],
  low : ArrayView[Double],
) -> TimeSeries[IntervalPrice] raise @base.QlError {
  let count = dates.length()
  @base.ql_require(
    open.length() == count &&
    close.length() == count &&
    high.length() == count &&
    low.length() == count,
    "size mismatch",
  )
  let series = TimeSeries::new()
  for i in 0..<count {
    series.set(
      dates[i],
      IntervalPrice::from_values(open[i], close[i], high[i], low[i]),
    )
  }
  series
}

///|
/// Extracts a component in ascending date order.
pub fn IntervalPrice::extract_values(
  series : TimeSeries[IntervalPrice],
  component : IntervalPriceType,
) -> Array[Double] {
  series.values().map(price => price.value(component))
}

///|
/// Extracts a component as a date-indexed real-valued series.
pub fn IntervalPrice::extract_component(
  series : TimeSeries[IntervalPrice],
  component : IntervalPriceType,
) -> TimeSeries[Double] {
  TimeSeries::from_dates(
    series.dates(),
    IntervalPrice::extract_values(series, component),
  )
}
