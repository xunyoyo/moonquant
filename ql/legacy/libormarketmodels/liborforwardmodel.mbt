// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/liborforwardmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/liborforwardmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// LIBOR forward model with exact cap pricing and Rebonato swaption volatility.
pub struct LiborForwardModel {
  priv calibrated_model : @models.CalibratedModelBase
  // C++ protected state for derived forward models.
  f_ : Array[Double]
  accrual_period_ : Array[Double]
  covar_proxy_ : LfmCovarianceProxy
  process_ : LiborForwardModelProcess
  mut swaption_volatility : @swaption.SwaptionVolatilityMatrix?
}

///|
pub fn LiborForwardModel::new(
  process : LiborForwardModelProcess,
  volatility_model : &LmVolatilityModel,
  correlation_model : &LmCorrelationModel,
) -> Self raise @base.QlError {
  let volatility_parameters = LmVolatilityModel::params(volatility_model)
  let correlation_parameters = LmCorrelationModel::params(correlation_model)
  let calibrated_model = @models.CalibratedModelBase::new(
    volatility_parameters.length() + correlation_parameters.length(),
  )
  let arguments = Array::make(
    volatility_parameters.length() + correlation_parameters.length(),
    @models.Parameter::new(),
  )
  for i in 0..<volatility_parameters.length() {
    arguments[i] = lfm_copy_parameter(volatility_parameters[i])
  }
  for i in 0..<correlation_parameters.length() {
    arguments[volatility_parameters.length() + i] = lfm_copy_parameter(
      correlation_parameters[i],
    )
  }
  calibrated_model.set_arguments(arguments)
  let size = @processes.StochasticProcess::size(process)
  let forward_rates = @processes.StochasticProcess::initial_values(process)
  let accrual_start_times = LiborForwardModelProcess::accrualStartTimes(process)
  let accrual_end_times = LiborForwardModelProcess::accrualEndTimes(process)
  let f = Array::make(size, 0.0)
  let accrual_period = Array::make(size, 0.0)
  for i in 0..<size {
    accrual_period[i] = accrual_end_times[i] - accrual_start_times[i]
    f[i] = 1.0 / (1.0 + accrual_period[i] * forward_rates[i])
  }
  {
    calibrated_model,
    f_: f,
    accrual_period_: accrual_period,
    covar_proxy_: LfmCovarianceProxy::new(volatility_model, correlation_model),
    process_: process,
    swaption_volatility: None,
  }
}

///|
pub impl @observe.Observable for LiborForwardModel with fn node(self) {
  self.calibrated_model.node()
}

///|
pub impl @models.CalibratedModel for LiborForwardModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
pub impl @models.CalibratedModel for LiborForwardModel with fn set_params(
  self,
  params,
) raise {
  self.setParams(params)
}

///|
// QuantLib copies Parameter by value. Share its implementation and constraint,
// while keeping the numeric values independent across calibration and submodels.
fn lfm_copy_parameter(
  parameter : @models.Parameter,
) -> @models.Parameter raise @base.QlError {
  let copy = @base.ql_wrap(() => {
    @models.Parameter::with_implementation(
      parameter.size(),
      parameter.implementation(),
      parameter.constraint(),
    )
  })
  let values = parameter.params()
  for i in 0..<values.length() {
    copy.set_param(i, values[i])
  }
  copy
}

///|
pub fn LiborForwardModel::setParams(
  self : Self,
  params : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let arguments = self.calibrated_model.arguments()
  let mut offset = 0
  for parameter in arguments {
    for i in 0..<parameter.size() {
      @base.ql_require(offset < params.length(), "parameter array too small")
      parameter.set_param(i, params[offset])
      offset += 1
    }
  }
  @base.ql_require(offset == params.length(), "parameter array too big!")
  @models.CalibratedModel::generate_arguments(self)
  self.calibrated_model.node().touch()
  let volatility = self.covar_proxy_.volatilityModel()
  let split = volatility.params().length()
  @base.ql_require(
    split <= arguments.length(),
    "too many volatility parameters",
  )
  volatility.setParams(arguments[:split].map(p => lfm_copy_parameter(p)))
  self.covar_proxy_
  .correlationModel()
  .setParams(arguments[split:].map(p => lfm_copy_parameter(p)))
  self.swaption_volatility = None
}

