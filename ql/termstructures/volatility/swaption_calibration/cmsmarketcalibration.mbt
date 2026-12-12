// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/cmsmarketcalibration.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/cmsmarketcalibration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2006, 2007 Giorgio Facchinetti
// Copyright (C) 2014 Peter Caspers

///|
#derive(Eq)
pub(all) enum CalibrationType {
  OnSpread
  OnPrice
  OnForwardCmsPrice
}

///|
pub(all) struct CmsMarketCalibration {
  mut vol_cube_ : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  mut cms_market_ : CmsMarket
  mut weights_ : @linear_algebra.Matrix
  mut calibration_type_ : CalibrationType
  mut sparse_sabr_parameters_ : @linear_algebra.Matrix
  mut dense_sabr_parameters_ : @linear_algebra.Matrix
  mut browse_cms_market_ : @linear_algebra.Matrix
  priv mut error_ : Double
  priv mut end_criteria_ : @optimization.Type
}

///|
pub fn CmsMarketCalibration::new(
  vol_cube : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  cms_market : CmsMarket,
  weights : @linear_algebra.Matrix,
  calibration_type : CalibrationType,
) -> Self raise @base.QlError {
  let n_lengths = cms_market.swapLengths().length()
  let n_tenors = cms_market.swapTenors().length()
  @base.ql_require(
    weights.rows() == n_lengths,
    "weights number of rows (\{weights.rows()}) must be equal to number of swap lengths (\{n_lengths})",
  )
  @base.ql_require(
    weights.columns() == n_tenors,
    "weights number of columns (\{weights.columns()}) must be equal to number of swap indexes (\{n_tenors})",
  )
  {
    vol_cube_: vol_cube,
    cms_market_: cms_market,
    weights_: weights.copy(),
    calibration_type_: calibration_type,
    sparse_sabr_parameters_: Default::default(),
    dense_sabr_parameters_: Default::default(),
    browse_cms_market_: Default::default(),
    error_: @base.null(),
    end_criteria_: None,
  }
}

///|
pub fn CmsMarketCalibration::error(self : Self) -> Double {
  self.error_
}

///|
pub fn CmsMarketCalibration::endCriteria(self : Self) -> @optimization.Type {
  self.end_criteria_
}

///|
pub fn CmsMarketCalibration::betaTransformInverse(beta : Double) -> Double {
  (-@core_math.ln(beta)).sqrt()
}

///|
pub fn CmsMarketCalibration::betaTransformDirect(y : Double) -> Double {
  let beta = if y.abs() < 10.0 { @core_math.exp(-(y * y)) } else { 0.0 }
  beta.min(0.999999).max(0.000001)
}

///|
pub fn CmsMarketCalibration::reversionTransformInverse(
  reversion : Double,
) -> Double {
  reversion * reversion
}

///|
pub fn CmsMarketCalibration::reversionTransformDirect(y : Double) -> Double {
  y.sqrt()
}

///|
priv enum BetaStructure {
  ConstantBeta
  BetaTermStructure
  ParametricBeta
}

///|
priv struct CmsCalibrationObjective {
  calibration : CmsMarketCalibration
  vol_cube : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  cms_market : CmsMarket
  weights : @linear_algebra.Matrix
  calibration_type : CalibrationType
  beta_structure : BetaStructure
  fixed_reversion : Double?
}

///|
fn require_sabr_cube(
  handle : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
) -> @swaption_cube.SabrSwaptionVolatilityCube raise @base.QlError {
  match @swaption_cube.as_sabr_swaption_volatility_cube(handle.get()) {
    Some(cube) => cube
    None =>
      @base.ql_fail("CMS calibration requires a SABR swaption volatility cube")
  }
}

///|
fn CmsCalibrationObjective::reprice(
  self : Self,
  x : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let tenors = self.cms_market.swapTenors()
  let lengths = self.cms_market.swapLengths()
  let n_tenors = tenors.length()
  let n_lengths = lengths.length()
  let free_reversion = if self.fixed_reversion is None { 1 } else { 0 }
  let (beta_count, dimension) = match self.beta_structure {
    ConstantBeta => (n_tenors, "nSwapTenors")
    BetaTermStructure => (n_lengths * n_tenors, "(nSwapLengths*nSwapTenors)")
    ParametricBeta => (3 * n_tenors, "(nParametricParameters*nSwapTenors)")
  }
  let suffix = if free_reversion == 1 { "+1" } else { "" }
  @base.ql_require(
    x.length() == beta_count + free_reversion,
    "bad calibration guess \{dimension}\{suffix} != x.size()",
  )
  let cube = require_sabr_cube(self.vol_cube)
  for i, tenor in tenors {
    match self.beta_structure {
      ConstantBeta =>
        cube.recalibration(
          CmsMarketCalibration::betaTransformDirect(x[i]),
          tenor,
        )
      BetaTermStructure => {
        let beta = Array::makei(n_lengths, j => {
          CmsMarketCalibration::betaTransformDirect(x[i * n_lengths + j])
        })
        cube.recalibration_with_tenors(lengths, beta, tenor)
      }
      ParametricBeta => {
        let beta_inf = CmsMarketCalibration::betaTransformDirect(x[3 * i])
        let beta_0 = CmsMarketCalibration::betaTransformDirect(x[3 * i + 1])
        let decay = x[3 * i + 2] * x[3 * i + 2]
        let beta = lengths.map(length => {
          let vol = self.calibration.vol_cube_.get()
          let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
            vol, length,
          )
          let time = @curvebase.TermStructure::time_from_reference(vol, date)
          beta_inf + (beta_0 - beta_inf) * @core_math.exp(-decay * time)
        })
        cube.recalibration_with_tenors(lengths, beta, tenor)
      }
    }
  }
  let reversion = match self.fixed_reversion {
    Some(value) if @base.is_null(value) => value
    Some(value) => CmsMarketCalibration::reversionTransformDirect(value)
    None => CmsMarketCalibration::reversionTransformDirect(x[beta_count])
  }
  self.cms_market.reprice(self.vol_cube, reversion)
}

