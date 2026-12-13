// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/sabrswaptionvolatilitycube.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Giorgio Facchinetti
// Copyright (C) 2014, 2015 Peter Caspers
// Copyright (C) 2023 Ignacio Anguita
// Copyright (C) 2026 Aaditya Panikath

///|
/// The model and optimizer settings passed to each smile fit.
pub(all) struct XabrFitSettings {
  vega_weighted : Bool
  end_criteria : @optimization.EndCriteria?
  optimization_method : &@optimization.OptimizationMethod?
  error_accept : Double
  use_max_error : Bool
  max_guesses : Int32
  shift : Double
  volatility_type : @volatility.VolatilityType
}

///|
/// Fitted interpolation and calibration diagnostics returned by an XABR model.
pub(open) trait XabrCubeInterpolation {
  fn update(Self) -> Unit raise @base.QlError
  /// Shares the fitted state with the standard interpolation interface.
  fn as_interpolation(Self) -> @interpolations.Interpolation
  /// Returns fitted alpha, beta, nu and rho, followed by gamma for a
  /// five-parameter model.
  fn parameters(Self) -> Array[Double]
  fn weights(Self) -> @linear_algebra.QlArray
  fn rms_error(Self) -> Double
  fn max_error(Self) -> Double
  fn end_criteria(Self) -> @optimization.Type
}

///|
/// Model customization points for four-parameter SABR and five-parameter models.
pub(open) trait XabrModelTraits {
  /// Supplies the concrete SABR model when this is the SABR specialization.
  fn as_sabr_model(Self) -> SwaptionVolCubeSabrModel? = _
  fn n_params(Self) -> Int32 = _
  fn create_interpolation(
    Self,
    Array[Double],
    Array[Double],
    Double,
    Double,
    Array[Double],
    Array[Bool],
    XabrFitSettings,
  ) -> &XabrCubeInterpolation raise @base.QlError
  fn extract_gamma(Self, &XabrCubeInterpolation) -> Double = _
  fn create_smile_section(
    Self,
    Double,
    Double,
    Array[Double],
    Double,
    @volatility.VolatilityType,
  ) -> &@volatility.SmileSection raise @base.QlError
}

///|
impl XabrModelTraits with fn as_sabr_model(_self) {
  None
}

///|
impl XabrModelTraits with fn n_params(_self) {
  4
}

///|
impl XabrModelTraits with fn extract_gamma(_self, interpolation) {
  XabrCubeInterpolation::parameters(interpolation).get(4).unwrap_or(0.0)
}

///|
/// Uses Hagan SABR interpolation and the parametric SABR smile section.
pub struct SwaptionVolCubeSabrModel(Unit)

///|
pub fn SwaptionVolCubeSabrModel::new() -> SwaptionVolCubeSabrModel {
  SwaptionVolCubeSabrModel(())
}

///|
pub impl XabrModelTraits for SwaptionVolCubeSabrModel with fn as_sabr_model(
  self,
) {
  Some(self)
}

///|
priv struct SabrCubeInterpolation(@parametric.SABRInterpolation)

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn update(self) raise @base.QlError {
  self.0.update()
}

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn as_interpolation(
  self,
) {
  self.0.as_interpolation()
}

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn parameters(self) {
  [self.0.alpha(), self.0.beta(), self.0.nu(), self.0.rho()]
}

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn weights(self) {
  self.0.interpolation_weights()
}

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn rms_error(self) {
  self.0.rms_error()
}

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn max_error(self) {
  self.0.max_error()
}

///|
impl XabrCubeInterpolation for SabrCubeInterpolation with fn end_criteria(self) {
  self.0.end_criteria()
}

///|
pub impl XabrModelTraits for SwaptionVolCubeSabrModel with fn create_interpolation(
  _self,
  strikes,
  volatilities,
  option_time,
  forward,
  parameters,
  fixed,
  settings,
) raise @base.QlError {
  @base.ql_require(
    parameters.length() >= 4 && fixed.length() >= 4,
    "SABR requires four parameters and fixed flags",
  )
  let interpolation = @parametric.SABRInterpolation::new(
    strikes,
    volatilities,
    option_time,
    Ref(forward),
    parameters[0],
    parameters[1],
    parameters[2],
    parameters[3],
    fixed[0],
    fixed[1],
    fixed[2],
    fixed[3],
    vega_weighted=settings.vega_weighted,
    end_criteria?=settings.end_criteria,
    optimization_method?=settings.optimization_method,
    error_accept=settings.error_accept,
    use_max_error=settings.use_max_error,
    max_guesses=settings.max_guesses,
    shift=settings.shift,
    volatility_type=settings.volatility_type,
  )
  SabrCubeInterpolation(interpolation)
}

///|
pub impl XabrModelTraits for SwaptionVolCubeSabrModel with fn create_smile_section(
  _self,
  option_time,
  forward,
  parameters,
  shift,
  volatility_type,
) raise @base.QlError {
  @parametric.SabrSmileSection::with_exercise_time(
    option_time,
    forward,
    parameters,
    shift~,
    volatility_type~,
  )
}

///|
/// Opaque calibration grid corresponding to the private C++ nested Cube type.
/// Protected calibration helpers can return it for use by derived implementations.
pub struct XabrCalibrationCube {
  priv mut option_dates : Array[@time.Date]
  priv mut swap_tenors : Array[@time.Period]
  priv mut option_times : Array[Double]
  priv mut swap_lengths : Array[Double]
  priv mut layers : Array[@linear_algebra.Matrix]
  priv mut interpolators : Array[@interpolations.Interpolation2D]
  priv backward_flat : Bool
}

///|
fn XabrCalibrationCube::new(
  option_dates : Array[@time.Date],
  swap_tenors : Array[@time.Period],
  option_times : Array[Double],
  swap_lengths : Array[Double],
  layer_count : Int32,
  backward_flat~ : Bool = false,
) -> XabrCalibrationCube raise @base.QlError {
  @base.ql_require(
    option_times.length() > 1,
    "Cube::Cube(...): optionTimes.size()<2",
  )
  @base.ql_require(
    swap_lengths.length() > 1,
    "Cube::Cube(...): swapLengths.size()<2",
  )
  @base.ql_require(
    option_dates.length() == option_times.length(),
    "Cube::Cube(...): optionTimes/optionDates mismatch",
  )
  @base.ql_require(
    swap_tenors.length() == swap_lengths.length(),
    "Cube::Cube(...): swapTenors/swapLengths mismatch",
  )
  let layers = Array(capacity=layer_count)
  for _ in 0..<layer_count {
    layers.push(
      @linear_algebra.Matrix::new(option_times.length(), swap_lengths.length()),
    )
  }
  {
    option_dates,
    swap_tenors,
    option_times,
    swap_lengths,
    layers,
    interpolators: [],
    backward_flat,
  }
}