///|
pub fn LiborForwardModel::discount(
  self : LiborForwardModel,
  time : Double,
) -> Double raise {
  @models.AffineModel::discount(self, time)
}

///|
pub fn LiborForwardModel::discountBond(
  self : LiborForwardModel,
  now : Double,
  maturity : Double,
  factors : @linear_algebra.QlArray,
) -> Double raise {
  @models.AffineModel::discount_bond(self, now, maturity, factors)
}

///|
pub fn LiborForwardModel::discountBondOption(
  self : LiborForwardModel,
  option_type : @valuation.OptionType,
  strike : Double,
  maturity : Double,
  bond_maturity : Double,
) -> Double raise {
  @models.AffineModel::discount_bond_option(
    self, option_type, strike, maturity, bond_maturity,
  )
}

///|
#alias(S_0)
pub fn LiborForwardModel::s_0(
  self : LiborForwardModel,
  alpha : Int32,
  beta : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(alpha < beta, "alpha needs to be smaller than beta")
  let forward_rates = @processes.StochasticProcess::initial_values(
    self.process_,
  )
  let weights = self.w_0(alpha, beta)
  let mut forward = 0.0
  for i in (alpha + 1)..<(beta + 1) {
    forward += weights[i] * forward_rates[i]
  }
  forward
}

///|
/// Weights for a forward swap, protected in QuantLib.
pub fn LiborForwardModel::w_0(
  self : LiborForwardModel,
  alpha : Int32,
  beta : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  @base.ql_require(alpha < beta, "alpha needs to be smaller than beta")
  // Size is unsigned upstream. Bound invalid subscripts before indexing (D0317).
  @base.ql_require(
    alpha >= 0 && beta < self.f_.length(),
    "swap indices outside LFM process",
  )
  let weights = @linear_algebra.QlArray::new(beta + 1)
  let mut sum = 0.0
  for k in (alpha + 1)..<(beta + 1) {
    let mut value = self.accrual_period_[k]
    for j in (alpha + 1)..<(k + 1) {
      value *= self.f_[j]
    }
    sum += value
  }
  for i in (alpha + 1)..<(beta + 1) {
    let mut value = self.accrual_period_[i]
    for j in (alpha + 1)..<(i + 1) {
      value *= self.f_[j]
    }
    weights.set(i, value / sum)
  }
  weights
}

///|
pub impl @models.AffineModel for LiborForwardModel with fn discount(self, time) raise {
  let index = LiborForwardModelProcess::index(self.process_)
  let curve = @indexes.IborIndex::forwarding_term_structure(index).get()
  @yield_curve.YieldTermStructure::discount_time(curve, time)
}

///|
pub impl @models.AffineModel for LiborForwardModel with fn discount_bond(
  self,
  _now,
  maturity,
  _factors,
) raise {
  @models.AffineModel::discount(self, maturity)
}

///|
pub impl @models.AffineModel for LiborForwardModel with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  let accrual_start_times = LiborForwardModelProcess::accrualStartTimes(
    self.process_,
  )
  let accrual_end_times = LiborForwardModelProcess::accrualEndTimes(
    self.process_,
  )
  let size = @processes.StochasticProcess::size(self.process_)
  @base.ql_require(
    accrual_start_times[0] <= maturity &&
    accrual_start_times[size - 1] >= maturity,
    "capet maturity does not fit to the process",
  )
  let mut i = 0
  while i < accrual_start_times.length() && accrual_start_times[i] < maturity {
    i += 1
  }
  @base.ql_require(
    i < size &&
    (maturity - accrual_start_times[i]).abs() < 100.0 * @base.QL_EPSILON &&
    (bond_maturity - accrual_end_times[i]).abs() < 100.0 * @base.QL_EPSILON,
    "irregular fixings are not (yet) supported",
  )
  let tenor = accrual_end_times[i] - accrual_start_times[i]
  let forward = @processes.StochasticProcess::initial_values(self.process_)[i]
  let cap_rate = (1.0 / strike - 1.0) / tenor
  let variance = LfmCovarianceProxy::integrated_covariance_at(
    self.covar_proxy_,
    i,
    i,
    LiborForwardModelProcess::fixingTimes(self.process_)[i],
    @linear_algebra.QlArray::new(0),
  )
  let index = LiborForwardModelProcess::index(self.process_)
  let discount_factor = @yield_curve.YieldTermStructure::discount_time(
    @indexes.IborIndex::forwarding_term_structure(index).get(),
    bond_maturity,
  )
  let black_type = match option_type {
    @valuation.Put => @valuation.Call
    @valuation.Call => @valuation.Put
  }
  let black = @formulas.black_formula(
    black_type,
    cap_rate,
    forward,
    variance.sqrt(),
  )
  let npv = discount_factor * tenor * black
  npv / (1.0 + cap_rate * tenor)
}