///|
impl @optimization.CostFunction for CmsCalibrationObjective with fn value(
  self,
  x,
) {
  self.reprice(x)
  match self.calibration_type {
    OnSpread => self.cms_market.weightedSpreadError(self.weights)
    OnPrice => self.cms_market.weightedSpotNpvError(self.weights)
    OnForwardCmsPrice => self.cms_market.weightedFwdNpvError(self.weights)
  }
}

///|
impl @optimization.CostFunction for CmsCalibrationObjective with fn values(
  self,
  x,
) {
  self.reprice(x)
  match self.calibration_type {
    OnSpread => self.cms_market.weightedSpreadErrors(self.weights)
    OnPrice => self.cms_market.weightedSpotNpvErrors(self.weights)
    OnForwardCmsPrice => self.cms_market.weightedFwdNpvErrors(self.weights)
  }
}

///|
fn CmsMarketCalibration::minimize(
  self : Self,
  end_criteria : @optimization.EndCriteria,
  optimizer : &@optimization.OptimizationMethod,
  initial_value : @linear_algebra.QlArray,
  beta_structure : BetaStructure,
  is_mean_reversion_fixed : Bool,
  mean_reversion_guess : Double,
) -> @linear_algebra.QlArray raise {
  let fixed_reversion = if is_mean_reversion_fixed {
    Some(
      if @base.is_null(mean_reversion_guess) {
        mean_reversion_guess
      } else {
        CmsMarketCalibration::reversionTransformInverse(mean_reversion_guess)
      },
    )
  } else {
    None
  }
  let objective = {
    calibration: self,
    vol_cube: self.vol_cube_,
    cms_market: self.cms_market_,
    weights: self.weights_.copy(),
    calibration_type: self.calibration_type_,
    beta_structure,
    fixed_reversion,
  }
  let problem = @optimization.Problem::new(
    objective,
    @optimization.NoConstraint::new(),
    initial_value~,
  )
  self.end_criteria_ = @optimization.OptimizationMethod::minimize(
    optimizer, problem, end_criteria,
  )
  let result = problem.current_value().copy()
  self.error_ = @optimization.CostFunction::value(objective, result)
  result
}

///|
fn CmsMarketCalibration::store_results(self : Self) -> Unit raise @base.QlError {
  let cube = require_sabr_cube(self.vol_cube_)
  cube.update_after_recalibration()
  self.sparse_sabr_parameters_ = cube.sparse_sabr_parameters()
  self.dense_sabr_parameters_ = cube.dense_sabr_parameters()
  self.browse_cms_market_ = self.cms_market_.browse()
}

///|
/// Calibrates one constant beta per swap tenor.
pub fn CmsMarketCalibration::compute(
  self : Self,
  end_criteria : @optimization.EndCriteria,
  optimizer : &@optimization.OptimizationMethod,
  guess : @linear_algebra.QlArray,
  is_mean_reversion_fixed : Bool,
) -> @linear_algebra.QlArray raise {
  let n_tenors = self.cms_market_.swapTenors().length()
  let has_reversion = guess.length() == n_tenors + 1
  @base.ql_require(
    is_mean_reversion_fixed || has_reversion,
    "if mean reversion is not fixed, a guess must be provided",
  )
  @base.ql_require(
    guess.length() == n_tenors || has_reversion,
    "guess size (\{guess.length()}) must be equal to swap tenors size (\{n_tenors}) or greater by one if mean reversion is given as last element",
  )
  let reversion = if has_reversion { guess[n_tenors] } else { @base.null() }
  let initial = @linear_algebra.QlArray::new(
    n_tenors + (if is_mean_reversion_fixed { 0 } else { 1 }),
  )
  for i in 0..<n_tenors {
    // QuantLib uses the original beta guess when reversion is fixed.
    initial[i] = if is_mean_reversion_fixed {
      guess[i]
    } else {
      CmsMarketCalibration::betaTransformInverse(guess[i])
    }
  }
  if !is_mean_reversion_fixed {
    initial[n_tenors] = CmsMarketCalibration::reversionTransformInverse(
      reversion,
    )
  }
  let solution = self.minimize(
    end_criteria,
    optimizer,
    initial,
    ConstantBeta,
    is_mean_reversion_fixed,
    reversion,
  )
  let result = @linear_algebra.QlArray::new(guess.length())
  for i in 0..<n_tenors {
    result[i] = CmsMarketCalibration::betaTransformDirect(solution[i])
  }
  if has_reversion {
    result[n_tenors] = if is_mean_reversion_fixed {
      reversion
    } else {
      CmsMarketCalibration::reversionTransformDirect(solution[n_tenors])
    }
  }
  self.store_results()
  result
}