///|
fn XabrCalibrationCube::with_layers(
  self : XabrCalibrationCube,
  layers : Array[@linear_algebra.Matrix],
  backward_flat : Bool,
) -> XabrCalibrationCube {
  { ..self, layers, interpolators: [], backward_flat, }
}

///|
fn XabrCalibrationCube::update_interpolators(
  self : XabrCalibrationCube,
) -> Unit raise @base.QlError {
  self.interpolators = @base.ql_wrap(fn() raise {
    let interpolators = Array(capacity=self.layers.length())
    for i, layer in self.layers {
      let transposed = @linear_algebra.transpose(layer)
      // QuantLib applies backward-flat interpolation through layer 4, including
      // the forward-rate layer in a four-parameter model.
      let raw = if i <= 4 && self.backward_flat {
        @interpolations.BackwardflatLinearInterpolation::new(
          self.option_times,
          self.swap_lengths,
          transposed,
        )
      } else {
        @interpolations.BilinearInterpolation::new(
          self.option_times,
          self.swap_lengths,
          transposed,
        )
      }
      let interpolation = @interpolations.FlatExtrapolator2D::new(raw).as_interpolation()
      interpolation.enable_extrapolation()
      interpolators.push(interpolation)
    }
    interpolators
  })
}

///|
fn XabrCalibrationCube::at(
  self : XabrCalibrationCube,
  option_time : Double,
  swap_length : Double,
) -> Array[Double] raise @base.QlError {
  let values = Array(capacity=self.layers.length())
  for interpolation in self.interpolators {
    values.push(
      @base.ql_wrap(fn() raise { interpolation.call(option_time, swap_length) }),
    )
  }
  values
}

///|
fn XabrCalibrationCube::browse(
  self : XabrCalibrationCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n_options = self.option_times.length()
  let result = @linear_algebra.Matrix::new(
    n_options * self.swap_lengths.length(),
    self.layers.length() + 2,
  )
  for k, swap_length in self.swap_lengths {
    for j, option_time in self.option_times {
      let row = k * n_options + j
      result[(row, 0)] = swap_length
      result[(row, 1)] = option_time
      for layer, points in self.layers {
        result[(row, layer + 2)] = points[(j, k)]
      }
    }
  }
  result
}

///|
fn XabrCalibrationCube::swap_index(
  self : XabrCalibrationCube,
  swap_tenor : @time.Period,
) -> Int32? {
  for k, tenor in self.swap_tenors {
    if tenor == swap_tenor {
      return Some(k)
    }
  }
  None
}

///|
priv struct XabrCubeState {
  guesses : XabrCalibrationCube
  guess_revision : UInt64
  market : XabrCalibrationCube
  atm_calibrated : XabrCalibrationCube
  sparse : XabrCalibrationCube
  dense : XabrCalibrationCube?
}

///|
/// Fits each market smile first and interpolates the resulting model parameters.
/// The SabrSwaptionVolatilityCube alias uses the default SABR model.
#alias(SabrSwaptionVolatilityCube)
pub struct XabrSwaptionVolatilityCube {
  priv cube_ : SwaptionVolatilityCubeBase
  priv mut grid : @swaption.SwaptionVolatilityDiscreteBase
  priv mut grid_reference : @time.Date
  priv model : &XabrModelTraits
  priv is_sabr : Bool
  priv parameters_guess_quotes : Array[Array[@observe.Handle[&@quotes.Quote]]]
  priv guess_node : @observe.Node
  priv is_parameter_fixed : Array[Bool]
  priv is_atm_calibrated : Bool
  priv single_pass_calibration : Bool
  priv end_criteria : @optimization.EndCriteria?
  priv max_error_tolerance : Double
  priv optimization_method : &@optimization.OptimizationMethod?
  priv error_accept : Double
  priv use_max_error : Bool
  priv max_guesses : Int32
  priv backward_flat : Bool
  priv cutoff_strike : Double
  priv volatility_type : @volatility.VolatilityType
  priv mut initial_guesses : (XabrCalibrationCube, UInt64)?
  priv mut state : XabrCubeState?
}

///|
let sabr_swaption_volatility_cube_slot : Ref[SabrSwaptionVolatilityCube?] = Ref(
  None,
)

