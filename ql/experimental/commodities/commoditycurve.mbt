// Ported from QuantLib v1.44 ql/experimental/commodities/commoditycurve.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commoditycurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// Commodity term structure with forward-flat interpolation.
pub struct CommodityCurve {
  priv base_ : @curvebase.TermStructureBase
  priv name_ : String
  priv commodity_type_ : CommodityType
  priv unit_of_measure_ : UnitOfMeasure
  priv currency_ : @currency.Currency
  priv mut dates_ : Array[@time.Date]
  priv mut times_ : Array[Double]
  priv mut data_ : Array[Double]
  priv mut interpolation_ : @interpolations.Interpolation
  priv interpolator_ : @interpolations.InterpolationFactory
  priv mut basis_of_curve_ : CommodityCurve?
  priv mut basis_of_curve_uom_conversion_factor_ : Double
}

///|
fn commodity_curve_interpolator() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, prices, update) => {
    @interpolations.ForwardFlat::interpolate(times, prices, update~)
  })
}

///|
fn commodity_curve_day_counter(
  day_counter : @time.DayCounter?,
) -> @time.DayCounter {
  day_counter.unwrap_or(@daycounters.Actual365Fixed::new().to_day_counter())
}

///|
/// Creates a curve from date and price samples.
pub fn CommodityCurve::new(
  name : String,
  commodity_type : CommodityType,
  currency : @currency.Currency,
  unit_of_measure : UnitOfMeasure,
  calendar : @time.Calendar,
  dates : Array[@time.Date],
  prices : Array[Double],
  day_counter? : @time.DayCounter,
) -> CommodityCurve raise @base.QlError {
  @base.ql_require(dates.length() > 1, "too few dates")
  @base.ql_require(
    prices.length() == dates.length(),
    "dates/prices count mismatch",
  )
  let day_counter = commodity_curve_day_counter(day_counter)
  let times = Array::make(dates.length(), 0.0)
  for i in 1..<dates.length() {
    @base.ql_require(
      dates[i] > dates[i - 1],
      "invalid date ({dates[i]}, vs {dates[i - 1]})",
    )
    times[i] = day_counter.year_fraction(dates[0], dates[i])
  }
  let interpolation = @interpolations.ForwardFlat::interpolate(times, prices)
  interpolation.update()
  {
    base_: @curvebase.TermStructureBase::with_reference_date(
      dates[0],
      calendar~,
      day_counter~,
    ),
    name_: name,
    commodity_type_: commodity_type,
    unit_of_measure_: unit_of_measure,
    currency_: currency,
    dates_: dates.copy(),
    times_: times,
    data_: prices.copy(),
    interpolation_: interpolation,
    interpolator_: commodity_curve_interpolator(),
    basis_of_curve_: None,
    basis_of_curve_uom_conversion_factor_: 1.0,
  }
}

///|
/// Creates an empty curve with a moving reference date and zero settlement days.
pub fn CommodityCurve::with_reference_date(
  name : String,
  commodity_type : CommodityType,
  currency : @currency.Currency,
  unit_of_measure : UnitOfMeasure,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
) -> CommodityCurve raise @base.QlError {
  let day_counter = commodity_curve_day_counter(day_counter)
  {
    base_: @curvebase.TermStructureBase::with_settlement_days(
      0,
      calendar,
      day_counter~,
    ),
    name_: name,
    commodity_type_: commodity_type,
    unit_of_measure_: unit_of_measure,
    currency_: currency,
    dates_: [],
    times_: [],
    data_: [],
    interpolation_: @interpolations.Interpolation::new(),
    interpolator_: commodity_curve_interpolator(),
    basis_of_curve_: None,
    basis_of_curve_uom_conversion_factor_: 1.0,
  }
}

///|
pub fn CommodityCurve::name(self : CommodityCurve) -> String {
  self.name_
}

///|
pub fn CommodityCurve::commodityType(self : CommodityCurve) -> CommodityType {
  self.commodity_type_
}

///|
pub fn CommodityCurve::unitOfMeasure(self : CommodityCurve) -> UnitOfMeasure {
  self.unit_of_measure_
}

///|
pub fn CommodityCurve::currency(self : CommodityCurve) -> @currency.Currency {
  self.currency_
}

///|
pub fn CommodityCurve::maxDate(self : CommodityCurve) -> @time.Date {
  self.dates_[self.dates_.length() - 1]
}

///|
/// Returns a copy of the times, following the const-reference mapping in K0033.
pub fn CommodityCurve::times(self : CommodityCurve) -> Array[Double] {
  self.times_.copy()
}

///|
/// Returns a copy of the dates, following the const-reference mapping in K0033.
pub fn CommodityCurve::dates(self : CommodityCurve) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Returns a copy of the prices, following the const-reference mapping in K0033.
pub fn CommodityCurve::prices(self : CommodityCurve) -> Array[Double] {
  self.data_.copy()
}

///|
pub fn CommodityCurve::nodes(
  self : CommodityCurve,
) -> Array[(@time.Date, Double)] {
  let results = Array::make(self.dates_.length(), (Default::default(), 0.0))
  for i in 0..<self.dates_.length() {
    results[i] = (self.dates_[i], self.data_[i])
  }
  results
}

///|
pub fn CommodityCurve::empty(self : CommodityCurve) -> Bool {
  self.dates_.length() == 0
}

