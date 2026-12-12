// Ported from QuantLib v1.44 ql/experimental/commodities/commodityindex.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commodityindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// Shared state for commodity indexes. Fields corresponding to C++ protected
/// members are available to concrete commodity index implementations under K0016.
pub struct CommodityIndexBase {
  node : @observe.Node
  name_ : String
  commodity_type_ : CommodityType
  unit_of_measure_ : UnitOfMeasure
  currency_ : @currency.Currency
  calendar_ : @time.Calendar
  lot_quantity_ : Double
  forward_curve_ : CommodityCurve?
  forward_curve_uom_conversion_factor_ : Double
  exchange_contracts_ : ExchangeContracts?
  nearby_offset_ : Int32
}

///|
/// Constructs shared commodity-index state and registers its observers.
pub fn CommodityIndexBase::new(
  name : String,
  commodity_type : CommodityType,
  currency : @currency.Currency,
  unit_of_measure : UnitOfMeasure,
  calendar : @time.Calendar,
  lot_quantity : Double,
  forward_curve : CommodityCurve?,
  exchange_contracts : ExchangeContracts?,
  nearby_offset : Int32,
) -> CommodityIndexBase raise @base.QlError {
  let node = @observe.Node::new()
  node.register_with(@observe.Settings::node())
  node.register_with(@curvebase.IndexManager::instance().notifier(name))
  let conversion_factor = match forward_curve {
    Some(curve) =>
      CommodityPricingHelper::calculateUomConversionFactor(
        commodity_type,
        curve.unitOfMeasure(),
        unit_of_measure,
      )
    None => 1.0
  }
  {
    node,
    name_: name,
    commodity_type_: commodity_type,
    unit_of_measure_: unit_of_measure,
    currency_: currency,
    calendar_: calendar,
    lot_quantity_: lot_quantity,
    forward_curve_: forward_curve,
    forward_curve_uom_conversion_factor_: conversion_factor,
    exchange_contracts_: exchange_contracts,
    nearby_offset_: nearby_offset,
  }
}

///|
/// Base class for commodity indexes.
pub struct CommodityIndex {
  base_ : CommodityIndexBase
}

///|
/// Creates a commodity index with optional forward-curve and contract data.
pub fn CommodityIndex::new(
  name : String,
  commodity_type : CommodityType,
  currency : @currency.Currency,
  unit_of_measure : UnitOfMeasure,
  calendar : @time.Calendar,
  lot_quantity : Double,
  forward_curve : CommodityCurve?,
  exchange_contracts : ExchangeContracts?,
  nearby_offset : Int32,
) -> CommodityIndex raise @base.QlError {
  {
    base_: CommodityIndexBase::new(
      name, commodity_type, currency, unit_of_measure, calendar, lot_quantity, forward_curve,
      exchange_contracts, nearby_offset,
    ),
  }
}

///|
/// Exposes the shared state for derived commodity-index implementations.
pub fn CommodityIndex::base(self : CommodityIndex) -> CommodityIndexBase {
  self.base_
}

///|
/// Returns the index name.
pub fn CommodityIndex::name(self : CommodityIndex) -> String {
  self.base_.name_
}

///|
/// Returns the fixing calendar.
pub fn CommodityIndex::fixingCalendar(self : CommodityIndex) -> @time.Calendar {
  self.base_.calendar_
}

///|
/// Checks whether the date is a business day in the fixing calendar.
pub fn CommodityIndex::isValidFixingDate(
  self : CommodityIndex,
  fixing_date : @time.Date,
) -> Bool raise @base.QlError {
  self.base_.calendar_.is_business_day(fixing_date)
}

///|
/// Returns the stored historical fixing for the date.
pub fn CommodityIndex::fixing(
  self : CommodityIndex,
  fixing_date : @time.Date,
  forecast_todays_fixing~ : Bool = false,
) -> Double raise @base.QlError {
  ignore(forecast_todays_fixing)
  @curvebase.Index::past_fixing(self, fixing_date)
}

///|
/// Returns the commodity type.
pub fn CommodityIndex::commodityType(self : CommodityIndex) -> CommodityType {
  self.base_.commodity_type_
}

///|
/// Returns the index currency.
pub fn CommodityIndex::currency(self : CommodityIndex) -> @currency.Currency {
  self.base_.currency_
}

///|
/// Returns the index unit of measure.
pub fn CommodityIndex::unitOfMeasure(self : CommodityIndex) -> UnitOfMeasure {
  self.base_.unit_of_measure_
}

///|
/// Returns the forward curve, if one was supplied.
pub fn CommodityIndex::forwardCurve(self : CommodityIndex) -> CommodityCurve? {
  self.base_.forward_curve_
}

///|
/// Returns the lot quantity.
pub fn CommodityIndex::lotQuantity(self : CommodityIndex) -> Double {
  self.base_.lot_quantity_
}

///|
/// Returns the forward price converted to the index unit of measure.
pub fn CommodityIndex::forwardPrice(
  self : CommodityIndex,
  date : @time.Date,
) -> Double raise @base.QlError {
  match self.base_.forward_curve_ {
    Some(curve) => {
      let price = curve.price(
        date,
        self.base_.exchange_contracts_,
        self.base_.nearby_offset_,
      ) catch {
        error =>
          @base.ql_fail(
            "error fetching forward price for index " +
            self.base_.name_ +
            ": " +
            @base.QlError::message(error),
          )
      }
      price * self.base_.forward_curve_uom_conversion_factor_
    }
    None => @base.ql_fail("null forward curve for index " + self.base_.name_)
  }
}

///|
/// Returns the last stored fixing date, raising when there are no fixings.
pub fn CommodityIndex::lastQuoteDate(
  self : CommodityIndex,
) -> @time.Date raise @base.QlError {
  @curvebase.Index::time_series(self).last_date()
}

///|
/// Reports whether the index has no historical fixings.
pub fn CommodityIndex::empty(self : CommodityIndex) -> Bool {
  @curvebase.Index::time_series(self).empty()
}

///|
/// Reports whether an assigned forward curve has no quotes.
pub fn CommodityIndex::forwardCurveEmpty(self : CommodityIndex) -> Bool {
  match self.base_.forward_curve_ {
    Some(curve) => curve.empty()
    None => false
  }
}

///|
/// Notifies observers that the index has changed.
pub fn CommodityIndex::update(self : CommodityIndex) -> Unit {
  self.base_.node.touch()
}

///|
pub impl @observe.Observable for CommodityIndex with fn node(self) {
  self.base_.node
}

///|
pub impl @curvebase.Index for CommodityIndex with fn name(self) {
  self.name()
}

///|
pub impl @curvebase.Index for CommodityIndex with fn fixing_calendar(self) {
  self.fixingCalendar()
}

///|
pub impl @curvebase.Index for CommodityIndex with fn is_valid_fixing_date(
  self,
  fixing_date,
) raise @base.QlError {
  self.isValidFixingDate(fixing_date)
}

///|
pub impl @curvebase.Index for CommodityIndex with fn fixing(
  self,
  fixing_date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  self.fixing(fixing_date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for CommodityIndex with fn update(self) {
  self.update()
}