///|
/// Returns the original SABR specialization behind the volatility structure.
pub fn as_sabr_swaption_volatility_cube(
  structure : &@swaption.SwaptionVolatilityStructure,
) -> SabrSwaptionVolatilityCube? {
  sabr_swaption_volatility_cube_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let cube = sabr_swaption_volatility_cube_slot.val
  sabr_swaption_volatility_cube_slot.val = None
  cube
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn publish_self(
  self,
) {
  publish_swaption_volatility_cube(self)
  if self.is_sabr {
    sabr_swaption_volatility_cube_slot.val = Some(self)
  }
}

///|
pub fn XabrSwaptionVolatilityCube::new(
  atm_vol_structure : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  option_tenors : Array[@time.Period],
  swap_tenors : Array[@time.Period],
  strike_spreads : Array[Double],
  vol_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
  swap_index_base : &@coupons_swaps.SwapIndex,
  short_swap_index_base : &@coupons_swaps.SwapIndex,
  vega_weighted_smile_fit : Bool,
  parameters_guess : Array[Array[@observe.Handle[&@quotes.Quote]]],
  is_parameter_fixed : Array[Bool],
  is_atm_calibrated : Bool,
  end_criteria? : @optimization.EndCriteria,
  max_error_tolerance~ : Double = @base.null(),
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = @base.null(),
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  backward_flat~ : Bool = false,
  cutoff_strike~ : Double = 0.0001,
  single_pass_calibration~ : Bool = false,
  model? : &XabrModelTraits,
) -> XabrSwaptionVolatilityCube raise @base.QlError {
  let cube_ = SwaptionVolatilityCubeBase::new(
    atm_vol_structure, option_tenors, swap_tenors, strike_spreads, vol_spreads, swap_index_base,
    short_swap_index_base, vega_weighted_smile_fit,
  )
  let (model, is_sabr) : (&XabrModelTraits, Bool) = match model {
    Some(model) =>
      match model.as_sabr_model() {
        Some(sabr) => (sabr, true)
        None => (model, false)
      }
    None => (SwaptionVolCubeSabrModel::new(), true)
  }
  let n_params = model.n_params()
  @base.ql_require(
    n_params == 4 || n_params == 5,
    "XABR requires four or five model parameters",
  )
  @base.ql_require(
    is_parameter_fixed.length() == n_params,
    "wrong number of fixed parameter flags",
  )
  @base.ql_require(
    parameters_guess.length() == option_tenors.length() * swap_tenors.length(),
    "wrong number of parameter guess rows",
  )
  for row in parameters_guess {
    @base.ql_require(
      row.length() == n_params,
      "wrong number of parameter guesses",
    )
  }
  let max_error_tolerance = if @base.is_null(max_error_tolerance) {
    if vega_weighted_smile_fit {
      15.0e-4
    } else {
      100.0e-4
    }
  } else {
    max_error_tolerance
  }
  let error_accept = if @base.is_null(error_accept) {
    max_error_tolerance / 5.0
  } else {
    error_accept
  }
  let grid_reference = cube_.reference_date()
  let grid = @swaption.SwaptionVolatilityDiscreteBase::with_reference_date(
    option_tenors,
    swap_tenors,
    grid_reference,
    cube_.calendar(),
    cube_.discrete_.swaption_base().volatility_base().business_day_convention(),
    cube_.day_counter(),
  )
  let self = {
    cube_,
    model,
    is_sabr,
    grid,
    grid_reference,
    parameters_guess_quotes: parameters_guess.map(row => row.copy()),
    guess_node: @observe.Node::new(),
    is_parameter_fixed: is_parameter_fixed.copy(),
    is_atm_calibrated,
    single_pass_calibration,
    end_criteria,
    max_error_tolerance,
    optimization_method,
    error_accept,
    use_max_error,
    max_guesses,
    backward_flat,
    cutoff_strike,
    volatility_type: cube_.volatility_type_checked(),
    initial_guesses: None,
    state: None,
  }
  self.register_with_parameters_guess()
  self.set_parameter_guess()
  self
}

///|
/// Registers parameter-guess handles (protected in QuantLib). K0046 and K0031.
pub fn XabrSwaptionVolatilityCube::register_with_parameters_guess(
  self : XabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  for row in self.parameters_guess_quotes {
    for quote in row {
      self.guess_node.register_with(@observe.Observable::node(quote))
    }
  }
  @observe.Observable::node(self).register_with(self.guess_node)
}

///|
fn XabrSwaptionVolatilityCube::new_market_grid(
  self : XabrSwaptionVolatilityCube,
  layer_count : Int32,
  backward_flat~ : Bool = false,
) -> XabrCalibrationCube raise @base.QlError {
  let grid = self.grid
  XabrCalibrationCube::new(
    grid.option_dates(),
    grid.swap_tenors(),
    grid.option_times(),
    grid.swap_lengths(),
    layer_count,
    backward_flat~,
  )
}

///|
fn XabrSwaptionVolatilityCube::read_parameter_guess(
  self : XabrSwaptionVolatilityCube,
) -> XabrCalibrationCube raise @base.QlError {
  let guesses = self.new_market_grid(
    self.model.n_params(),
    backward_flat=self.backward_flat,
  )
  let n_swaps = guesses.swap_lengths.length()
  for layer, matrix in guesses.layers {
    for j in 0..<guesses.option_times.length() {
      for k in 0..<n_swaps {
        matrix[(j, k)] = @quotes.Quote::value(
          self.parameters_guess_quotes[j * n_swaps + k][layer].get(),
        )
      }
    }
  }
  guesses.update_interpolators()
  guesses
}

///|
/// Refreshes quote-based parameter guesses (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::set_parameter_guess(
  self : XabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  self.refresh_market_grid()
  let guesses = self.read_parameter_guess()
  self.initial_guesses = Some((guesses, self.guess_node.verify()))
  @observe.LazyObjectBehavior::update(self)
}

///|
priv struct AtmAlphaError {
  evaluate : (Double) -> Double raise
}

///|
impl @solvers1d.SolverFunction for AtmAlphaError with fn value(self, alpha) raise {
  (self.evaluate)(alpha)
}

///|
impl @solvers1d.SolverFunction for AtmAlphaError with fn derivative(
  _self,
  _alpha,
) raise {
  None
}

///|
/// Solves for alpha at the quoted ATM volatility (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::calibrated_atm_alpha(
  self : XabrSwaptionVolatilityCube,
  option_time : Double,
  forward : Double,
  atm_vol : Double,
  parameters : Array[Double],
  shift : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    parameters.length() == self.model.n_params(),
    "wrong number of model parameters",
  )
  let parameters = parameters.copy()
  let guess = parameters[0]
  let error : AtmAlphaError = {
    evaluate: fn(alpha) raise {
      parameters[0] = alpha
      let smile = self.model.create_smile_section(
        option_time,
        forward,
        parameters,
        shift,
        self.volatility_type,
      )
      @volatility.SmileSection::volatility(smile, forward) - atm_vol
    },
  }
  let solver = @solvers1d.Brent::new()
  solver.set_lower_bound(@base.QL_EPSILON)
  let step = (0.1 * guess).max(1.0e-6)
  @base.ql_wrap(fn() raise {
    solver.solve_with_step(error, 1.0e-12, guess, step)
  })
}

///|
/// Weighted RMS and maximum smile errors (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::smile_errors(
  self : XabrSwaptionVolatilityCube,
  option_time : Double,
  forward : Double,
  parameters : Array[Double],
  shift : Double,
  strikes : Array[Double],
  volatilities : Array[Double],
  weights : @linear_algebra.QlArray,
) -> (Double, Double) raise @base.QlError {
  let smile = self.model.create_smile_section(
    option_time,
    forward,
    parameters,
    shift,
    self.volatility_type,
  )
  let n = strikes.length()
  @base.ql_require(
    n == volatilities.length() && n == weights.length(),
    "inconsistent smile samples",
  )
  let mut squared_error = 0.0
  let mut max_error = @base.QL_MIN_REAL
  for i, strike in strikes {
    let error = @volatility.SmileSection::volatility(smile, strike) -
      volatilities[i]
    squared_error += error * error * weights[i]
    max_error = max_error.max(error.abs())
  }
  (
    (n.to_double() *
    squared_error /
    (if n == 1 { 1.0 } else { (n - 1).to_double() })).sqrt(),
    max_error,
  )
}

