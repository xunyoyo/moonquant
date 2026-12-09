// Ported from QuantLib v1.44 ql/pricingengines/inflation/inflationcapfloorengines.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/inflation/inflationcapfloorengines.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// State for standalone YoY inflation cap/floor engines.
pub struct YoYInflationCapFloorEngineBase {
  priv core : @valuation.GenericEngine[
    @rates_options.YoYInflationCapFloorArguments,
    @valuation.InstrumentResults,
  ]
  priv index_ : @inflation_term.YoYInflationIndex
  priv mut volatility_ : @observe.Handle[
    &@inflation_vol.YoYOptionletVolatilitySurface,
  ]
  priv nominal_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn YoYInflationCapFloorEngineBase::new(
  index : @inflation_term.YoYInflationIndex,
  volatility : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface],
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> YoYInflationCapFloorEngineBase raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @rates_options.YoYInflationCapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(index))
  node.register_with(@observe.Observable::node(volatility))
  node.register_with(@observe.Observable::node(nominal_term_structure))
  {
    core,
    index_: index,
    volatility_: volatility,
    nominal_term_structure_: nominal_term_structure,
  }
}

///|
/// Gives derived engines access to the inherited arguments and results.
pub fn YoYInflationCapFloorEngineBase::core(
  self : YoYInflationCapFloorEngineBase,
) -> @valuation.GenericEngine[
  @rates_options.YoYInflationCapFloorArguments,
  @valuation.InstrumentResults,
] {
  self.core
}

///|
pub fn YoYInflationCapFloorEngineBase::index(
  self : YoYInflationCapFloorEngineBase,
) -> @inflation_term.YoYInflationIndex {
  self.index_
}

///|
pub fn YoYInflationCapFloorEngineBase::volatility(
  self : YoYInflationCapFloorEngineBase,
) -> @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface] {
  self.volatility_
}

///|
pub fn YoYInflationCapFloorEngineBase::nominalTermStructure(
  self : YoYInflationCapFloorEngineBase,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.nominal_term_structure_
}

///|
pub fn YoYInflationCapFloorEngineBase::setVolatility(
  self : YoYInflationCapFloorEngineBase,
  volatility : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface],
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self.core)
  let next = @observe.Observable::node(volatility)
  let previous = @observe.Observable::node(self.volatility_)
  // Check the new dependency before changing the handle or its registration.
  node.register_with(next)
  if !physical_equal(previous, next) {
    ignore(node.unregister_with(previous))
  }
  self.volatility_ = volatility
  @valuation.GenericEngine::update(self.core)
}

///|
/// optionlet_impl corresponds to the protected C++ virtual optionletImpl hook.
pub(open) trait YoYInflationCapFloorEngine: @rates_options.YoYInflationCapFloorEngine {
  fn base(Self) -> YoYInflationCapFloorEngineBase
  fn optionlet_impl(Self, @valuation.OptionType, Double, Double, Double, Double) -> Double raise @base.QlError
  fn index(Self) -> @inflation_term.YoYInflationIndex = _
  fn volatility(Self) -> @observe.Handle[
    &@inflation_vol.YoYOptionletVolatilitySurface,
  ] = _
  fn nominalTermStructure(Self) -> @observe.Handle[&@yield.YieldTermStructure] = _
  fn setVolatility(
    Self,
    @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface],
  ) -> Unit raise @base.QlError = _
  fn calculate_cap_floor(Self) -> Unit raise @base.QlError = _
}

///|
impl YoYInflationCapFloorEngine with fn index(self) {
  self.base().index()
}

///|
impl YoYInflationCapFloorEngine with fn volatility(self) {
  self.base().volatility()
}

///|
impl YoYInflationCapFloorEngine with fn nominalTermStructure(self) {
  self.base().nominalTermStructure()
}

///|
impl YoYInflationCapFloorEngine with fn setVolatility(self, volatility) {
  self.base().setVolatility(volatility)
}