///|
/// Extensible slot for the virtual swaption matrix method in QuantLib.
pub(open) trait LiborForwardModelBehavior: @models.CalibratedModel + @models.AffineModel {
  fn forward_model_base(Self) -> LiborForwardModel
  fn getSwaptionVolatilityMatrix(Self) -> @swaption.SwaptionVolatilityMatrix raise @base.QlError = _
}

///|
impl LiborForwardModelBehavior with fn getSwaptionVolatilityMatrix(self) {
  self.forward_model_base().getSwaptionVolatilityMatrix()
}

///|
pub impl LiborForwardModelBehavior for LiborForwardModel with fn forward_model_base(
  self,
) {
  self
}

///|
/// Assign the protected swaptionVola cache from a derived model.
pub fn LiborForwardModel::set_swaption_volatility(
  self : Self,
  value : @swaption.SwaptionVolatilityMatrix?,
) -> Unit {
  self.swaption_volatility = value
}

///|
pub fn LiborForwardModel::getSwaptionVolatilityMatrix(
  self : LiborForwardModel,
) -> @swaption.SwaptionVolatilityMatrix raise @base.QlError {
  match self.swaption_volatility {
    Some(volatility) => volatility
    None => {
      let index = LiborForwardModelProcess::index(self.process_)
      let fixing_dates = LiborForwardModelProcess::fixingDates(self.process_)
      let size = @processes.StochasticProcess::size(self.process_) / 2
      let exercise_dates = Array::make(size, Default::default())
      let tenors = Array::make(size, @time.Period::new(0, @time.Days))
      for i in 0..<size {
        exercise_dates[i] = fixing_dates[i + 1]
        tenors[i] = @time.Period::multiply(
          @indexes.InterestRateIndex::tenor(index),
          i + 1,
        )
      }
      let volatilities = @linear_algebra.Matrix::new(size, size)
      let forward_rates = @processes.StochasticProcess::initial_values(
        self.process_,
      )
      for k in 0..<size {
        let alpha = k
        let alpha_time = LiborForwardModelProcess::fixingTimes(self.process_)[alpha +
          1]
        let variance = @linear_algebra.Matrix::new(size, size)
        for i in (alpha + 1)..<(k + size + 1) {
          for j in i..<(k + size + 1) {
            let value = LfmCovarianceProxy::integrated_covariance_at(
              self.covar_proxy_,
              i,
              j,
              alpha_time,
              @linear_algebra.QlArray::new(0),
            )
            variance.set((i - alpha - 1, j - alpha - 1), value)
            variance.set((j - alpha - 1, i - alpha - 1), value)
          }
        }
        for l in 1..<(size + 1) {
          let beta = l + k
          let weights = self.w_0(alpha, beta)
          let mut sum = 0.0
          for i in (alpha + 1)..<(beta + 1) {
            for j in (alpha + 1)..<(beta + 1) {
              sum += weights[i] *
                weights[j] *
                forward_rates[i] *
                forward_rates[j] *
                variance[(i - alpha - 1, j - alpha - 1)]
            }
          }
          volatilities.set(
            (k, l - 1),
            (sum / alpha_time).sqrt() / self.s_0(alpha, beta),
          )
        }
      }
      let today = fixing_dates[0]
      let matrix = @swaption.SwaptionVolatilityMatrix::with_option_dates(
        today,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        @time.Following,
        exercise_dates,
        tenors,
        volatilities,
        @indexes.InterestRateIndex::day_counter(index),
      )
      self.swaption_volatility = Some(matrix)
      matrix
    }
  }
}