///|
fn xabr_end_criteria_code(criteria : @optimization.Type) -> Double {
  match criteria {
    None => 0.0
    MaxIterations => 1.0
    StationaryPoint => 2.0
    StationaryFunctionValue => 3.0
    StationaryFunctionAccuracy => 4.0
    ZeroGradientNorm => 5.0
    FunctionEpsilonTooSmall => 6.0
    Unknown => 7.0
  }
}

///|
fn XabrSwaptionVolatilityCube::calibrate_point(
  self : XabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
  guesses : XabrCalibrationCube,
  j : Int32,
  k : Int32,
  section : Bool,
) -> Array[Double] raise @base.QlError {
  let option_date = market.option_dates[j]
  let swap_tenor = market.swap_tenors[k]
  let option_time = market.option_times[j]
  let swap_length = market.swap_lengths[k]
  let forward = self.cube_.atm_strike(option_date, swap_tenor)
  let atm = self.cube_.atm_vol_.get()
  let shift = @swaption.SwaptionVolatilityStructure::shift_time_length(
    atm, option_time, swap_length,
  )
  let strikes = []
  let volatilities = []
  for i, spread in self.cube_.strike_spreads_ {
    let strike = forward + spread
    if strike + shift >= self.cutoff_strike {
      strikes.push(strike)
      volatilities.push(market.layers[i][(j, k)])
    }
  }
  let settings : XabrFitSettings = {
    vega_weighted: self.cube_.vega_weighted_smile_fit_,
    end_criteria: self.end_criteria,
    optimization_method: self.optimization_method,
    error_accept: self.error_accept,
    use_max_error: self.use_max_error,
    max_guesses: self.max_guesses,
    shift,
    volatility_type: self.volatility_type,
  }
  let interpolation = self.model.create_interpolation(
    strikes,
    volatilities,
    option_time,
    forward,
    guesses.at(option_time, swap_length),
    self.is_parameter_fixed.copy(),
    settings,
  )
  interpolation.update()
  let calibration_rms = interpolation.rms_error()
  let calibration_max = interpolation.max_error()
  let criteria = interpolation.end_criteria()
  let parameter_count = self.model.n_params()
  let parameters = interpolation.parameters().copy()
  @base.ql_require(
    parameters.length() == parameter_count,
    "XABR interpolation must report all \{parameter_count} fitted model parameters",
  )
  if parameter_count == 5 {
    parameters[4] = self.model.extract_gamma(interpolation)
  }
  let (rms, max_error) = if self.single_pass_calibration &&
    self.is_atm_calibrated {
    let atm_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
      atm,
      option_date,
      swap_tenor,
      forward,
      extrapolate=true,
    )
    parameters[0] = self.calibrated_atm_alpha(
      option_time, forward, atm_vol, parameters, shift,
    )
    self.smile_errors(
      option_time,
      forward,
      parameters,
      shift,
      strikes,
      volatilities,
      interpolation.weights(),
    )
  } else {
    (calibration_rms, calibration_max)
  }
  let selected_error = if self.use_max_error {
    calibration_max
  } else {
    calibration_rms
  }
  let converged = match criteria {
    MaxIterations => false
    _ => true
  }
  if !converged || !(selected_error < self.max_error_tolerance) {
    let scope = if section { "section" } else { "global swaptions" }
    let reason = if !converged {
      "MaxIterations reached"
    } else {
      "error tolerance exceeded"
    }
    let gamma = if parameters.length() >= 5 {
      ", gamma = \{parameters[4]}"
    } else {
      ""
    }
    @base.ql_ensure(
      false,
      "\{scope} calibration failed: \{reason}, option maturity = \{option_date}, swap tenor = \{swap_tenor.format_short()}, rms error = \{calibration_rms}, max error = \{calibration_max}, tolerance = \{self.max_error_tolerance}, alpha = \{parameters[0]}, beta = \{parameters[1]}, nu = \{parameters[2]}, rho = \{parameters[3]}\{gamma}",
    )
  }
  parameters.push(forward)
  parameters.push(rms)
  parameters.push(max_error)
  parameters.push(xabr_end_criteria_code(criteria))
  parameters
}

///|
fn XabrSwaptionVolatilityCube::calibrate_grid(
  self : XabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
  guesses : XabrCalibrationCube,
) -> XabrCalibrationCube raise @base.QlError {
  let result = XabrCalibrationCube::new(
    market.option_dates,
    market.swap_tenors,
    market.option_times,
    market.swap_lengths,
    self.model.n_params() + 4,
    backward_flat=self.backward_flat,
  )
  for j in 0..<market.option_times.length() {
    for k in 0..<market.swap_lengths.length() {
      let values = self.calibrate_point(market, guesses, j, k, false)
      for layer, value in values {
        result.layers[layer][(j, k)] = value
      }
    }
  }
  result.update_interpolators()
  result
}

///|
fn XabrSwaptionVolatilityCube::calibrate_section(
  self : XabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
  parameters : XabrCalibrationCube,
  guesses : XabrCalibrationCube,
  swap_tenor : @time.Period,
) -> XabrCalibrationCube raise @base.QlError {
  let source_index = market.swap_index(swap_tenor)
  @base.ql_require(source_index is Some(_), "swap tenor not found")
  let k = source_index.unwrap()
  let (option_times, option_dates) = xabr_merge_axis(
    market.option_times,
    market.option_dates,
    parameters.option_times,
    parameters.option_dates,
  )
  let length = market.swap_lengths[k]
  let (swap_lengths, swap_tenors) = xabr_merge_axis(
    [length],
    [swap_tenor],
    parameters.swap_lengths,
    parameters.swap_tenors,
  )
  let layer_count = self.model.n_params() + 4
  @base.ql_require(
    parameters.layers.length() == layer_count,
    "wrong number of parameter cube layers",
  )
  let result = XabrCalibrationCube::new(
    option_dates,
    swap_tenors,
    option_times,
    swap_lengths,
    layer_count,
    backward_flat=parameters.backward_flat,
  )
  for j, time in parameters.option_times {
    let row = xabr_lower_bound(option_times, time)
    for c, swap_length in parameters.swap_lengths {
      let column = xabr_lower_bound(swap_lengths, swap_length)
      for layer, points in result.layers {
        points[(row, column)] = parameters.layers[layer][(j, c)]
      }
    }
  }
  let target = xabr_lower_bound(swap_lengths, length)
  for j, time in market.option_times {
    let row = xabr_lower_bound(option_times, time)
    let values = self.calibrate_point(market, guesses, j, k, true)
    for layer, value in values {
      result.layers[layer][(row, target)] = value
    }
  }
  result.update_interpolators()
  result
}