///|
// Delegated to by the inherited AbstractPricingEngine::calculate slot.
impl YoYInflationCapFloorEngine with fn calculate_cap_floor(self) raise @base.QlError {
  let base = self.base()
  let arguments = @valuation.GenericEngine::get_arguments(base.core)
  let results = @valuation.GenericEngine::get_results(base.core)
  let type_ = match arguments.type_ {
    Some(type_) => type_
    None => @base.ql_fail("null cap/floor type")
  }
  let yoy_curve = base.index_.yoy_inflation_term_structure()
  let nominal = base.nominal_term_structure_.get()
  let settlement = @curvebase.TermStructure::reference_date(nominal)
  let n = arguments.start_dates.length()
  let values = Array::make(n, 0.0)
  let std_devs = Array::make(n, 0.0)
  let forwards = Array::make(n, 0.0)
  let mut value = 0.0
  for i in 0..<n {
    let payment_date = arguments.pay_dates[i]
    if payment_date > settlement {
      let discount = arguments.nominals[i] *
        arguments.gearings[i] *
        nominal.discount(payment_date) *
        arguments.accrual_times[i]
      let fixing_date = arguments.fixing_dates[i]
      let forward = @inflation_term.YoYInflationTermStructure::yoy_rate(
        yoy_curve.get(),
        fixing_date,
      )
      forwards[i] = forward
      let volatility = base.volatility_.get()
      let sqrt_time = if fixing_date >
        @inflation_vol.YoYOptionletVolatilitySurface::base_date(volatility) {
        @inflation_vol.YoYOptionletVolatilitySurface::time_from_base(
          volatility, fixing_date,
        ).sqrt()
      } else {
        0.0
      }
      if type_ == @rates_options.Cap || type_ == @rates_options.Collar {
        let strike = arguments.cap_rates[i]
        if sqrt_time > 0.0 {
          std_devs[i] = @inflation_vol.YoYOptionletVolatilitySurface::total_variance(
            volatility,
            fixing_date,
            strike,
            obs_lag=@time.Period::new(0, @time.Days),
          ).sqrt()
        }
        values[i] = self.optionlet_impl(
          @valuation.Call,
          strike,
          forward,
          std_devs[i],
          discount,
        )
      }
      if type_ == @rates_options.Floor || type_ == @rates_options.Collar {
        let strike = arguments.floor_rates[i]
        if sqrt_time > 0.0 {
          std_devs[i] = @inflation_vol.YoYOptionletVolatilitySurface::total_variance(
            volatility,
            fixing_date,
            strike,
            obs_lag=@time.Period::new(0, @time.Days),
          ).sqrt()
        }
        let floorlet = self.optionlet_impl(
          @valuation.Put,
          strike,
          forward,
          std_devs[i],
          discount,
        )
        values[i] = if type_ == @rates_options.Floor {
          floorlet
        } else {
          values[i] - floorlet
        }
      }
      value += values[i]
    }
  }
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  results.additional_results.set("optionletsPrice", @valuation.Vector(values))
  results.additional_results.set(
    "optionletsAtmForward",
    @valuation.Vector(forwards),
  )
  if type_ != @rates_options.Collar {
    results.additional_results.set(
      "optionletsStdDev",
      @valuation.Vector(std_devs),
    )
  }
}

///|
pub struct YoYInflationBlackCapFloorEngine {
  priv base_ : YoYInflationCapFloorEngineBase
}

///|
pub fn YoYInflationBlackCapFloorEngine::new(
  index : @inflation_term.YoYInflationIndex,
  volatility : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface],
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> YoYInflationBlackCapFloorEngine raise @base.QlError {
  {
    base_: YoYInflationCapFloorEngineBase::new(
      index, volatility, nominal_term_structure,
    ),
  }
}

///|
pub struct YoYInflationUnitDisplacedBlackCapFloorEngine {
  priv base_ : YoYInflationCapFloorEngineBase
}

///|
pub fn YoYInflationUnitDisplacedBlackCapFloorEngine::new(
  index : @inflation_term.YoYInflationIndex,
  volatility : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface],
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> YoYInflationUnitDisplacedBlackCapFloorEngine raise @base.QlError {
  {
    base_: YoYInflationCapFloorEngineBase::new(
      index, volatility, nominal_term_structure,
    ),
  }
}

