// Ported from QuantLib v1.44 ql/experimental/finitedifferences/dynprogvppintrinsicvalueengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/dynprogvppintrinsicvalueengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
priv struct VppSparkSpreadPrice {
  heat_rate : Double
  fuel_prices : Array[Double]
  power_prices : Array[Double]
}

///|
impl @models.FdmInnerValueCalculator for VppSparkSpreadPrice with fn innerValue(
  self,
  _iter,
  t,
) raise {
  let i = t.to_int()
  @base.ql_require(i >= 0 && i < self.power_prices.length(), "invalid time")
  self.power_prices[i] - self.heat_rate * self.fuel_prices[i]
}

///|
impl @models.FdmInnerValueCalculator for VppSparkSpreadPrice with fn avgInnerValue(
  self,
  iter,
  t,
) raise {
  @models.FdmInnerValueCalculator::innerValue(self, iter, t)
}

///|
priv struct VppFuelPrice {
  fuel_prices : Array[Double]
}

///|
impl @models.FdmInnerValueCalculator for VppFuelPrice with fn innerValue(
  self,
  _iter,
  t,
) raise {
  let i = t.to_int()
  @base.ql_require(i >= 0 && i < self.fuel_prices.length(), "invalid time")
  self.fuel_prices[i]
}

///|
impl @models.FdmInnerValueCalculator for VppFuelPrice with fn avgInnerValue(
  self,
  iter,
  t,
) raise {
  @models.FdmInnerValueCalculator::innerValue(self, iter, t)
}

///|
/// Intrinsic-value engine for virtual power plant swing options.
pub struct DynProgVPPIntrinsicValueEngine {
  priv engine : @valuation.GenericEngine[
    VanillaVPPOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  priv fuel_prices : Array[Double]
  priv power_prices : Array[Double]
  priv fuel_cost_addon : Double
  priv r_ts : &@yield.YieldTermStructure
}

///|
pub fn DynProgVPPIntrinsicValueEngine::new(
  fuel_prices : Array[Double],
  power_prices : Array[Double],
  fuel_cost_addon : Double,
  r_ts : &@yield.YieldTermStructure,
) -> DynProgVPPIntrinsicValueEngine {
  {
    engine: @valuation.GenericEngine::new(
      VanillaVPPOptionArguments::new(),
      @instruments.MultiAssetOptionResults::new(),
    ),
    fuel_prices: fuel_prices.copy(),
    power_prices: power_prices.copy(),
    fuel_cost_addon,
    r_ts,
  }
}

///|
pub fn DynProgVPPIntrinsicValueEngine::calculate(
  self : DynProgVPPIntrinsicValueEngine,
) -> Unit raise @base.QlError {
  let arguments = self.engine.get_arguments()
  let fuel_price : &@models.FdmInnerValueCalculator = VppFuelPrice::{
    fuel_prices: self.fuel_prices,
  }
  let spark_spread_price : &@models.FdmInnerValueCalculator = VppSparkSpreadPrice::{
    heat_rate: arguments.heatRate.unwrap_or(@base.null()),
    fuel_prices: self.fuel_prices,
    power_prices: self.power_prices,
  }
  let factory = FdmVPPStepConditionFactory::new(arguments)
  let state_mesher = factory.stateMesher()
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(state_mesher)
  let mesh : FdmVPPStepConditionMesher = { stateDirection: 0, mesher, }
  let step_condition = factory.build(
    mesh,
    self.fuel_cost_addon,
    fuel_price,
    spark_spread_price,
  )
  let state_count = @grid.FdmMesher::layout(mesher).dim()[0]
  let state = @linear_algebra.QlArray::new(state_count)
  let mut j = self.power_prices.length()
  while j > 0 {
    j = j - 1
    @base.ql_wrap(fn() raise {
      FdmVPPStepCondition::applyTo(step_condition, state, j.to_double())
    })
  }
  let value = @base.ql_wrap(fn() raise {
    FdmVPPStepCondition::maxValue(step_condition, state)
  })
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for DynProgVPPIntrinsicValueEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for DynProgVPPIntrinsicValueEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for DynProgVPPIntrinsicValueEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl VanillaVPPOptionEngine for DynProgVPPIntrinsicValueEngine with fn core(
  self,
) {
  self.engine
}