///|
fn xabr_lower_bound(values : Array[Double], value : Double) -> Int32 {
  let mut lower = 0
  let mut upper = values.length()
  while lower < upper {
    let mid = lower + (upper - lower) / 2
    if values[mid] < value {
      lower = mid + 1
    } else {
      upper = mid
    }
  }
  lower
}

///|
fn[T] xabr_merge_axis(
  base_coordinates : Array[Double],
  base_labels : Array[T],
  atm_coordinates : Array[Double],
  atm_labels : Array[T],
) -> (Array[Double], Array[T]) {
  let coordinates = []
  let labels = []
  let mut i = 0
  let mut j = 0
  while i < base_coordinates.length() || j < atm_coordinates.length() {
    if i < base_coordinates.length() &&
      (
        j == atm_coordinates.length() ||
        base_coordinates[i] <= atm_coordinates[j]
      ) {
      if j < atm_coordinates.length() &&
        base_coordinates[i] == atm_coordinates[j] {
        j += 1
      }
      coordinates.push(base_coordinates[i])
      labels.push(base_labels[i])
      i += 1
    } else {
      coordinates.push(atm_coordinates[j])
      labels.push(atm_labels[j])
      j += 1
    }
  }
  (coordinates, labels)
}

///|
fn XabrSwaptionVolatilityCube::make_smile(
  self : XabrSwaptionVolatilityCube,
  option_time : Double,
  swap_length : Double,
  parameters : XabrCalibrationCube,
) -> &@volatility.SmileSection raise @base.QlError {
  let values = parameters.at(option_time, swap_length)
  let n_params = self.model.n_params()
  let forward = values[n_params]
  let shift = @swaption.SwaptionVolatilityStructure::shift_time_length(
    self.cube_.atm_vol_.get(),
    option_time,
    swap_length,
  )
  self.model.create_smile_section(
    option_time,
    forward,
    values[:n_params].to_owned(),
    shift,
    self.volatility_type,
  )
}

///|
fn XabrSwaptionVolatilityCube::sparse_smiles(
  self : XabrSwaptionVolatilityCube,
  sparse : XabrCalibrationCube,
) -> Array[Array[&@volatility.SmileSection]] raise @base.QlError {
  let result = []
  for option_time in sparse.option_times {
    let row = []
    for swap_length in sparse.swap_lengths {
      row.push(self.make_smile(option_time, swap_length, sparse))
    }
    result.push(row)
  }
  result
}

///|
fn XabrSwaptionVolatilityCube::interpolate_spreads(
  self : XabrSwaptionVolatilityCube,
  option_date : @time.Date,
  swap_tenor : @time.Period,
  source : XabrCalibrationCube,
  smiles : Array[Array[&@volatility.SmileSection]]?,
) -> Array[Double] raise @base.QlError {
  let atm = self.cube_.atm_vol_.get()
  let option_time = @curvebase.TermStructure::time_from_reference(
    self, option_date,
  )
  let swap_length = @swaption.SwaptionVolatilityStructure::swap_length_tenor(
    self, swap_tenor,
  )
  let j = (xabr_lower_bound(source.option_times, option_time) - 1).max(0)
  let k = (xabr_lower_bound(source.swap_lengths, swap_length) - 1).max(0)
  if smiles is None {
    @base.ql_require(
      j + 1 < source.option_times.length(),
      "cannot interpolate market spreads at option time \{option_time}",
    )
    @base.ql_require(
      k + 1 < source.swap_lengths.length(),
      "cannot interpolate market spreads at swap length \{swap_length}",
    )
  } else {
    @base.ql_require(
      j + 1 < source.option_times.length(),
      "optionTimesPreviousIndex+1 >= sparseSmiles_.size()",
    )
    @base.ql_require(
      k + 1 < source.swap_lengths.length(),
      "swapLengthsPreviousIndex+1 >= sparseSmiles_[0].size()",
    )
  }
  let option_nodes = [source.option_times[j], source.option_times[j + 1]]
  let swap_nodes = [source.swap_lengths[k], source.swap_lengths[k + 1]]
  let forward = self.cube_.atm_strike(option_date, swap_tenor)
  let shift = @swaption.SwaptionVolatilityStructure::shift_time_length(
    atm, option_time, swap_length,
  )
  let forwards = @linear_algebra.Matrix::new(2, 2)
  let shifts = @linear_algebra.Matrix::new(2, 2)
  let atm_vols = @linear_algebra.Matrix::new(2, 2)
  for r in 0..<2 {
    for c in 0..<2 {
      let date = source.option_dates[j + r]
      let tenor = source.swap_tenors[k + c]
      let local_forward = self.cube_.atm_strike(date, tenor)
      forwards[(r, c)] = local_forward
      shifts[(r, c)] = @swaption.SwaptionVolatilityStructure::shift_time_length(
        atm,
        option_nodes[r],
        swap_nodes[c],
      )
      if smiles is Some(_) {
        atm_vols[(r, c)] = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
          atm, date, tenor, local_forward,
        )
      }
    }
  }
  let spreads = self.cube_.strike_spreads_
  let result = Array(capacity=spreads.length())
  for spread in spreads {
    let strike = (forward + spread).max(self.cutoff_strike - shift)
    let moneyness = (forward + shift) / (strike + shift)
    let spread_vols = @linear_algebra.Matrix::new(2, 2)
    for r in 0..<2 {
      for c in 0..<2 {
        let local_forward = forwards[(r, c)]
        let local_shift = shifts[(r, c)]
        let local_strike = if self.volatility_type == @volatility.Normal {
          local_forward + strike - forward
        } else {
          (local_forward + local_shift) / moneyness - local_shift
        }
        spread_vols[(c, r)] = match smiles {
          Some(smiles) =>
            @volatility.SmileSection::volatility(
              smiles[j + r][k + c],
              local_strike,
            ) -
            atm_vols[(r, c)]
          None => {
            let quotes = self.cube_.vol_spreads_[(j + r) *
              source.swap_lengths.length() +
              k +
              c]
            if spreads.length() == 1 {
              @quotes.Quote::value(quotes[0].get())
            } else {
              let quoted = []
              for quote in quotes {
                quoted.push(@quotes.Quote::value(quote.get()))
              }
              let interpolation = @interpolations.LinearInterpolation::new(
                spreads, quoted,
              )
              interpolation.call(
                local_strike - local_forward,
                allow_extrapolation=true,
              )
            }
          }
        }
      }
    }
    let vol_spread = @base.ql_wrap(fn() raise {
      let raw = @interpolations.BilinearInterpolation::new(
        option_nodes, swap_nodes, spread_vols,
      )
      let interpolation = @interpolations.FlatExtrapolator2D::new(raw).as_interpolation()
      interpolation.enable_extrapolation()
      interpolation.call(option_time, swap_length)
    })
    result.push(vol_spread)
  }
  result
}