///|
pub struct YoYInflationBachelierCapFloorEngine {
  priv base_ : YoYInflationCapFloorEngineBase
}

///|
pub fn YoYInflationBachelierCapFloorEngine::new(
  index : @inflation_term.YoYInflationIndex,
  volatility : @observe.Handle[&@inflation_vol.YoYOptionletVolatilitySurface],
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> YoYInflationBachelierCapFloorEngine raise @base.QlError {
  {
    base_: YoYInflationCapFloorEngineBase::new(
      index, volatility, nominal_term_structure,
    ),
  }
}

///|
pub impl YoYInflationCapFloorEngine for YoYInflationBlackCapFloorEngine with fn base(
  self,
) {
  self.base_
}

///|
pub impl YoYInflationCapFloorEngine for YoYInflationUnitDisplacedBlackCapFloorEngine with fn base(
  self,
) {
  self.base_
}

///|
pub impl YoYInflationCapFloorEngine for YoYInflationBachelierCapFloorEngine with fn base(
  self,
) {
  self.base_
}

///|
pub impl YoYInflationCapFloorEngine for YoYInflationBlackCapFloorEngine with fn optionlet_impl(
  _,
  option_type,
  strike,
  forward,
  std_dev,
  discount,
) raise @base.QlError {
  @formulas.black_formula(option_type, strike, forward, std_dev, discount~)
}

///|
pub impl YoYInflationCapFloorEngine for YoYInflationUnitDisplacedBlackCapFloorEngine with fn optionlet_impl(
  _,
  option_type,
  strike,
  forward,
  std_dev,
  discount,
) raise @base.QlError {
  @formulas.black_formula(
    option_type,
    strike + 1.0,
    forward + 1.0,
    std_dev,
    discount~,
  )
}

///|
pub impl YoYInflationCapFloorEngine for YoYInflationBachelierCapFloorEngine with fn optionlet_impl(
  _,
  option_type,
  strike,
  forward,
  std_dev,
  discount,
) raise @base.QlError {
  @formulas.bachelier_black_formula(
    option_type,
    strike,
    forward,
    std_dev,
    discount~,
  )
}

///|
pub impl @rates_options.YoYInflationCapFloorEngine for YoYInflationBlackCapFloorEngine with fn core(
  self,
) {
  self.base_.core
}

///|
pub impl @rates_options.YoYInflationCapFloorEngine for YoYInflationUnitDisplacedBlackCapFloorEngine with fn core(
  self,
) {
  self.base_.core
}

///|
pub impl @rates_options.YoYInflationCapFloorEngine for YoYInflationBachelierCapFloorEngine with fn core(
  self,
) {
  self.base_.core
}

///|
pub impl @valuation.AbstractPricingEngine for YoYInflationBlackCapFloorEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.base_.core)
}

///|
pub impl @valuation.AbstractPricingEngine for YoYInflationBlackCapFloorEngine with fn calculate(
  self,
) raise {
  YoYInflationCapFloorEngine::calculate_cap_floor(self)
}

///|
pub impl @valuation.AbstractPricingEngine for YoYInflationUnitDisplacedBlackCapFloorEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.base_.core)
}

///|
pub impl @valuation.AbstractPricingEngine for YoYInflationUnitDisplacedBlackCapFloorEngine with fn calculate(
  self,
) raise {
  YoYInflationCapFloorEngine::calculate_cap_floor(self)
}

///|
pub impl @valuation.AbstractPricingEngine for YoYInflationBachelierCapFloorEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.base_.core)
}

///|
pub impl @valuation.AbstractPricingEngine for YoYInflationBachelierCapFloorEngine with fn calculate(
  self,
) raise {
  YoYInflationCapFloorEngine::calculate_cap_floor(self)
}

///|
pub impl @observe.Observable for YoYInflationBlackCapFloorEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base_.core)
}

///|
pub impl @observe.Observable for YoYInflationUnitDisplacedBlackCapFloorEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base_.core)
}

///|
pub impl @observe.Observable for YoYInflationBachelierCapFloorEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base_.core)
}
