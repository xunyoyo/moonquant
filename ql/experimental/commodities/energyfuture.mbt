// Ported from QuantLib v1.44 ql/experimental/commodities/energyfuture.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/energyfuture.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// State corresponding to the protected members of QuantLib's EnergyFuture.
pub struct EnergyFutureBase {
  energy_commodity_base : EnergyCommodityBase
  buy_sell_ : Int32
  quantity_ : Quantity
  trade_price_ : CommodityUnitCost
  index_ : CommodityIndex
}

///|
pub struct EnergyFuture {
  base_ : EnergyFutureBase
}

///|
pub(open) trait EnergyFutureInstrument: EnergyCommodity {
  fn energy_future_base(Self) -> EnergyFutureBase
  fn index(Self) -> CommodityIndex
  fn tradePrice(Self) -> CommodityUnitCost
}

///|
pub fn EnergyFuture::new(
  buy_sell : Int32,
  quantity : Quantity,
  trade_price : CommodityUnitCost,
  index : CommodityIndex,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
) -> EnergyFuture raise @base.QlError {
  {
    base_: EnergyFutureBase::new(
      buy_sell, quantity, trade_price, index, commodity_type, secondary_costs,
    ),
  }
}

///|
/// Initializes the protected state for derived instruments.
pub fn EnergyFutureBase::new(
  buy_sell : Int32,
  quantity : Quantity,
  trade_price : CommodityUnitCost,
  index : CommodityIndex,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
) -> EnergyFutureBase raise @base.QlError {
  let energy_commodity_base = EnergyCommodityBase::new(
    commodity_type, secondary_costs,
  )
  let instrument_base = CommodityBase::instrument_base(
    energy_commodity_base.commodity_base(),
  )
  @observe.Node::register_with(
    instrument_base.node(),
    @observe.Observable::node(index),
  )
  {
    energy_commodity_base,
    buy_sell_: buy_sell,
    quantity_: quantity.positive(),
    trade_price_: trade_price,
    index_: index,
  }
}

///|
pub fn EnergyFuture::isExpired(_self : EnergyFuture) -> Bool {
  false
}

///|
pub fn EnergyFuture::quantity(self : EnergyFuture) -> Quantity {
  self.base_.quantity_.positive()
}

///|
pub fn EnergyFuture::tradePrice(self : EnergyFuture) -> CommodityUnitCost {
  self.base_.trade_price_
}

///|
pub fn EnergyFuture::index(self : EnergyFuture) -> CommodityIndex {
  self.base_.index_
}

///|
pub impl EnergyFutureInstrument for EnergyFuture with fn energy_future_base(
  self,
) {
  self.base_
}

///|
pub impl EnergyCommodity for EnergyFuture with fn energy_commodity_base(self) {
  self.base_.energy_commodity_base
}

///|
pub impl EnergyCommodity for EnergyFuture with fn quantity(self) raise {
  self.quantity()
}

///|
pub impl EnergyFutureInstrument for EnergyFuture with fn index(self) {
  self.index()
}

///|
pub impl EnergyFutureInstrument for EnergyFuture with fn tradePrice(self) {
  self.tradePrice()
}

///|
pub impl Commodity for EnergyFuture with fn commodity_base(self) {
  self.base_.energy_commodity_base.commodity_base()
}

///|
pub impl @observe.Observable for EnergyFuture with fn node(self) {
  @valuation.InstrumentBase::node(
    Commodity::commodity_base(self).instrument_base(),
  )
}

///|
pub impl @valuation.Instrument for EnergyFuture with fn base(self) {
  Commodity::commodity_base(self).instrument_base()
}

///|
pub impl @valuation.Instrument for EnergyFuture with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for EnergyFuture with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}

///|
/// C++ protected calculation available to derived futures.
pub fn EnergyFutureBase::perform_calculations(
  self : EnergyFutureBase,
) -> Unit raise @base.QlError {
  let base = self.energy_commodity_base
  let commodity_base = base.commodity_base()
  let instrument = commodity_base.instrument_base()
  instrument.set_results(@valuation.InstrumentResults::new(value=0.0))
  let quantity = self.quantity_
  let trade_price = self.trade_price_
  let index = self.index_
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let settings = CommoditySettings::instance()
  let base_currency = settings.currency()
  let base_unit_of_measure = settings.unitOfMeasure()

  let quantity_uom_factor = base.calculateUomConversionFactor(
      quantity.commodityType(),
      base_unit_of_measure,
      quantity.unitOfMeasure(),
    ) *
    index.lotQuantity()
  let index_uom_factor = base.calculateUomConversionFactor(
    index.commodityType(),
    index.unitOfMeasure(),
    base_unit_of_measure,
  )
  let trade_uom_factor = base.calculateUomConversionFactor(
    quantity.commodityType(),
    trade_price.unitOfMeasure(),
    base_unit_of_measure,
  )
  let trade_fx_factor = base.calculateFxConversionFactor(
    trade_price.amount().currency(),
    base_currency,
    evaluation_date,
  )
  let index_fx_factor = base.calculateFxConversionFactor(
    index.currency(),
    base_currency,
    evaluation_date,
  )

  let last_quote_date = index.lastQuoteDate()
  let quote_value = if last_quote_date >= evaluation_date.sub_days(1) {
    index.fixing(evaluation_date)
  } else {
    let forward_price = index.forwardPrice(evaluation_date)
    let curve_name = match index.forwardCurve() {
      Some(curve) => curve.name()
      None => ""
    }
    CommodityBase::add_pricing_error(
      commodity_base,
      Warning,
      "curve [" +
      index.name() +
      "] has last quote date of " +
      Show::to_string(@time.iso_date(last_quote_date)) +
      " using forward price from [" +
      curve_name +
      "]",
    )
    forward_price
  }
  @base.ql_require(
    !@base.is_null(quote_value),
    "missing quote for [" + index.name() + "]",
  )

  let trade_price_value = trade_price.amount().value() *
    trade_uom_factor *
    trade_fx_factor
  let quote_price_value = quote_value * index_uom_factor * index_fx_factor
  let quantity_amount = quantity.amount() * quantity_uom_factor
  let mut npv = (quote_price_value - trade_price_value) *
    quantity_amount *
    index.lotQuantity() *
    self.buy_sell_.to_double()

  instrument.set_npv(npv)
  base.calculateSecondaryCostAmounts(
    quantity.commodityType(),
    quantity.amount(),
    evaluation_date,
  )
  for _, amount in commodity_base.secondary_cost_amounts().iter2() {
    npv -= amount.value()
  }
  instrument.set_npv(npv)
}