///|
fn XabrSwaptionVolatilityCube::fill_grid(
  self : XabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
  sparse : XabrCalibrationCube?,
) -> XabrCalibrationCube raise @base.QlError {
  let atm = self.cube_.atm_vol_.get()
  // QuantLib dynamic_pointer_cast in fillVolatilityCube, K0053.
  let discrete = @swaption.SwaptionVolatilityStructure::as_swaption_volatility_discrete(
    atm,
  )
  @base.ql_require(
    discrete is Some(_),
    "isAtmCalibrated requires an ATM volatility structure derived from SwaptionVolatilityDiscrete (e.g. SwaptionVolatilityMatrix), but the provided atmVolStructure is not",
  )
  let discrete = discrete.unwrap()
  // Trigger the ATM structure's lazy calculation before reading its moving grid.
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(discrete) })
  let (option_times, option_dates) = xabr_merge_axis(
    market.option_times,
    market.option_dates,
    @swaption.SwaptionVolatilityDiscrete::option_times(discrete),
    @swaption.SwaptionVolatilityDiscrete::option_dates(discrete),
  )
  let (swap_lengths, swap_tenors) = xabr_merge_axis(
    market.swap_lengths,
    market.swap_tenors,
    @swaption.SwaptionVolatilityDiscrete::swap_lengths(discrete),
    @swaption.SwaptionVolatilityDiscrete::swap_tenors(discrete),
  )
  let result = XabrCalibrationCube::new(
    option_dates,
    swap_tenors,
    option_times,
    swap_lengths,
    market.layers.length(),
  )
  let (source, smiles) = match sparse {
    Some(sparse) => (sparse, Some(self.sparse_smiles(sparse)))
    None => (market, None)
  }
  let mut market_j = 0
  for j, time in option_times {
    let has_option = market_j < market.option_times.length() &&
      market.option_times[market_j] == time
    let mut market_k = 0
    for k, length in swap_lengths {
      let has_swap = market_k < market.swap_lengths.length() &&
        market.swap_lengths[market_k] == length
      if has_option && has_swap {
        for layer, points in result.layers {
          points[(j, k)] = market.layers[layer][(market_j, market_k)]
        }
      } else {
        let date = option_dates[j]
        let tenor = swap_tenors[k]
        let forward = self.cube_.atm_strike(date, tenor)
        let atm_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
          atm, date, tenor, forward,
        )
        let spread_vols = self.interpolate_spreads(date, tenor, source, smiles)
        for layer, spread in spread_vols {
          result.layers[layer][(j, k)] = atm_vol + spread
        }
      }
      if has_swap {
        market_k += 1
      }
    }
    if has_option {
      market_j += 1
    }
  }
  result.update_interpolators()
  result
}

///|
fn XabrSwaptionVolatilityCube::build_market(
  self : XabrSwaptionVolatilityCube,
) -> XabrCalibrationCube raise @base.QlError {
  let market = self.new_market_grid(self.cube_.n_strikes_)
  let atm = self.cube_.atm_vol_.get()
  for j, date in market.option_dates {
    for k, tenor in market.swap_tenors {
      let forward = self.cube_.atm_strike(date, tenor)
      let atm_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
        atm, date, tenor, forward,
      )
      let row = self.cube_.vol_spreads_[j * market.swap_tenors.length() + k]
      for i, quote in row {
        market.layers[i][(j, k)] = atm_vol + @quotes.Quote::value(quote.get())
      }
    }
  }
  market.update_interpolators()
  market
}

///|
fn XabrSwaptionVolatilityCube::active_guesses(
  self : XabrSwaptionVolatilityCube,
  revision : UInt64,
) -> XabrCalibrationCube raise @base.QlError {
  let cached = match self.initial_guesses {
    Some(_) => self.initial_guesses
    None => self.state.map(state => (state.guesses, state.guess_revision))
  }
  match cached {
    Some((guesses, old_revision)) if revision == old_revision => {
      // Keep an explicit beta recalibration until its quote inputs change.
      let grid = self.grid
      if guesses.option_times == grid.option_times() &&
        guesses.swap_lengths == grid.swap_lengths() {
        guesses
      } else {
        let refreshed = self
          .new_market_grid(
            guesses.layers.length(),
            backward_flat=self.backward_flat,
          )
          .with_layers(guesses.layers, self.backward_flat)
        refreshed.update_interpolators()
        refreshed
      }
    }
    _ => self.read_parameter_guess()
  }
}

///|
/// Rebuilds the market cube and commits the calibrated grids after a successful fit.
pub fn XabrSwaptionVolatilityCube::perform_calculations(
  self : XabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.cube_.n_strikes_ >= 1,
    "too few strikes (0) required are at least 1",
  )
  self.refresh_market_grid()
  let market = self.build_market()
  let guess_revision = self.guess_node.verify()
  let guesses = self.active_guesses(guess_revision)
  let (sparse, atm_calibrated, dense) = if self.single_pass_calibration {
    let atm_calibrated = self.fill_grid(market, None)
    let calibrated = self.calibrate_grid(atm_calibrated, guesses)
    (calibrated, atm_calibrated, Some(calibrated))
  } else {
    let sparse = self.calibrate_grid(market, guesses)
    if self.is_atm_calibrated {
      let atm_calibrated = self.fill_grid(market, Some(sparse))
      (
        sparse,
        atm_calibrated,
        Some(self.calibrate_grid(atm_calibrated, guesses)),
      )
    } else {
      (sparse, market, None)
    }
  }
  self.state = Some({
    guesses,
    guess_revision,
    market,
    atm_calibrated,
    sparse,
    dense,
  })
  self.initial_guesses = None
}

