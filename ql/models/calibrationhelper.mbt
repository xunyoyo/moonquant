// Ported from QuantLib v1.44 ql/models/calibrationhelper.hpp.
// Ported from QuantLib v1.44 ql/models/calibrationhelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2015 Peter Caspers

///|
pub(all) enum CalibrationErrorType {
  RelativePriceError
  PriceError
  ImpliedVolError
}

///|
pub(open) trait CalibrationHelper {
  fn calibration_error(Self) -> Double raise
}

///|
pub struct BlackCalibrationHelperBase {
  lazy_base : @observe.LazyObjectBase
  volatility_ : @observe.Handle[&@quotes.Quote]
  mut market_value_ : Double
  mut engine_ : &@valuation.AbstractPricingEngine?
  volatility_type_ : @volatility.VolatilityType
  shift_ : Double
  calibration_error_type_ : CalibrationErrorType
}

///|
pub fn BlackCalibrationHelperBase::new(
  volatility : @observe.Handle[&@quotes.Quote],
  calibration_error_type~ : CalibrationErrorType = RelativePriceError,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
) -> BlackCalibrationHelperBase raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  @observe.Node::register_with(
    lazy_base.node(),
    @observe.Observable::node(volatility),
  )
  {
    lazy_base,
    volatility_: volatility,
    market_value_: 0.0,
    engine_: None,
    volatility_type_: volatility_type,
    shift_: shift,
    calibration_error_type_: calibration_error_type,
  }
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::lazy_base(
  self : BlackCalibrationHelperBase,
) -> @observe.LazyObjectBase {
  self.lazy_base
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::market_value_mut(
  self : BlackCalibrationHelperBase,
) -> Double {
  self.market_value_
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::set_market_value(
  self : BlackCalibrationHelperBase,
  value : Double,
) -> Unit {
  self.market_value_ = value
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::volatility_handle(
  self : BlackCalibrationHelperBase,
) -> @observe.Handle[&@quotes.Quote] {
  self.volatility_
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::error_type(
  self : BlackCalibrationHelperBase,
) -> CalibrationErrorType {
  self.calibration_error_type_
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::volatility_kind(
  self : BlackCalibrationHelperBase,
) -> @volatility.VolatilityType {
  self.volatility_type_
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::shift(
  self : BlackCalibrationHelperBase,
) -> Double {
  self.shift_
}

///|
pub fn BlackCalibrationHelperBase::set_pricing_engine(
  self : BlackCalibrationHelperBase,
  engine : &@valuation.AbstractPricingEngine?,
) -> Unit {
  self.engine_ = engine
}

///|
/// This member is protected in the C++ base class.
pub fn BlackCalibrationHelperBase::pricing_engine(
  self : BlackCalibrationHelperBase,
) -> &@valuation.AbstractPricingEngine? {
  self.engine_
}

///|
/// Abstract interface for liquid Black76 calibration instruments.
pub(open) trait BlackCalibrationHelper: CalibrationHelper + @observe.LazyObjectBehavior {
  fn calibration_error(Self) -> Double raise = _
  fn black_helper_base(Self) -> BlackCalibrationHelperBase
  fn node(Self) -> @observe.Node = _
  fn base(Self) -> @observe.LazyObjectBase = _
  fn perform_calculations(Self) -> Unit raise = _
  fn market_value(Self) -> Double raise = _
  fn volatility(Self) -> @observe.Handle[&@quotes.Quote] = _
  fn volatility_type(Self) -> @volatility.VolatilityType = _
  fn set_pricing_engine(Self, &@valuation.AbstractPricingEngine?) -> Unit = _
  fn implied_volatility(Self, Double, Double, Int32, Double, Double) -> Double raise = _
  fn model_value(Self) -> Double raise
  fn add_times_to(Self, Array[Double]) -> Unit raise
  fn black_price(Self, Double) -> Double raise
}

///|
impl BlackCalibrationHelper with fn base(self) {
  BlackCalibrationHelper::black_helper_base(self).lazy_base()
}

///|
impl BlackCalibrationHelper with fn node(self) {
  @observe.LazyObjectBase::node(BlackCalibrationHelper::base(self))
}

///|
impl BlackCalibrationHelper with fn perform_calculations(self) raise {
  let helper_base = BlackCalibrationHelper::black_helper_base(self)
  let quote = helper_base.volatility_handle().get()
  helper_base.set_market_value(
    BlackCalibrationHelper::black_price(self, quote.value()),
  )
}

///|
impl BlackCalibrationHelper with fn calibration_error(self) raise {
  let helper_base = BlackCalibrationHelper::black_helper_base(self)
  match helper_base.error_type() {
    RelativePriceError => {
      let first_market_value = BlackCalibrationHelper::market_value(self)
      let model_value = BlackCalibrationHelper::model_value(self)
      let second_market_value = BlackCalibrationHelper::market_value(self)
      let difference = first_market_value - model_value
      (if difference < 0.0 { -difference } else { difference }) /
      second_market_value
    }
    PriceError => {
      let market_value = BlackCalibrationHelper::market_value(self)
      let model_value = BlackCalibrationHelper::model_value(self)
      market_value - model_value
    }
    ImpliedVolError => {
      let minimum_volatility = match helper_base.volatility_kind() {
        @volatility.ShiftedLognormal => 0.0010
        @volatility.Normal => 0.00005
      }
      let maximum_volatility = match helper_base.volatility_kind() {
        @volatility.ShiftedLognormal => 10.0
        @volatility.Normal => 0.50
      }
      let lower_price = BlackCalibrationHelper::black_price(
        self, minimum_volatility,
      )
      let upper_price = BlackCalibrationHelper::black_price(
        self, maximum_volatility,
      )
      let model_value = BlackCalibrationHelper::model_value(self)
      let implied_volatility = if model_value <= lower_price {
        minimum_volatility
      } else if model_value >= upper_price {
        maximum_volatility
      } else {
        BlackCalibrationHelper::implied_volatility(
          self, model_value, 1.0e-12, 5000, minimum_volatility, maximum_volatility,
        )
      }
      let quote = helper_base.volatility_handle().get()
      implied_volatility - quote.value()
    }
  }
}

///|
impl BlackCalibrationHelper with fn market_value(self) raise {
  @observe.LazyObjectBehavior::calculate(self)
  BlackCalibrationHelper::black_helper_base(self).market_value_mut()
}

///|
impl BlackCalibrationHelper with fn volatility(self) {
  BlackCalibrationHelper::black_helper_base(self).volatility_handle()
}

///|
impl BlackCalibrationHelper with fn volatility_type(self) {
  BlackCalibrationHelper::black_helper_base(self).volatility_kind()
}

///|
impl BlackCalibrationHelper with fn set_pricing_engine(self, engine) {
  BlackCalibrationHelper::black_helper_base(self).set_pricing_engine(engine)
}

///|
priv struct ImpliedVolatilityFunction {
  helper : &BlackCalibrationHelper
  target_value : Double
}

///|
impl @solvers1d.SolverFunction for ImpliedVolatilityFunction with fn value(
  self,
  volatility,
) raise {
  self.target_value -
  BlackCalibrationHelper::black_price(self.helper, volatility)
}

///|
impl @solvers1d.SolverFunction for ImpliedVolatilityFunction with fn derivative(
  _self,
  _volatility,
) {
  None
}

///|
impl BlackCalibrationHelper with fn implied_volatility(
  self,
  target_value,
  accuracy,
  max_evaluations,
  min_volatility,
  max_volatility,
) raise {
  let quote = BlackCalibrationHelper::black_helper_base(self)
    .volatility_handle()
    .get()
  let guess = quote.value()
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(max_evaluations)
  solver.solve_with_bracket(
    ImpliedVolatilityFunction::{ helper: self, target_value, },
    accuracy,
    guess,
    min_volatility,
    max_volatility,
  )
}