///|
fn CmsMarketCalibration::compute_term_structure(
  self : Self,
  end_criteria : @optimization.EndCriteria,
  optimizer : &@optimization.OptimizationMethod,
  guess : @linear_algebra.Matrix,
  is_mean_reversion_fixed : Bool,
  mean_reversion_guess : Double,
  beta_structure : BetaStructure,
) -> @linear_algebra.Matrix raise {
  let n_tenors = self.cms_market_.swapTenors().length()
  let (n_rows, row_type) = if beta_structure is ParametricBeta {
    (3, "parameters")
  } else {
    (self.cms_market_.swapLengths().length(), "swap lengths")
  }
  let has_reversion = !@base.is_null(mean_reversion_guess)
  @base.ql_require(
    is_mean_reversion_fixed || has_reversion,
    "if mean reversion is not fixed, a guess must be provided",
  )
  @base.ql_require(
    n_tenors == guess.columns(),
    "number of swap tenors (\{n_tenors}) must be equal to number of guess columns (\{guess.columns()})",
  )
  @base.ql_require(
    n_rows == guess.rows(),
    "number of \{row_type} (\{n_rows}) must be equal to number of guess rows (\{guess.rows()})",
  )
  let n_params = n_tenors * n_rows
  let initial = @linear_algebra.QlArray::new(
    n_params + (if is_mean_reversion_fixed { 0 } else { 1 }),
  )
  for i in 0..<n_tenors {
    for j in 0..<n_rows {
      let value = guess[(j, i)]
      initial[i * n_rows + j] = if beta_structure is ParametricBeta && j == 2 {
        value.sqrt()
      } else {
        CmsMarketCalibration::betaTransformInverse(value)
      }
    }
  }
  if !is_mean_reversion_fixed {
    initial[n_params] = CmsMarketCalibration::reversionTransformInverse(
      mean_reversion_guess,
    )
  }
  let solution = self.minimize(
    end_criteria, optimizer, initial, beta_structure, is_mean_reversion_fixed, mean_reversion_guess,
  )
  let result = @linear_algebra.Matrix::new(
    n_rows,
    n_tenors + (if has_reversion { 1 } else { 0 }),
  )
  for i in 0..<n_tenors {
    for j in 0..<n_rows {
      let value = solution[i * n_rows + j]
      result[(j, i)] = if beta_structure is ParametricBeta && j == 2 {
        value * value
      } else {
        CmsMarketCalibration::betaTransformDirect(value)
      }
    }
  }
  if has_reversion {
    let reversion = if is_mean_reversion_fixed {
      mean_reversion_guess
    } else {
      CmsMarketCalibration::reversionTransformDirect(solution[n_params])
    }
    for j in 0..<n_rows {
      result[(j, n_tenors)] = reversion
    }
  }
  self.store_results()
  result
}

///|
/// Calibrates one beta per swap length and tenor.
pub fn CmsMarketCalibration::compute_matrix(
  self : Self,
  end_criteria : @optimization.EndCriteria,
  optimizer : &@optimization.OptimizationMethod,
  guess : @linear_algebra.Matrix,
  is_mean_reversion_fixed : Bool,
  mean_reversion_guess~ : Double = @base.null(),
) -> @linear_algebra.Matrix raise {
  self.compute_term_structure(
    end_criteria,
    optimizer,
    guess,
    is_mean_reversion_fixed,
    mean_reversion_guess,
    BetaTermStructure,
  )
}

///|
/// Calibrates betaInf, beta0, and decay for each swap tenor.
pub fn CmsMarketCalibration::computeParametric(
  self : Self,
  end_criteria : @optimization.EndCriteria,
  optimizer : &@optimization.OptimizationMethod,
  guess : @linear_algebra.Matrix,
  is_mean_reversion_fixed : Bool,
  mean_reversion_guess~ : Double = @base.null(),
) -> @linear_algebra.Matrix raise {
  self.compute_term_structure(
    end_criteria,
    optimizer,
    guess,
    is_mean_reversion_fixed,
    mean_reversion_guess,
    ParametricBeta,
  )
}