///|
fn XabrSwaptionVolatilityCube::calculated_state(
  self : XabrSwaptionVolatilityCube,
) -> XabrCubeState raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  match self.state {
    Some(state) => state
    None => @base.ql_fail("swaption cube has no calculated state")
  }
}

///|
/// Builds a smile from a supplied parameter grid (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::smile_section_from_parameters(
  self : XabrSwaptionVolatilityCube,
  option_time : Double,
  swap_length : Double,
  parameters : XabrCalibrationCube,
) -> &@volatility.SmileSection raise @base.QlError {
  let _ = self.calculated_state()
  self.make_smile(option_time, swap_length, parameters)
}

///|
/// Calibrates a supplied market grid (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::sabr_calibration(
  self : XabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
) -> XabrCalibrationCube raise @base.QlError {
  let state = self.calculated_state()
  self.calibrate_grid(market, state.guesses)
}

///|
/// Replaces one swap-tenor section of a supplied calibration grid.
pub fn XabrSwaptionVolatilityCube::sabr_calibration_section(
  self : XabrSwaptionVolatilityCube,
  market : XabrCalibrationCube,
  parameters : XabrCalibrationCube,
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  let state = self.calculated_state()
  let result = self.calibrate_section(
    market,
    parameters,
    state.guesses,
    swap_tenor,
  )
  parameters.option_dates = result.option_dates
  parameters.swap_tenors = result.swap_tenors
  parameters.option_times = result.option_times
  parameters.swap_lengths = result.swap_lengths
  parameters.layers = result.layers
  parameters.interpolators = result.interpolators
}

///|
/// Fills a dense grid from the ATM surface (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::fill_volatility_cube(
  self : XabrSwaptionVolatilityCube,
  market_spreads~ : Bool = false,
) -> XabrCalibrationCube raise @base.QlError {
  let state = self.calculated_state()
  self.fill_grid(
    state.market,
    if market_spreads {
      None
    } else {
      Some(state.sparse)
    },
  )
}

///|
/// Builds smiles at all sparse nodes (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::create_sparse_smiles(
  self : XabrSwaptionVolatilityCube,
) -> Array[Array[&@volatility.SmileSection]] raise @base.QlError {
  self.sparse_smiles(self.calculated_state().sparse)
}

///|
/// Interpolates relative-moneyness spreads at a dense node (protected in QuantLib).
pub fn XabrSwaptionVolatilityCube::spread_vol_interpolation(
  self : XabrSwaptionVolatilityCube,
  option_date : @time.Date,
  swap_tenor : @time.Period,
  market_spreads : Bool,
) -> Array[Double] raise @base.QlError {
  let state = self.calculated_state()
  if market_spreads {
    self.interpolate_spreads(option_date, swap_tenor, state.market, None)
  } else {
    self.interpolate_spreads(
      option_date,
      swap_tenor,
      state.sparse,
      Some(self.sparse_smiles(state.sparse)),
    )
  }
}

///|
pub fn XabrSwaptionVolatilityCube::smile_section_impl(
  self : XabrSwaptionVolatilityCube,
  option_time : Double,
  swap_length : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  let state = self.calculated_state()
  self.make_smile(option_time, swap_length, state.dense.unwrap_or(state.sparse))
}

///|
pub fn XabrSwaptionVolatilityCube::sparse_sabr_parameters(
  self : XabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.calculated_state().sparse.browse()
}

///|
pub fn XabrSwaptionVolatilityCube::dense_sabr_parameters(
  self : XabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  match self.calculated_state().dense {
    Some(dense) => dense.browse()
    None => @linear_algebra.Matrix::new(0, 2)
  }
}

///|
pub fn XabrSwaptionVolatilityCube::market_vol_cube(
  self : XabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.calculated_state().market.browse()
}

///|
/// Returns a copy of one market-volatility layer (K0033).
pub fn XabrSwaptionVolatilityCube::market_vol_cube_at(
  self : XabrSwaptionVolatilityCube,
  layer : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let market = match self.state {
    Some(state) => state.market
    None => @base.ql_fail("swaption cube has no calculated state")
  }
  @base.ql_require(
    layer >= 0 && layer < market.layers.length(),
    "market volatility layer index out of range",
  )
  market.layers[layer].copy()
}

///|
pub fn XabrSwaptionVolatilityCube::vol_cube_atm_calibrated(
  self : XabrSwaptionVolatilityCube,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.calculated_state().atm_calibrated.browse()
}

///|
fn XabrSwaptionVolatilityCube::commit_recalibration(
  self : XabrSwaptionVolatilityCube,
  state : XabrCubeState,
) -> Unit {
  self.state = Some(state)
  @observe.Observable::node(self).touch()
  @observe.LazyObjectBehavior::base(self).set_calculated(true)
}

///|
pub fn XabrSwaptionVolatilityCube::update_after_recalibration(
  self : XabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  let state = self.calculated_state()
  let result = if self.single_pass_calibration {
    let atm_calibrated = self.fill_grid(state.market, None)
    let dense = self.calibrate_grid(atm_calibrated, state.guesses)
    { ..state, atm_calibrated, sparse: dense, dense: Some(dense), }
  } else if self.is_atm_calibrated {
    let atm_calibrated = self.fill_grid(state.market, Some(state.sparse))
    let dense = self.calibrate_grid(atm_calibrated, state.guesses)
    { ..state, atm_calibrated, dense: Some(dense), }
  } else {
    { ..state, atm_calibrated: state.market, }
  }
  self.commit_recalibration(result)
}

///|
pub fn XabrSwaptionVolatilityCube::recalibration(
  self : XabrSwaptionVolatilityCube,
  beta : Double,
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  self.recalibration_with_betas(
    Array::make(self.grid.option_tenors().length(), beta),
    swap_tenor,
  )
}