///|
/// Replaces the curve samples with the entries of the supplied date map.
pub fn CommodityCurve::setPrices(
  self : CommodityCurve,
  prices : @sorted_map.SortedMap[@time.Date, Double],
) -> Unit raise @base.QlError {
  @base.ql_require(prices.length() > 1, "too few prices")
  let dates : Array[@time.Date] = []
  let data : Array[Double] = []
  for (date, price) in prices.iter() {
    dates.push(date)
    data.push(price)
  }
  let day_counter = self.base_.day_counter()
  let times = Array::make(dates.length(), 0.0)
  for i in 1..<dates.length() {
    times[i] = day_counter.year_fraction(dates[0], dates[i])
  }
  let interpolation = @interpolations.interpolate_without_update(
    self.interpolator_,
    times,
    data,
  )
  interpolation.update()
  self.dates_ = dates
  self.times_ = times
  self.data_ = data
  self.interpolation_ = interpolation
}

///|
pub fn CommodityCurve::setBasisOfCurve(
  self : CommodityCurve,
  basis_of_curve : CommodityCurve?,
) -> Unit raise @base.QlError {
  match basis_of_curve {
    Some(curve) => {
      let conversion_factor = CommodityPricingHelper::calculateUomConversionFactor(
        self.commodity_type_,
        curve.unit_of_measure_,
        self.unit_of_measure_,
      )
      self.basis_of_curve_ = Some(curve)
      self.basis_of_curve_uom_conversion_factor_ = conversion_factor
    }
    None => {
      self.basis_of_curve_ = None
      self.basis_of_curve_uom_conversion_factor_ = 1.0
    }
  }
}

///|
pub fn CommodityCurve::basisOfCurve(self : CommodityCurve) -> CommodityCurve? {
  self.basis_of_curve_
}

///|
pub fn CommodityCurve::price(
  self : CommodityCurve,
  date : @time.Date,
  exchange_contracts : ExchangeContracts?,
  nearby_offset : Int32,
) -> Double raise @base.QlError {
  let price_date = if nearby_offset > 0 {
    self.underlyingPriceDate(date, exchange_contracts, nearby_offset)
  } else {
    date
  }
  let time = @curvebase.TermStructure::time_from_reference(self, price_date)
  let price_value = self.price_impl(time) catch {
    error =>
      @base.ql_fail(
        "error retrieving price for curve [" +
        self.name_ +
        "]: " +
        @base.QlError::message(error),
      )
  }
  price_value + self.basis_of_price_impl(time)
}

///|
pub fn CommodityCurve::basisOfPrice(
  self : CommodityCurve,
  date : @time.Date,
) -> Double raise @base.QlError {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  self.basis_of_price_impl(time)
}

///|
pub fn CommodityCurve::underlyingPriceDate(
  self : CommodityCurve,
  date : @time.Date,
  exchange_contracts : ExchangeContracts?,
  nearby_offset : Int32,
) -> @time.Date raise @base.QlError {
  @base.ql_require(nearby_offset > 0, "nearby offset must be > 0")
  let contracts = match exchange_contracts {
    Some(contracts) => contracts
    None => @base.ql_fail("exchange contracts not provided")
  }
  let mut found_date : @time.Date? = None
  let mut skipped = 0
  let mut has_nearby = false
  for (contract_date, contract) in contracts.iter() {
    if contract_date >= date {
      has_nearby = true
      if found_date is None {
        if skipped == nearby_offset - 1 {
          found_date = Some(contract.underlying_start_date())
        } else {
          skipped += 1
        }
      }
    }
  }
  match found_date {
    Some(price_date) => price_date
    None => {
      if has_nearby {
        @base.ql_fail(
          "not enough nearby contracts available for curve [" +
          self.name_ +
          "] for date [" +
          Show::to_string(date) +
          "].",
        )
      }
      date
    }
  }
}

///|
pub fn CommodityCurve::basis_of_price_impl(
  self : CommodityCurve,
  time : Double,
) -> Double raise @base.QlError {
  match self.basis_of_curve_ {
    Some(curve) => {
      let basis_price = curve.price_impl(time) catch {
        error =>
          @base.ql_fail(
            "error retrieving price for curve [" +
            self.name_ +
            "]: " +
            @base.QlError::message(error),
          )
      }
      basis_price * self.basis_of_curve_uom_conversion_factor_ +
      curve.basis_of_price_impl(time)
    }
    None => 0.0
  }
}

///|
fn CommodityCurve::price_impl(
  self : CommodityCurve,
  time : Double,
) -> Double raise @base.QlError {
  self.interpolation_.call(time, allow_extrapolation=true)
}

///|
pub impl @observe.Observable for CommodityCurve with fn node(self) {
  self.base_.node
}

///|
pub impl @curvebase.TermStructure for CommodityCurve with fn base(self) {
  self.base_
}

///|
pub impl @curvebase.TermStructure for CommodityCurve with fn max_date(self) {
  self.maxDate()
}

///|
pub impl Eq for CommodityCurve with fn equal(self, other) {
  self.name_ == other.name_
}

///|
pub impl Show for CommodityCurve with fn output(self, logger) {
  let currency_code = self.currency_.code() catch { _ => "" }
  let unit_code = self.unit_of_measure_.code() catch { _ => "" }
  logger.write_string(
    "[" + self.name_ + "] (" + currency_code + "/" + unit_code + ")",
  )
  match self.basis_of_curve_ {
    Some(curve) => {
      logger.write_string("; basis to (")
      Show::output(curve, logger)
      logger.write_string(")")
    }
    None => ()
  }
}