///|
pub fn XabrSwaptionVolatilityCube::recalibration_with_betas(
  self : XabrSwaptionVolatilityCube,
  beta : Array[Double],
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  let state = self.calculated_state()
  @base.ql_require(
    beta.length() == state.market.option_times.length(),
    "beta size must be equal to number of option tenors",
  )
  let index = state.market.swap_index(swap_tenor)
  if index is None {
    @base.ql_require(
      false,
      "swap tenor (\{swap_tenor.format_short()}) not found",
    )
  }
  let k = index.unwrap()
  let layers = state.guesses.layers.copy()
  layers[1] = layers[1].copy()
  for j, value in beta {
    layers[1][(j, k)] = value
  }
  let guesses = state.guesses.with_layers(layers, self.backward_flat)
  guesses.update_interpolators()
  let result = if self.single_pass_calibration {
    let atm_calibrated = self.fill_grid(state.market, None)
    let dense = match state.dense {
      Some(dense) =>
        self.calibrate_section(atm_calibrated, dense, guesses, swap_tenor)
      None => @base.ql_fail("swaption cube has no dense parameters")
    }
    { ..state, guesses, atm_calibrated, sparse: dense, dense: Some(dense), }
  } else {
    let sparse = self.calibrate_section(
      state.market,
      state.sparse,
      guesses,
      swap_tenor,
    )
    if self.is_atm_calibrated {
      let atm_calibrated = self.fill_grid(state.market, Some(sparse))
      let dense = match state.dense {
        Some(dense) =>
          self.calibrate_section(atm_calibrated, dense, guesses, swap_tenor)
        None => @base.ql_fail("swaption cube has no dense parameters")
      }
      { ..state, guesses, atm_calibrated, sparse, dense: Some(dense), }
    } else {
      { ..state, guesses, atm_calibrated: state.market, sparse, }
    }
  }
  self.commit_recalibration(result)
}

///|
pub fn XabrSwaptionVolatilityCube::recalibration_with_tenors(
  self : XabrSwaptionVolatilityCube,
  beta_tenors : Array[@time.Period],
  beta : Array[Double],
  swap_tenor : @time.Period,
) -> Unit raise @base.QlError {
  @base.ql_require(
    beta.length() == beta_tenors.length(),
    "beta size must be equal to number of swap lengths",
  )
  let times = []
  for tenor in beta_tenors {
    let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
      self, tenor,
    )
    times.push(@curvebase.TermStructure::time_from_reference(self, date))
  }
  let interpolation = @interpolations.LinearInterpolation::new(times, beta)
  let sampled = []
  for time in self.grid.option_times() {
    sampled.push(
      interpolation.call(time.max(times[0]).min(times[times.length() - 1])),
    )
  }
  self.recalibration_with_betas(sampled, swap_tenor)
}

///|
pub impl @observe.Observable for XabrSwaptionVolatilityCube with fn node(self) {
  @observe.Observable::node(self.cube_.discrete_)
}

///|
pub impl @observe.LazyObjectBehavior for XabrSwaptionVolatilityCube with fn base(
  self,
) {
  @observe.LazyObjectBehavior::base(self.cube_.discrete_)
}

///|
pub impl @observe.LazyObjectBehavior for XabrSwaptionVolatilityCube with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for XabrSwaptionVolatilityCube with fn update(
  self,
) {
  @observe.LazyObjectBehavior::update(self.cube_.discrete_)
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn base(
  self,
) {
  self.cube_.discrete_.swaption_base().volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn max_date(
  self,
) {
  self.cube_.max_date()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn reference_date(
  self,
) raise @base.QlError {
  self.cube_.reference_date()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn settlement_days(
  self,
) raise @base.QlError {
  self.cube_.settlement_days()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn day_counter(
  self,
) {
  self.cube_.day_counter()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn calendar(
  self,
) {
  self.cube_.calendar()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn max_time(
  self,
) raise @base.QlError {
  self.cube_.max_time()
}

///|
pub impl @curvebase.TermStructure for XabrSwaptionVolatilityCube with fn update(
  self,
) {
  self.cube_.discrete_.update()
}

///|
pub impl @volatility.VolatilityTermStructure for XabrSwaptionVolatilityCube with fn volatility_base(
  self,
) {
  self.cube_.discrete_.swaption_base().volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for XabrSwaptionVolatilityCube with fn min_strike(
  self,
) {
  self.cube_.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for XabrSwaptionVolatilityCube with fn max_strike(
  self,
) {
  self.cube_.max_strike()
}

///|
pub impl SwaptionVolatilityCube for XabrSwaptionVolatilityCube with fn cube_base(
  self,
) {
  self.cube_
}

///|
pub impl SwaptionVolatilityCube for XabrSwaptionVolatilityCube with fn required_number_of_strikes(
  _self,
) {
  1
}

///|
pub impl SwaptionVolatilityCube for XabrSwaptionVolatilityCube with fn perform_cube_calculations(
  self,
) raise @base.QlError {
  self.perform_calculations()
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn swaption_base(
  self,
) {
  self.cube_.discrete_.swaption_base()
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn as_swaption_volatility_discrete(
  self,
) {
  Some(self)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn max_swap_tenor_parts(
  self,
) {
  let tenor = self.cube_.max_swap_tenor()
  (tenor.length(), tenor.units())
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn volatility_type(
  self,
) {
  SwaptionVolatilityCube::cube_volatility_type(self)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  @volatility.SmileSection::volatility(
    self.smile_section_impl(option_time, swap_length),
    strike,
  )
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn shift_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  SwaptionVolatilityCube::cube_shift_time_length(self, option_time, swap_length)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for XabrSwaptionVolatilityCube with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  self.smile_section_impl(option_time, swap_length)
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn discrete_base(
  self,
) {
  self.grid
}

///|
fn XabrSwaptionVolatilityCube::refresh_market_grid(
  self : XabrSwaptionVolatilityCube,
) -> Unit raise @base.QlError {
  let reference = self.cube_.reference_date()
  if reference != self.grid_reference {
    self.grid = @swaption.SwaptionVolatilityDiscreteBase::with_reference_date(
      self.grid.option_tenors(),
      self.grid.swap_tenors(),
      reference,
      self.cube_.calendar(),
      self.grid.swaption_base().volatility_base().business_day_convention(),
      self.cube_.day_counter(),
    )
    self.grid_reference = reference
  }
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn refresh_grid(
  self,
) raise @base.QlError {
  self.refresh_market_grid()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn option_tenors(
  self,
) {
  self.grid.option_tenors()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn option_dates(
  self,
) {
  self.grid.option_dates()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn option_times(
  self,
) {
  self.grid.option_times()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn swap_tenors(
  self,
) {
  self.grid.swap_tenors()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn swap_lengths(
  self,
) {
  self.grid.swap_lengths()
}

///|
pub impl @swaption.SwaptionVolatilityDiscrete for XabrSwaptionVolatilityCube with fn option_date_from_time(
  self,
  option_time,
) raise @base.QlError {
  self.grid.option_date_from_time(option_time)
}
