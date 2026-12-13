// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/markovfunctional.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/markovfunctional.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2018 Peter Caspers

///|
pub(open) trait CustomSmileSection: @volatility.SmileSection {
  fn inverse_digital_call(Self, Double, discount? : Double) -> Double raise
}

///|
pub(open) trait CustomSmileFactory {
  fn smile_section(Self, &@volatility.SmileSection, Double) -> &CustomSmileSection raise
}

///|
/// Bit flags for the Markov functional model's adjustments.
pub(all) enum Adjustments {
  AdjustNone
  AdjustDigitals
  AdjustYts
  ExtrapolatePayoffFlat
  NoPayoffExtrapolation
  KahaleSmile
  SmileExponentialExtrapolation
  KahaleInterpolation
  SmileDeleteArbitragePoints
  SabrSmile
  CustomSmile
}

///|
pub fn Adjustments::mask(self : Self) -> Int32 {
  match self {
    AdjustNone => 0
    AdjustDigitals => 1 << 0
    AdjustYts => 1 << 1
    ExtrapolatePayoffFlat => 1 << 2
    NoPayoffExtrapolation => 1 << 3
    KahaleSmile => 1 << 4
    SmileExponentialExtrapolation => 1 << 5
    KahaleInterpolation => 1 << 6
    SmileDeleteArbitragePoints => 1 << 7
    SabrSmile => 1 << 8
    CustomSmile => 1 << 9
  }
}

///|
pub(all) struct ModelSettings {
  mut y_grid_points : Int32
  mut y_std_devs : Double
  mut gauss_hermite_points : Int32
  mut digital_gap : Double
  mut market_rate_accuracy : Double
  mut lower_rate_bound : Double
  mut upper_rate_bound : Double
  mut adjustments : Int32
  mut smile_moneyness_checkpoints : Array[Double]
  mut custom_smile_factory : &CustomSmileFactory?
}

///|
pub fn ModelSettings::new(
  y_grid_points~ : Int32 = 64,
  y_std_devs~ : Double = 7.0,
  gauss_hermite_points~ : Int32 = 32,
  digital_gap~ : Double = 1.0e-5,
  market_rate_accuracy~ : Double = 1.0e-7,
  lower_rate_bound~ : Double = 0.0,
  upper_rate_bound~ : Double = 2.0,
  adjustments~ : Int32 = Adjustments::mask(KahaleSmile) |
    Adjustments::mask(SmileExponentialExtrapolation),
  smile_moneyness_checkpoints~ : Array[Double] = [],
  custom_smile_factory? : &CustomSmileFactory,
) -> Self {
  {
    y_grid_points,
    y_std_devs,
    gauss_hermite_points,
    digital_gap,
    market_rate_accuracy,
    lower_rate_bound,
    upper_rate_bound,
    adjustments,
    smile_moneyness_checkpoints: smile_moneyness_checkpoints.copy(),
    custom_smile_factory,
  }
}

///|
fn ModelSettings::has(self : Self, adjustment : Adjustments) -> Bool {
  (self.adjustments & adjustment.mask()) != 0
}

///|
fn ModelSettings::snapshot(self : Self) -> Self {
  {
    ..self,
    smile_moneyness_checkpoints: self.smile_moneyness_checkpoints.copy(),
  }
}

///|
pub fn ModelSettings::validate(self : Self) -> Unit raise @base.QlError {
  if self.has(KahaleInterpolation) {
    ignore(self.add_adjustment(KahaleSmile.mask()))
  }
  if self.has(KahaleSmile) && self.has(SmileDeleteArbitragePoints) {
    ignore(self.add_adjustment(KahaleInterpolation.mask()))
  }
  // v1.44 checks this disjunction, so setting exactly two flags is permitted.
  @base.ql_require(
    !self.has(SabrSmile) || !self.has(KahaleSmile) || !self.has(CustomSmile),
    "Only one of KahaleSmile, SabrSmile and CustomSmile can be specified at the same time",
  )
  @base.ql_require(
    self.y_grid_points > 0,
    "At least one grid point (\{self.y_grid_points}) for the state process discretization must be given",
  )
  @base.ql_require(
    self.y_std_devs > 0.0,
    "Multiple of standard deviations covered by state process discretization (\{self.y_std_devs}) must be positive",
  )
  @base.ql_require(
    self.gauss_hermite_points > 0,
    "Number of gauss hermite integration points (\{self.gauss_hermite_points}) must be positive",
  )
  @base.ql_require(
    self.digital_gap > 0.0,
    "Digital gap (\{self.digital_gap}) must be positive",
  )
  @base.ql_require(
    self.market_rate_accuracy > 0.0,
    "Market rate accuracy (\{self.market_rate_accuracy}) must be positive",
  )
  @base.ql_require(
    !self.has(KahaleSmile) || self.lower_rate_bound == 0.0,
    "If Kahale extrapolation is used, the lower rate bound (\{self.lower_rate_bound}) must be zero.",
  )
  @base.ql_require(
    self.lower_rate_bound < self.upper_rate_bound,
    "Lower rate bound (\{self.lower_rate_bound}) must be strictly less than upper rate bound (\{self.upper_rate_bound})",
  )
  @base.ql_require(
    !self.has(CustomSmile) || self.custom_smile_factory is Some(_),
    "missing CustomSmileFactoy",
  )
}

///|
pub fn ModelSettings::with_y_grid_points(self : Self, value : Int32) -> Self {
  self.y_grid_points = value
  self
}

///|
pub fn ModelSettings::with_y_std_devs(self : Self, value : Double) -> Self {
  self.y_std_devs = value
  self
}

///|
pub fn ModelSettings::with_gauss_hermite_points(
  self : Self,
  value : Int32,
) -> Self {
  self.gauss_hermite_points = value
  self
}

///|
pub fn ModelSettings::with_digital_gap(self : Self, value : Double) -> Self {
  self.digital_gap = value
  self
}

///|
pub fn ModelSettings::with_market_rate_accuracy(
  self : Self,
  value : Double,
) -> Self {
  self.market_rate_accuracy = value
  self
}

///|
pub fn ModelSettings::with_lower_rate_bound(
  self : Self,
  value : Double,
) -> Self {
  self.lower_rate_bound = value
  self
}

///|
pub fn ModelSettings::with_upper_rate_bound(
  self : Self,
  value : Double,
) -> Self {
  self.upper_rate_bound = value
  self
}

///|
pub fn ModelSettings::with_adjustments(self : Self, value : Int32) -> Self {
  self.adjustments = value
  self
}

///|
pub fn ModelSettings::add_adjustment(self : Self, value : Int32) -> Self {
  self.adjustments = self.adjustments | value
  self
}

///|
pub fn ModelSettings::remove_adjustment(self : Self, value : Int32) -> Self {
  self.adjustments = self.adjustments & value.lnot()
  self
}

///|
pub fn ModelSettings::with_smile_moneyness_checkpoints(
  self : Self,
  value : ArrayView[Double],
) -> Self {
  self.smile_moneyness_checkpoints = value.to_owned()
  self
}

///|
pub fn ModelSettings::with_custom_smile_factory(
  self : Self,
  value : &CustomSmileFactory?,
) -> Self {
  self.custom_smile_factory = value
  self
}

///|
pub(all) struct CalibrationPoint {
  mut is_caplet : Bool
  mut tenor : @time.Period
  mut payment_dates : Array[@time.Date]
  mut year_fractions : Array[Double]
  mut atm : Double
  mut annuity : Double
  mut smile_section : &@volatility.SmileSection?
  mut raw_smile_section : &@volatility.SmileSection?
  mut min_rate_digital : Double
  mut max_rate_digital : Double
}

///|
fn CalibrationPoint::new(
  is_caplet : Bool,
  tenor : @time.Period,
  payment_dates : Array[@time.Date],
  year_fractions : Array[Double],
) -> Self {
  {
    is_caplet,
    tenor: tenor.copy(),
    payment_dates,
    year_fractions,
    atm: @base.null(),
    annuity: @base.null(),
    smile_section: None,
    raw_smile_section: None,
    min_rate_digital: @base.null(),
    max_rate_digital: @base.null(),
  }
}

///|
pub(all) struct ModelOutputs {
  mut dirty : Bool
  mut settings : ModelSettings
  mut expiries : Array[@time.Date]
  mut tenors : Array[@time.Period]
  mut atm : Array[Double]
  mut annuity : Array[Double]
  mut adjustment_factors : Array[Double]
  mut digitals_adjustment_factors : Array[Double]
  mut messages : Array[String]
  mut smile_strikes : Array[Array[Double]]
  mut market_raw_call_premium : Array[Array[Double]]
  mut market_raw_put_premium : Array[Array[Double]]
  mut market_call_premium : Array[Array[Double]]
  mut market_put_premium : Array[Array[Double]]
  mut model_call_premium : Array[Array[Double]]
  mut model_put_premium : Array[Array[Double]]
  mut market_vega : Array[Array[Double]]
  mut market_zero_rate : Array[Double]
  mut model_zero_rate : Array[Double]
}

///|
fn ModelOutputs::new(settings : ModelSettings) -> Self {
  {
    dirty: true,
    settings,
    expiries: [],
    tenors: [],
    atm: [],
    annuity: [],
    adjustment_factors: [],
    digitals_adjustment_factors: [],
    messages: ["initializing"],
    smile_strikes: [],
    market_raw_call_premium: [],
    market_raw_put_premium: [],
    market_call_premium: [],
    market_put_premium: [],
    model_call_premium: [],
    model_put_premium: [],
    market_vega: [],
    market_zero_rate: [],
    model_zero_rate: [],
  }
}

///|
fn ModelOutputs::snapshot(self : Self) -> Self {
  {
    dirty: self.dirty,
    settings: self.settings.snapshot(),
    expiries: self.expiries.copy(),
    tenors: self.tenors.map(tenor => tenor.copy()),
    atm: self.atm.copy(),
    annuity: self.annuity.copy(),
    adjustment_factors: self.adjustment_factors.copy(),
    digitals_adjustment_factors: self.digitals_adjustment_factors.copy(),
    messages: self.messages.copy(),
    smile_strikes: self.smile_strikes.map(row => row.copy()),
    market_raw_call_premium: self.market_raw_call_premium.map(row => row.copy()),
    market_raw_put_premium: self.market_raw_put_premium.map(row => row.copy()),
    market_call_premium: self.market_call_premium.map(row => row.copy()),
    market_put_premium: self.market_put_premium.map(row => row.copy()),
    model_call_premium: self.model_call_premium.map(row => row.copy()),
    model_put_premium: self.model_put_premium.map(row => row.copy()),
    market_vega: self.market_vega.map(row => row.copy()),
    market_zero_rate: self.market_zero_rate.copy(),
    model_zero_rate: self.model_zero_rate.copy(),
  }
}

///|
priv enum MarkovFunctionalMarket {
  SwaptionMarket(
    @observe.Handle[&@swaption.SwaptionVolatilityStructure],
    &@coupons_swaps.SwapIndex,
  )
  CapletMarket(
    @observe.Handle[&@optionlet.OptionletVolatilityStructure],
    @indexes.IborIndex,
  )
}

///|
priv struct MarkovFunctionalProcessState {
  curve_revision : UInt64
  step_times : @linear_algebra.QlArray
  core : @mfstate.MfStateProcess
}

///|
/// Keep the Gaussian state process identity stable across time and volatility
/// updates. The baseline MfStateProcess owns immutable input snapshots.
priv struct MarkovFunctionalProcess {
  base : @processes.StochasticProcess1DBase
  lazy_base : @observe.LazyObjectBase
  curve : @observe.Handle[&@yield.YieldTermStructure]
  reversion : Double
  volatility_step_dates : Array[@time.Date]
  sigma : @models.Parameter
  mut state : MarkovFunctionalProcessState
}

///|
fn MarkovFunctionalProcess::curve_revision(self : Self) -> UInt64 {
  @observe.Observable::node(self.curve).verify()
}

///|
fn MarkovFunctionalProcess::can_read_live_times(
  self : Self,
) -> Bool raise @base.QlError {
  if self.curve_revision() == self.state.curve_revision {
    return false
  }
  // Reuse the model's freeze gate for standalone reads (K0046). A read
  // must leave calibration pending until the full calculation runs.
  let mut allowed = false
  @base.ql_wrap(() => {
    self.lazy_base.calculate(() => {
      allowed = true
      self.lazy_base.set_calculated(false)
    })
  })
  allowed
}

///|
fn MarkovFunctionalProcess::live_step_times(
  self : Self,
) -> @linear_algebra.QlArray raise @base.QlError {
  let times = gsr_step_times(self.curve, self.volatility_step_dates)
  @linear_algebra.QlArray::from_iter(times.iter())
}

///|
fn MarkovFunctionalProcess::current_core(
  self : Self,
) -> @mfstate.MfStateProcess raise @base.QlError {
  if self.can_read_live_times() {
    @mfstate.MfStateProcess::new(
      self.reversion,
      self.live_step_times(),
      self.sigma.params(),
    )
  } else {
    self.state.core
  }
}

///|
fn MarkovFunctionalProcess::replace_core(
  self : Self,
  revision : UInt64,
  step_times : @linear_algebra.QlArray,
  volatilities : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let core = @mfstate.MfStateProcess::new(
    self.reversion,
    step_times,
    volatilities,
  )
  self.state = { curve_revision: revision, step_times, core, }
  self.base.node().touch()
}

///|
impl @observe.Observable for MarkovFunctionalProcess with fn node(self) {
  self.base.node()
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn base_1d(
  self,
) {
  self.base
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn x0(self) raise {
  @processes.StochasticProcess1D::x0(self.state.core)
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn drift(
  self,
  t,
  x,
) raise {
  @processes.StochasticProcess1D::drift(self.state.core, t, x)
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn diffusion(
  self,
  t,
  x,
) raise {
  @processes.StochasticProcess1D::diffusion(self.current_core(), t, x)
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn expectation(
  self,
  t,
  x,
  dt,
) raise {
  @processes.StochasticProcess1D::expectation(self.state.core, t, x, dt)
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn std_deviation(
  self,
  t,
  x,
  dt,
) raise {
  @processes.StochasticProcess1D::std_deviation(self.current_core(), t, x, dt)
}

///|
impl @processes.StochasticProcess1D for MarkovFunctionalProcess with fn variance(
  self,
  t,
  x,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self.current_core(), t, x, dt)
}

///|
/// A one-factor Gaussian Markov functional model fitted to swaption or caplet smiles.
pub struct MarkovFunctional {
  priv gaussian_base : Gaussian1dModelBase
  priv calibrated_base : @models.CalibratedModelBase
  priv market : MarkovFunctionalMarket
  priv settings : ModelSettings
  priv outputs : ModelOutputs
  priv sigma : @models.Parameter
  priv process : MarkovFunctionalProcess
  priv points : Array[(@time.Date, CalibrationPoint)]
  priv custom_smiles : Array[&CustomSmileSection?]
  priv numeraire_date : @time.Date
  priv mut numeraire_time : Double
  priv mut times : Array[Double]
  priv y : Array[Double]
  priv numeraire_values : Array[Array[Double]]
  priv numeraires : Array[@interpolations.FlatExtrapolator]
  priv normal_x : @linear_algebra.QlArray
  priv normal_w : @linear_algebra.QlArray
  priv arbitrage_indices : Array[(Int32, Int32)]
  priv mut forced_arbitrage_indices : Array[(Int32, Int32)]
}

///|
/// Constructs a model with swaption smile calibration.
pub fn MarkovFunctional::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  reversion : Double,
  volatility_step_dates : ArrayView[@time.Date],
  volatilities : ArrayView[Double],
  swaption_volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  swaption_expiries : ArrayView[@time.Date],
  swaption_tenors : ArrayView[@time.Period],
  swap_index : &@coupons_swaps.SwapIndex,
  model_settings~ : ModelSettings = ModelSettings::new(),
) -> Self raise {
  @base.ql_require(
    swaption_expiries.length() == swaption_tenors.length(),
    "number of swaption expiries (\{swaption_expiries.length()}) is differnt from number of swaption tenors (\{swaption_tenors.length()})",
  )
  @base.ql_require(
    !swaption_expiries.is_empty(),
    "need at least one swaption expiry to calibrate numeraire",
  )
  @base.ql_require(
    !term_structure.empty(),
    "yield term structure handle is empty",
  )
  @base.ql_require(
    !swaption_volatility.empty(),
    "swaption volatility structure is empty",
  )
  markov_functional_new(
    term_structure,
    reversion,
    volatility_step_dates,
    volatilities,
    SwaptionMarket(swaption_volatility, swap_index),
    swaption_expiries,
    swaption_tenors,
    model_settings,
  )
}

///|
/// Constructs a model with caplet smile calibration.
pub fn MarkovFunctional::with_caplets(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  reversion : Double,
  volatility_step_dates : ArrayView[@time.Date],
  volatilities : ArrayView[Double],
  caplet_volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
  caplet_expiries : ArrayView[@time.Date],
  ibor_index : @indexes.IborIndex,
  model_settings~ : ModelSettings = ModelSettings::new(),
) -> Self raise {
  @base.ql_require(
    !caplet_expiries.is_empty(),
    "need at least one caplet expiry to calibrate numeraire",
  )
  @base.ql_require(
    !term_structure.empty(),
    "yield term structure handle is empty",
  )
  @base.ql_require(
    !caplet_volatility.empty(),
    "caplet volatility structure is empty",
  )
  markov_functional_new(
    term_structure,
    reversion,
    volatility_step_dates,
    volatilities,
    CapletMarket(caplet_volatility, ibor_index),
    caplet_expiries,
    [],
    model_settings,
  )
}

///|
fn markov_functional_new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  reversion : Double,
  volatility_step_dates : ArrayView[@time.Date],
  volatilities : ArrayView[Double],
  market : MarkovFunctionalMarket,
  expiries : ArrayView[@time.Date],
  tenors : ArrayView[@time.Period],
  model_settings : ModelSettings,
) -> MarkovFunctional raise {
  let settings = model_settings.snapshot()
  settings.validate()
  let gaussian_base = Gaussian1dModelBase::new(term_structure)
  let calibrated_base = @models.CalibratedModelBase::new(1)
  let outputs = ModelOutputs::new(settings)
  let quadrature = @integrals.GaussHermiteIntegration::new(
    settings.gauss_hermite_points,
  )
  let normal_x = @integrals.QuadratureRule::x(quadrature).copy()
  let normal_w = @integrals.QuadratureRule::weights(quadrature).copy()
  for i in 0..<normal_x.length() {
    normal_w[i] *= @math.exp(-normal_x[i] * normal_x[i]) * @base.M_1_SQRTPI
    normal_x[i] *= @base.M_SQRT2
  }
  let curve = term_structure.get()
  let step_dates = volatility_step_dates.to_owned()
  let step_times = gsr_step_times(term_structure, step_dates)
  let (points, numeraire_date) = build_markov_calibration_points(
    gaussian_base, market, expiries, tenors,
  )
  let (times, numeraire_time) = markov_calibration_times(
    curve, points, numeraire_date,
  )
  @base.ql_require(
    volatilities.length() == step_times.length() + 1,
    "there must be n+1 volatilities (\{volatilities.length()}) for n volatility step times (\{step_times.length()})",
  )
  let sigma = @models.ParameterLike::parameter(
    @models.PiecewiseConstantParameter::new(
      step_times,
      constraint=@optimization.PositiveConstraint::new(),
    ),
  )
  for i, volatility in volatilities {
    sigma.set_param(i, volatility)
  }
  calibrated_base.set_arguments([sigma])
  let step_times = @linear_algebra.QlArray::from_iter(step_times.iter())
  let node = gaussian_base.lazy_object_base().node()
  let curve_node = @observe.Observable::node(term_structure)
  let process_base = @processes.StochasticProcess1DBase::new()
  process_base.node().register_with(node)
  let process = MarkovFunctionalProcess::{
    base: process_base,
    lazy_base: gaussian_base.lazy_object_base(),
    curve: term_structure,
    reversion,
    volatility_step_dates: step_dates,
    sigma,
    state: {
      curve_revision: curve_node.verify(),
      step_times,
      core: @mfstate.MfStateProcess::new(reversion, step_times, sigma.params()),
    },
  }
  gaussian_base.set_state_process(Some(process))
  let state_sigma = @processes.StochasticProcess1D::std_deviation(
    process, 0.0, 0.0, 1.0,
  )
  let step = settings.y_std_devs / settings.y_grid_points.to_double()
  let y = Array::makei(2 * settings.y_grid_points + 1, i => {
    state_sigma * (i - settings.y_grid_points).to_double() * step / state_sigma
  })
  let numeraire_values = Array::makei(times.length(), _ => {
    Array::make(y.length(), 1.0)
  })
  let numeraires = []
  for row in numeraire_values {
    let interpolation = markov_spline(y, row)
    interpolation.enable_extrapolation()
    let flat = @interpolations.FlatExtrapolator::new(interpolation)
    flat.enable_extrapolation()
    numeraires.push(flat)
  }
  node.register_with(curve_node)
  match market {
    SwaptionMarket(vol, _) => node.register_with(@observe.Observable::node(vol))
    CapletMarket(vol, _) => node.register_with(@observe.Observable::node(vol))
  }
  calibrated_base.node().register_with(node)
  {
    gaussian_base,
    calibrated_base,
    market,
    settings,
    outputs,
    sigma,
    process,
    points,
    custom_smiles: Array::make(points.length(), None),
    numeraire_date,
    numeraire_time,
    times,
    y,
    numeraire_values,
    numeraires,
    normal_x,
    normal_w,
    arbitrage_indices: [],
    forced_arbitrage_indices: [],
  }
}

///|
fn markov_spline(
  y : Array[Double],
  values : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  @interpolations.CubicInterpolation::new(
    y,
    values,
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    right_condition=@interpolations.Lagrange,
  )
}

///|
fn insert_markov_calibration_point(
  gaussian : Gaussian1dModelBase,
  market : MarkovFunctionalMarket,
  points : @sorted_map.SortedMap[@time.Date, CalibrationPoint],
  expiry : @time.Date,
  tenor : @time.Period,
) -> Unit raise @base.QlError {
  let kind = match market {
    CapletMarket(_) => "caplet"
    SwaptionMarket(_) => "swaption"
  }
  @base.ql_require(
    points.get(expiry) is None,
    "\{kind} expiry (\{expiry}) occurs more than once in calibration set",
  )
  let point = match market {
    CapletMarket(_, index) => {
      let tenor = @indexes.InterestRateIndex::tenor(index)
      let value_date = index.value_date(expiry)
      let end_date = @indexes.InterestRateIndex::fixing_calendar(index).advance_period(
        value_date,
        tenor,
        convention=index.business_day_convention(),
        end_of_month=index.end_of_month(),
      )
      let accrual = @indexes.InterestRateIndex::day_counter(index).year_fraction(
        expiry, end_date,
      )
      CalibrationPoint::new(true, tenor, [end_date], [accrual])
    }
    SwaptionMarket(_, index) => {
      let swap = gaussian.underlying_swap(index, expiry, tenor)
      let schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
      let dates = schedule.dates()
      let calendar = schedule.calendar()
      let convention = @swapbase.FixedVsFloatingSwap::payment_convention(swap)
      let day_counter = @indexes.InterestRateIndex::day_counter(index)
      @base.ql_require(
        dates.length() >= 2,
        "calibration swap has no fixed payments",
      )
      let payments = []
      let accruals = []
      for i in 1..<dates.length() {
        let start = if i == 1 { expiry } else { dates[i - 1] }
        accruals.push(day_counter.year_fraction(start, dates[i]))
        payments.push(calendar.adjust(dates[i], convention~))
      }
      CalibrationPoint::new(false, tenor, payments, accruals)
    }
  }
  points[expiry] = point
}

///|
fn build_markov_calibration_points(
  gaussian : Gaussian1dModelBase,
  market : MarkovFunctionalMarket,
  expiries : ArrayView[@time.Date],
  tenors : ArrayView[@time.Period],
) -> (Array[(@time.Date, CalibrationPoint)], @time.Date) raise {
  let points = @sorted_map.SortedMap([])
  for i, expiry in expiries {
    let tenor = match market {
      SwaptionMarket(_) => tenors[i]
      CapletMarket(_) => Default::default()
    }
    insert_markov_calibration_point(gaussian, market, points, expiry, tenor)
  }
  let mut numeraire_date = @time.Date::min_date()
  // Add a point wherever the backward bootstrap needs an earlier payment date.
  for ;; {
    let ordered = points.iter().collect()
    let mut known = numeraire_date
    let mut done = true
    for i = ordered.length() - 1; i >= 0; i = i - 1 {
      let (expiry, point) = ordered[i]
      let last_payment = point.payment_dates[point.payment_dates.length() - 1]
      if last_payment > numeraire_date {
        numeraire_date = last_payment
        known = last_payment
        if i != ordered.length() - 1 {
          done = false
          break
        }
      }
      for j = point.payment_dates.length() - 1; j >= 0; j = j - 1 {
        let payment = point.payment_dates[j]
        if payment < known {
          let tenor = match market {
            CapletMarket(_) => Default::default()
            SwaptionMarket(_, index) => {
              let mut months = @cmp.maximum(
                1,
                (known.days_since(payment).to_double() / 365.25 * 12.0).to_int(),
              )
              for ;; {
                let tenor = @time.Period::new(months, @time.Months)
                let swap = gaussian.underlying_swap(index, payment, tenor)
                if @swapbase.Swap::maturity_date(swap) >= known {
                  break tenor
                }
                months += 1
              }
            }
          }
          insert_markov_calibration_point(
            gaussian, market, points, payment, tenor,
          )
          done = false
          break
        }
      }
      if !done {
        break
      }
      known = expiry
    }
    if done {
      return (ordered, numeraire_date)
    }
  }
}

///|
fn markov_calibration_times(
  curve : &@yield.YieldTermStructure,
  points : Array[(@time.Date, CalibrationPoint)],
  numeraire_date : @time.Date,
) -> (Array[Double], Double) raise @base.QlError {
  let end = @curvebase.TermStructure::time_from_reference(curve, numeraire_date)
  let times = [0.0]
  for (expiry, _) in points {
    times.push(@curvebase.TermStructure::time_from_reference(curve, expiry))
  }
  times.push(end)
  (times, end)
}

///|
/// Returns a copy of the model settings (K0033).
pub fn MarkovFunctional::model_settings(self : Self) -> ModelSettings {
  self.settings.snapshot()
}

///|
pub fn MarkovFunctional::numeraire_date(self : Self) -> @time.Date {
  self.numeraire_date
}

///|
pub fn MarkovFunctional::numeraire_time(self : Self) -> Double {
  // Preserve the non-raising accessor when the curve cannot supply a time (K0054).
  self.numeraire_time_checked() catch {
    _ => self.numeraire_time
  }
}

///|
/// Returns the terminal date's time, using the tabulated time while frozen.
pub fn MarkovFunctional::numeraire_time_checked(
  self : Self,
) -> Double raise @base.QlError {
  if !self.process.can_read_live_times() {
    return self.numeraire_time
  }
  // Recompute from the current model curve on demand (K0046).
  @curvebase.TermStructure::time_from_reference(
    self.curve_handle().get(),
    self.numeraire_date,
  )
}

///|
/// Parameter::params returns a copy (K0033).
pub fn MarkovFunctional::volatility(self : Self) -> @linear_algebra.QlArray {
  self.sigma.params()
}

///|
pub fn MarkovFunctional::arbitrage_indices(
  self : Self,
) -> Array[(Int32, Int32)] raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.arbitrage_indices.copy()
}

///|
pub fn MarkovFunctional::force_arbitrage_indices(
  self : Self,
  indices : ArrayView[(Int32, Int32)],
) -> Unit {
  self.forced_arbitrage_indices = indices.to_owned()
  self.update()
}

///|
pub fn MarkovFunctional::update(self : Self) -> Unit {
  self.gaussian_base.lazy_object_base().update()
}

///|
pub impl Gaussian1dModel for MarkovFunctional with fn gaussian1d_base(self) {
  self.gaussian_base
}

///|
pub impl @observe.Observable for MarkovFunctional with fn node(self) {
  self.gaussian_base.lazy_object_base().node()
}

///|
pub impl @models.TermStructureConsistentModel for MarkovFunctional with fn term_structure_base(
  self,
) {
  self.gaussian_base.term_structure_base()
}

///|
pub impl @models.TermStructureConsistentModel for MarkovFunctional with fn node(
  self,
) {
  @observe.Observable::node(self)
}

///|
pub impl @observe.LazyObjectBehavior for MarkovFunctional with fn base(self) {
  self.gaussian_base.lazy_object_base()
}

///|
pub impl @observe.LazyObjectBehavior for MarkovFunctional with fn update(self) {
  self.update()
}

///|
pub impl @observe.LazyObjectBehavior for MarkovFunctional with fn perform_calculations(
  self,
) raise {
  self.gaussian_base.perform_calculations()
  self.update_times()
  self.update_smiles()
  self.update_numeraire_tabulation()
}

///|
fn MarkovFunctional::curve_handle(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.gaussian_base.term_structure_base().term_structure()
}

///|
fn MarkovFunctional::update_times(self : Self) -> Unit raise {
  // Apply changes to observed curves when the model is next calculated (K0046).
  self.outputs.messages.push("updating times")
  let curve = self.curve_handle().get()
  let revision = self.process.curve_revision()
  // A moving curve can advance its reference date with the same handle revision.
  self.process.replace_core(
    revision,
    self.process.live_step_times(),
    self.sigma.params(),
  )
  // v1.44 updates the times before the smiles. These writes remain visible
  // even if a later smile calculation fails during recalculate().
  let (times, end) = markov_calibration_times(
    curve,
    self.points,
    self.numeraire_date,
  )
  self.times = times
  self.numeraire_time = end
  self.outputs.expiries = self.points.map(entry => entry.0)
  self.outputs.tenors = self.points.map(entry => entry.1.tenor.copy())
}

///|
/// Maps the protected FixedFirstVolatility helper.
pub fn MarkovFunctional::fixed_first_volatility(self : Self) -> Array[Bool] {
  Array::makei(self.sigma.size(), i => i == 0)
}

///|
/// Maps the protected generateArguments hook and propagates calculation errors.
pub fn MarkovFunctional::generate_arguments_checked(self : Self) -> Unit raise {
  let state = self.process.state
  self.process.replace_core(
    state.curve_revision,
    state.step_times,
    self.sigma.params(),
  )
  let lazy_base = self.gaussian_base.lazy_object_base()
  if lazy_base.is_calculated() {
    errdefer lazy_base.set_calculated(false)
    self.update_numeraire_tabulation()
  } else {
    @observe.LazyObjectBehavior::calculate(self)
  }
  let calculated = lazy_base.is_calculated()
  @observe.Observable::node(self).touch()
  if calculated {
    lazy_base.set_calculated(true)
  }
}

///|
pub impl @models.CalibratedModel for MarkovFunctional with fn calibrated_model_base(
  self,
) {
  self.calibrated_base
}

///|
pub impl @models.CalibratedModel for MarkovFunctional with fn node(self) {
  @observe.Observable::node(self)
}

///|
pub impl @models.CalibratedModel for MarkovFunctional with fn update(self) {
  self.update()
}

///|
pub impl @models.CalibratedModel for MarkovFunctional with fn generate_arguments(
  self,
) {
  // Recalculation can fail in markovfunctional.hpp:380-386. The inherited
  // slot is non-raising, so terminate with the calculation error (K0059).
  self.generate_arguments_checked() catch {
    @base.QlError::_ as error => abort(error.message())
    error => abort(error.to_string())
  }
}

///|
pub impl @models.CalibratedModel for MarkovFunctional with fn set_params(
  self,
  params,
) raise {
  let count = self.sigma.size()
  @base.ql_require(params.length() >= count, "parameter array too small")
  @base.ql_require(params.length() <= count, "parameter array too big!")
  for i in 0..<count {
    @base.ql_require(
      params[i] >= 0.0,
      "volatilities must be non negative (\{params[i]}@\{i})",
    )
  }
  let previous = self.sigma.params()
  for i in 0..<count {
    self.sigma.set_param(i, params[i])
  }
  self.generate_arguments_checked() catch {
    error => {
      for i in 0..<count {
        self.sigma.set_param(i, previous[i])
      }
      let state = self.process.state
      self.process.replace_core(
        state.curve_revision,
        state.step_times,
        previous,
      )
      self.gaussian_base.lazy_object_base().set_calculated(false)
      raise error
    }
  }
}

///|
/// Selects the inherited optimizer with the model's parameter-write hook.
priv struct MarkovFunctionalCalibration(MarkovFunctional)

///|
impl @observe.Observable for MarkovFunctionalCalibration with fn node(self) {
  @observe.Observable::node(self.0)
}

///|
impl @models.CalibratedModel for MarkovFunctionalCalibration with fn calibrated_model_base(
  self,
) {
  self.0.calibrated_base
}

///|
impl @models.CalibratedModel for MarkovFunctionalCalibration with fn set_params(
  self,
  params,
) raise {
  @models.CalibratedModel::set_params(self.0, params)
}

///|
pub fn MarkovFunctional::calibrate(
  self : Self,
  helpers : ArrayView[&@models.CalibrationHelper],
  optimizer : &@optimization.OptimizationMethod,
  end_criteria : @optimization.EndCriteria,
  additional_constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
  weights~ : Array[Double] = [],
  fix_parameters~ : ArrayView[Bool] = [],
) -> Unit raise {
  let fixed = if fix_parameters.is_empty() {
    self.fixed_first_volatility()
  } else {
    fix_parameters.to_owned()
  }
  @models.CalibratedModel::calibrate(
    MarkovFunctionalCalibration(self),
    helpers,
    optimizer,
    end_criteria,
    additional_constraint~,
    weights~,
    fix_parameters=fixed,
  )
}

///|
pub impl @models.CalibratedModel for MarkovFunctional with fn calibrate(
  self,
  helpers,
  optimizer,
  end_criteria,
  additional_constraint~ = @optimization.NoConstraint::new(),
  weights~ = [],
  fix_parameters~ = [],
) raise {
  self.calibrate(
    helpers,
    optimizer,
    end_criteria,
    additional_constraint~,
    weights~,
    fix_parameters~,
  )
}

///|
pub fn MarkovFunctional::calibrate_black_helpers(
  self : Self,
  helpers : ArrayView[&@models.BlackCalibrationHelper],
  optimizer : &@optimization.OptimizationMethod,
  end_criteria : @optimization.EndCriteria,
  additional_constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
  weights~ : Array[Double] = [],
  fix_parameters~ : ArrayView[Bool] = [],
) -> Unit raise {
  let helpers : Array[&@models.CalibrationHelper] = helpers.map(helper => helper)
  self.calibrate(
    helpers,
    optimizer,
    end_criteria,
    additional_constraint~,
    weights~,
    fix_parameters~,
  )
}

///|
fn MarkovFunctional::update_smiles(self : Self) -> Unit raise {
  self.outputs.messages.push("updating smiles")
  self.outputs.dirty = true
  self.arbitrage_indices.clear()
  let curve = self.curve_handle().get()
  for i = self.points.length() - 1; i >= 0; i = i - 1 {
    let (expiry, point) = self.points[i]
    let payments = point.payment_dates
    let mut annuity = 0.0
    for j, date in payments {
      annuity += point.year_fractions[j] *
        curve.discount(date, extrapolate=true)
    }
    point.annuity = annuity
    point.atm = (
        curve.discount(expiry, extrapolate=true) -
        curve.discount(payments[payments.length() - 1], extrapolate=true)
      ) /
      annuity
    let source = match self.market {
      CapletMarket(volatility, _) =>
        volatility.get().smile_section_date(expiry, extrapolate=true)
      SwaptionMarket(volatility, _) =>
        volatility
        .get()
        .smile_section_date_tenor(expiry, point.tenor, extrapolate=true)
    }
    let raw : &@volatility.SmileSection = @volatility.AtmSmileSection::new(
      source,
      atm=point.atm,
    )
    point.raw_smile_section = Some(raw)
    let point_index = self.points.length() - 1 - i
    let (left, right) = self.forced_arbitrage_indices
      .get(point_index)
      .unwrap_or((-1, @base.QL_MAX_INTEGER))
    let smile = self.adjust_smile(expiry, point.atm, raw, left, right)
    self.custom_smiles[i] = match smile {
      StandardSmile(_) => None
      InvertibleSmile(custom) => Some(custom)
    }
    let adjusted = smile.section()
    point.smile_section = Some(adjusted)
    if !self.settings.has(CustomSmile) {
      let shift = adjusted.shift()
      point.min_rate_digital = self.market_digital_price(
        adjusted,
        annuity,
        self.settings.lower_rate_bound - shift,
      )
      point.max_rate_digital = self.market_digital_price(
        adjusted,
        annuity,
        self.settings.upper_rate_bound - shift,
      )
    }
  }
}

///|
priv enum MarkovFunctionalSmile {
  StandardSmile(&@volatility.SmileSection)
  InvertibleSmile(&CustomSmileSection)
}

///|
fn MarkovFunctional::adjust_smile(
  self : Self,
  expiry : @time.Date,
  atm : Double,
  raw : &@volatility.SmileSection,
  left : Int32,
  right : Int32,
) -> MarkovFunctionalSmile raise {
  let settings = self.settings
  if settings.has(KahaleSmile) {
    return StandardSmile(
      self.kahale_smile(
        raw,
        atm,
        settings.has(KahaleInterpolation),
        left,
        right,
      ),
    )
  }
  if settings.has(SabrSmile) {
    let utils = @volatility.SmileSectionUtils::new(
      raw,
      moneyness_grid=settings.smile_moneyness_checkpoints,
    )
    let grid = utils.strike_grid()
    let strikes = grid[1:].to_owned()
    @base.ql_require(
      raw.volatility_type() == @volatility.ShiftedLognormal,
      "MarkovFunctional: SABR calibration to normal input volatilities is not supported",
    )
    @base.ql_require(
      strikes.length() >= 4,
      "for sabr calibration at least 4 points are needed (is \{strikes.length()})",
    )
    let vols = strikes.map(strike => raw.volatility(strike))
    let fitted = @parametric.SabrInterpolatedSmileSection::new(
      expiry,
      atm,
      strikes,
      false,
      raw.volatility(atm),
      vols,
      0.03,
      0.80,
      0.50,
      0.00,
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      shift=raw.shift(),
    )
    return StandardSmile(self.kahale_smile(fitted, atm, false, left, right))
  }
  if settings.has(CustomSmile) {
    let factory = require_gaussian_input(
      settings.custom_smile_factory,
      "missing CustomSmileFactoy",
    )
    let smile = factory.smile_section(raw, atm)
    self.arbitrage_indices.push((@base.null(), @base.null()))
    return InvertibleSmile(smile)
  }
  StandardSmile(raw)
}

///|
fn MarkovFunctional::kahale_smile(
  self : Self,
  source : &@volatility.SmileSection,
  atm : Double,
  interpolate : Bool,
  left : Int32,
  right : Int32,
) -> &@volatility.SmileSection raise @base.QlError {
  let settings = self.settings
  let adjusted = @volatility.KahaleSmileSection::new(
    source,
    atm~,
    interpolate~,
    exponential_extrapolation=settings.has(SmileExponentialExtrapolation),
    delete_arbitrage_points=settings.has(SmileDeleteArbitragePoints),
    moneyness_grid=settings.smile_moneyness_checkpoints,
    gap=settings.digital_gap,
    forced_left_index=left,
    forced_right_index=right,
  )
  self.arbitrage_indices.push(adjusted.core_indices())
  adjusted
}

///|
fn MarkovFunctionalSmile::section(self : Self) -> &@volatility.SmileSection {
  match self {
    StandardSmile(smile) => smile
    InvertibleSmile(smile) => smile
  }
}

///|
fn MarkovFunctional::market_digital_price(
  self : Self,
  smile : &@volatility.SmileSection,
  annuity : Double,
  strike : Double,
) -> Double raise @base.QlError {
  smile.digital_option_price(
    strike,
    option_type=@volatility.Call,
    discount=annuity,
    gap=self.settings.digital_gap,
  )
}

///|
priv struct MarkovDigitalObjective {
  model : MarkovFunctional
  smile : &@volatility.SmileSection
  annuity : Double
  price : Double
}

///|
impl @solvers1d.SolverFunction for MarkovDigitalObjective with fn value(
  self,
  strike,
) raise {
  self.model.market_digital_price(self.smile, self.annuity, strike) - self.price
}

///|
impl @solvers1d.SolverFunction for MarkovDigitalObjective with fn derivative(
  _self,
  _strike,
) raise {
  None
}

///|
fn MarkovFunctional::market_swap_rate(
  self : Self,
  smile : &@volatility.SmileSection,
  annuity : Double,
  digital : Double,
  guess : Double,
  shift : Double,
) -> Double raise {
  let lower = self.settings.lower_rate_bound - shift
  let upper = self.settings.upper_rate_bound
  let objective = MarkovDigitalObjective::{
    model: self,
    smile,
    annuity,
    price: digital,
  }
  @solvers1d.Brent::new().solve_with_bracket(
    objective,
    self.settings.market_rate_accuracy,
    @cmp.maximum(@cmp.minimum(guess, upper - 0.00001), lower + 0.00001),
    lower,
    upper,
  )
}

///|
priv struct MarkovSplineIntegral {
  y : Array[Double]
  values : Array[Double]
  a : ArrayView[Double]
  b : ArrayView[Double]
  c : ArrayView[Double]
}

///|
fn MarkovSplineIntegral::new(
  y : Array[Double],
  values : Array[Double],
) -> Self raise @base.QlError {
  let spline = markov_spline(y, values)
  {
    y,
    values,
    a: spline.a_coefficients(),
    b: spline.b_coefficients(),
    c: spline.c_coefficients(),
  }
}

///|
fn MarkovSplineIntegral::integrate(
  self : Self,
  i : Int32,
  lower : Double,
  upper : Double,
  flat~ : Bool = false,
) -> Double {
  let (a, b, c) = if flat {
    (0.0, 0.0, 0.0)
  } else {
    (self.a[i], self.b[i], self.c[i])
  }
  gaussian_shifted_polynomial_integral(
    0.0,
    c,
    b,
    a,
    self.values[i],
    self.y[i],
    lower,
    upper,
  )
}

///|
fn MarkovFunctional::update_numeraire_tabulation(self : Self) -> Unit raise {
  self.outputs.messages.push("updating numeraire tabulation")
  self.outputs.dirty = true
  let count = self.points.length()
  let yield_adjustments = Array::make(count, 1.0)
  let digital_adjustments = Array::make(count, 1.0)
  let curve = self.curve_handle().get()
  let settings = self.settings
  let numeraire0 = curve.discount_time(self.numeraire_time, extrapolate=true)
  for i = count - 1; i >= 0; i = i - 1 {
    let (_, point) = self.points[i]
    let smile = require_gaussian_input(
      point.smile_section,
      "missing calibrated smile",
    )
    let raw = require_gaussian_input(
      point.raw_smile_section,
      "missing raw smile",
    )
    let custom = if settings.has(CustomSmile) {
      Some(
        require_gaussian_input(
          self.custom_smiles[i],
          "no CustomSmileSection given, this is unexpected...",
        ),
      )
    } else {
      None
    }
    let index = i + 1
    let time = self.times[index]
    let normalization = curve.discount_time(time, extrapolate=true) / numeraire0
    let annuities = Array::make(self.y.length(), 0.0)
    let mut final_payments = []
    for j, payment in point.payment_dates {
      let maturity = @curvebase.TermStructure::time_from_reference(
        curve, payment,
      )
      let deflated = self.deflated_zerobond_array(maturity, time, self.y)
      for k in 0..<annuities.length() {
        annuities[k] += deflated[k] * point.year_fractions[j]
      }
      final_payments = deflated
    }
    let integral = MarkovSplineIntegral::new(self.y, annuities)
    let mut digital = 0.0
    let pass_count = if settings.has(AdjustDigitals) { 2 } else { 1 }
    for pass in 0..<pass_count {
      if pass == 1 {
        digital_adjustments[i] = point.annuity / digital
      }
      digital = 0.0
      let mut previous_rate = settings.upper_rate_bound / 2.0
      let last = self.y.length() - 1
      for j = last; j >= 0; j = j - 1 {
        let mut area = if j < last {
          integral.integrate(j, self.y[j], self.y[j + 1])
        } else if settings.has(NoPayoffExtrapolation) {
          0.0
        } else {
          // The flat right tail uses the penultimate node in v1.44.
          integral.integrate(
            j - 1,
            self.y[j],
            100.0,
            flat=settings.has(ExtrapolatePayoffFlat),
          )
        }
        if area < 0.0 {
          self.outputs.messages.push(
            "WARNING: integral for digitalPrice is negative for j=\{j} (\{area}) --- reset it to zero.",
          )
          area = 0.0
        }
        digital += area * numeraire0 * digital_adjustments[i]
        let (candidate, check) = match custom {
          Some(smile) =>
            (smile.inverse_digital_call(digital, discount=point.annuity), true)
          None if digital >= point.min_rate_digital =>
            (settings.lower_rate_bound - raw.shift(), false)
          None if digital <= point.max_rate_digital =>
            (settings.upper_rate_bound, false)
          None =>
            (
              self.market_swap_rate(
                smile,
                point.annuity,
                digital,
                previous_rate,
                raw.shift(),
              ),
              true,
            )
        }
        let mut rate = candidate
        if check && j < last && rate > previous_rate {
          self.outputs.messages.push(
            "WARNING: swap rate is decreasing in y for t=\{time}, j=\{j} (y, swap rate) is (\{self.y[j]},\{rate}) but for j=\{j + 1} it is (\{self.y[j + 1]},\{previous_rate}) --- reset rate to \{previous_rate} in node j=\{j}",
          )
          rate = previous_rate
        }
        previous_rate = rate
        let value = rate * annuities[j] + final_payments[j]
        let numeraire = 1.0 / (if value < 1.0e-6 { 1.0e-6 } else { value })
        // The cached splines reference these rows (K0081).
        self.numeraire_values[index][j] = numeraire * normalization
      }
    }
    if settings.has(AdjustYts) {
      self.numeraires[index].update()
      let model_bond = self.deflated_zerobond_array(time, 0.0, [0.0])[0]
      let market_bond = curve.discount_time(time, extrapolate=true) /
        curve.discount_time(self.numeraire_time, extrapolate=true)
      let factor = model_bond / market_bond
      for j in 0..<self.y.length() {
        self.numeraire_values[index][j] *= factor
      }
      yield_adjustments[i] = factor
    }
    self.numeraires[index].update()
  }
  self.outputs.adjustment_factors = yield_adjustments
  self.outputs.digitals_adjustment_factors = digital_adjustments
}

///|
fn MarkovFunctional::numeraire_array(
  self : Self,
  t : Double,
  y : ArrayView[Double],
) -> Array[Double] raise {
  @observe.LazyObjectBehavior::calculate(self)
  let curve = self.curve_handle().get()
  let numeraire0 = curve.discount_time(self.numeraire_time, extrapolate=true)
  if t < @base.QL_EPSILON {
    return Array::make(y.length(), numeraire0)
  }
  let inverse_normalization = numeraire0 /
    curve.discount_time(t, extrapolate=true)
  let last = self.times.length() - 1
  let tz = @cmp.minimum(t, self.times[last])
  let mut lo = 0
  let mut hi = last
  while lo < hi {
    let middle = lo + (hi - lo) / 2
    if t < self.times[middle] {
      hi = middle
    } else {
      lo = middle + 1
    }
  }
  @base.ql_require(lo > 0, "numeraire time is before the first model time")
  let ta = self.times[lo - 1]
  let tb = self.times[lo]
  let dt = tb - ta
  y.map(state => {
    let na = self.numeraires[lo - 1].call(state)
    let nb = self.numeraires[lo].call(state)
    inverse_normalization / ((tz - ta) / nb + (tb - tz) / na) * dt
  })
}

///|
fn MarkovFunctional::deflated_zerobond_array(
  self : Self,
  maturity : Double,
  t : Double,
  y : ArrayView[Double],
) -> Array[Double] raise {
  @observe.LazyObjectBehavior::calculate(self)
  let sd_t = @processes.StochasticProcess1D::std_deviation(
    self.process,
    0.0,
    0.0,
    t,
  )
  let sd_maturity = @processes.StochasticProcess1D::std_deviation(
    self.process,
    0.0,
    0.0,
    maturity,
  )
  let sd_conditional = @processes.StochasticProcess1D::std_deviation(
    self.process,
    t,
    0.0,
    maturity - t,
  )
  let size = self.normal_x.length()
  y.map(state => {
    let conditional = Array::makei(size, i => {
      (state * sd_t + sd_conditional * self.normal_x[i]) / sd_maturity
    })
    let numeraires = self.numeraire_array(maturity, conditional)
    let mut result = 0.0
    for i in 0..<size {
      result += self.normal_w[i] / numeraires[i]
    }
    result
  })
}

///|
pub impl Gaussian1dModel for MarkovFunctional with fn numeraire_impl(
  self,
  t,
  y,
  yts,
) raise {
  if t == 0.0 {
    let end = self.numeraire_time_checked()
    return if yts.empty() {
      self.curve_handle().get().discount_time(end, extrapolate=true)
    } else {
      yts.get().discount_time(end)
    }
  }
  let value = self.numeraire_array(t, [y])[0]
  if yts.empty() {
    value
  } else {
    let other = yts.get()
    let curve = self.curve_handle().get()
    value *
    (
      other.discount_time(self.numeraire_time) /
      other.discount_time(t) *
      curve.discount_time(t) /
      curve.discount_time(self.numeraire_time)
    )
  }
}

///|
pub impl Gaussian1dModel for MarkovFunctional with fn zerobond_impl(
  self,
  maturity,
  t,
  y,
  yts,
) raise {
  if t == 0.0 {
    let curve = if yts.empty() { self.curve_handle().get() } else { yts.get() }
    return curve.discount_time(maturity, extrapolate=true)
  }
  let deflated = self.deflated_zerobond_array(maturity, t, [y])[0]
  let value = deflated * self.numeraire_array(t, [y])[0]
  if yts.empty() {
    value
  } else {
    let other = yts.get()
    let curve = self.curve_handle().get()
    value *
    (
      other.discount_time(maturity) /
      other.discount_time(t) *
      curve.discount_time(t) /
      curve.discount_time(maturity)
    )
  }
}

///|
priv struct MarkovDiagnosticPayoff {
  annuity : Double
  atm : Double
  numeraire : Double
}

///|
/// The diagnostics use the calibration cash flows, with the first accrual
/// starting at expiry and the floating leg approximated by two bonds.
fn MarkovFunctional::diagnostic_payoffs(
  self : Self,
  expiry : @time.Date,
  point : CalibrationPoint,
) -> Array[MarkovDiagnosticPayoff] raise {
  let curve = self.curve_handle().get()
  let fixing_time = @curvebase.TermStructure::time_from_reference(curve, expiry)
  let model : &Gaussian1dModel = self
  let states = model.y_grid(
    self.settings.y_std_devs,
    self.settings.y_grid_points,
    maturity=fixing_time,
  )
  let payment_times = point.payment_dates.map(date => {
    @curvebase.TermStructure::time_from_reference(curve, date)
  })
  states
  .iter()
  .collect()
  .map(state => {
    let mut annuity = 0.0
    let mut final_payment = 0.0
    for i, payment in payment_times {
      final_payment = model.zerobond(payment, time=fixing_time, y=state)
      annuity += final_payment * point.year_fractions[i]
    }
    let start = model.zerobond(fixing_time, time=fixing_time, y=state)
    {
      annuity,
      atm: (start - final_payment) / annuity,
      numeraire: model.numeraire(fixing_time, y=state),
    }
  })
}

///|
fn MarkovFunctional::diagnostic_option_price(
  self : Self,
  z : Array[Double],
  payoffs : Array[MarkovDiagnosticPayoff],
  strike : Double,
  is_call : Bool,
  numeraire0 : Double,
) -> Double raise @base.QlError {
  let sign = if is_call { 1.0 } else { -1.0 }
  let values = payoffs.map(payoff => {
    let amount = sign * (payoff.atm - strike)
    payoff.annuity *
    (if amount < 0.0 { 0.0 } else { amount }) /
    payoff.numeraire
  })
  let integral = MarkovSplineIntegral::new(z, values)
  let last = z.length() - 1
  let mut price = 0.0
  for i in 0..<last {
    price += integral.integrate(i, z[i], z[i + 1])
  }
  if !self.settings.has(NoPayoffExtrapolation) {
    let flat = self.settings.has(ExtrapolatePayoffFlat)
    if flat || is_call {
      price += integral.integrate(last - 1, z[last], 100.0, flat~)
    }
    if flat || !is_call {
      price += integral.integrate(0, -100.0, z[0], flat~)
    }
  }
  numeraire0 * price
}

///|
/// Returns a snapshot of the diagnostics (K0033).
pub fn MarkovFunctional::model_outputs(self : Self) -> ModelOutputs raise {
  // Refresh dependencies before inspecting dirty under pull-based invalidation.
  @observe.LazyObjectBehavior::calculate(self)
  if self.outputs.dirty {
    self.calculate_diagnostics()
  }
  self.outputs.snapshot()
}

///|
fn MarkovFunctional::calculate_diagnostics(self : Self) -> Unit raise {
  let out = self.outputs
  let curve = self.curve_handle().get()
  let model : &Gaussian1dModel = self
  let numeraire0 = model.numeraire(0.0)
  out.market_zero_rate = []
  out.model_zero_rate = []
  for i in 1..<(self.times.length() - 1) {
    let t = self.times[i]
    let rate = curve.zero_rate(t, @curvebase.Continuous, frequency=@time.Annual)
    out.market_zero_rate.push(rate.rate())
    out.model_zero_rate.push(-@math.ln(model.zerobond(t, time=1.0e-10)) / t)
  }
  out.smile_strikes = []
  out.market_call_premium = []
  out.market_put_premium = []
  out.model_call_premium = []
  out.model_put_premium = []
  out.market_vega = []
  out.market_raw_call_premium = []
  out.market_raw_put_premium = []
  let z = model
    .y_grid(self.settings.y_std_devs, self.settings.y_grid_points)
    .iter()
    .collect()
  for (expiry, point) in self.points {
    // v1.44 appends ATM and annuity on each dirty diagnostic calculation.
    out.atm.push(point.atm)
    out.annuity.push(point.annuity)
    let smile = require_gaussian_input(
      point.smile_section,
      "missing calibrated smile",
    )
    let raw = require_gaussian_input(
      point.raw_smile_section,
      "missing raw smile",
    )
    let utils = @volatility.SmileSectionUtils::new(
      smile,
      moneyness_grid=self.settings.smile_moneyness_checkpoints,
      atm=point.atm,
    )
    let shift = smile.shift()
    let money = utils.money_grid()
    let strikes = []
    let market_calls = []
    let market_puts = []
    let raw_calls = []
    let raw_puts = []
    let model_calls = []
    let model_puts = []
    let vegas = []
    let payoffs = self.diagnostic_payoffs(expiry, point)
    for moneyness in money {
      let strike = if smile.volatility_type() == @volatility.Normal {
        point.atm + moneyness
      } else {
        moneyness * (point.atm + shift) - shift
      }
      strikes.push(strike)
      try {
        raw_calls.push(
          raw.option_price(
            strike,
            option_type=@volatility.Call,
            discount=point.annuity,
          ),
        )
        raw_puts.push(
          raw.option_price(
            strike,
            option_type=@volatility.Put,
            discount=point.annuity,
          ),
        )
      } catch {
        _ => {
          raw_calls.push(0.0)
          raw_puts.push(0.0)
        }
      }
      market_calls.push(
        smile.option_price(
          strike,
          option_type=@volatility.Call,
          discount=point.annuity,
        ),
      )
      market_puts.push(
        smile.option_price(
          strike,
          option_type=@volatility.Put,
          discount=point.annuity,
        ),
      )
      model_calls.push(
        self.diagnostic_option_price(z, payoffs, strike, true, numeraire0),
      )
      model_puts.push(
        self.diagnostic_option_price(z, payoffs, strike, false, numeraire0),
      )
      vegas.push(smile.vega(strike, discount=point.annuity))
    }
    out.smile_strikes.push(strikes)
    out.market_raw_call_premium.push(raw_calls)
    out.market_raw_put_premium.push(raw_puts)
    out.market_call_premium.push(market_calls)
    out.market_put_premium.push(market_puts)
    out.model_call_premium.push(model_calls)
    out.model_put_premium.push(model_puts)
    out.market_vega.push(vegas)
  }
  out.dirty = false
}

///|
/// Writes the calibration trace, the yield curve fit and the smile fit.
pub fn ModelOutputs::format(self : Self) -> String raise @base.QlError {
  let out = StringBuilder()
  let settings = self.settings
  out.write_string("Markov functional model trace output \nModel settings\n")
  out.write_string("Grid points y        : \{settings.y_grid_points}\n")
  out.write_string("Std devs y           : \{settings.y_std_devs}\n")
  out.write_string("Lower rate bound     : \{settings.lower_rate_bound}\n")
  out.write_string("Upper rate bound     : \{settings.upper_rate_bound}\n")
  out.write_string("Gauss Hermite points : \{settings.gauss_hermite_points}\n")
  out.write_string("Digital gap          : \{settings.digital_gap}\n")
  out.write_string("Adjustments          : ")
  let adjustments = [
    (AdjustDigitals, "Digitals "),
    (AdjustYts, "Yts "),
    (ExtrapolatePayoffFlat, "FlatPayoffExt "),
    (NoPayoffExtrapolation, "NoPayoffExt "),
    (KahaleSmile, "Kahale "),
    (SmileExponentialExtrapolation, "SmileExp "),
    (KahaleInterpolation, "KahaleInt "),
    (SmileDeleteArbitragePoints, "SmileDelArb "),
    (SabrSmile, "Sabr"),
  ]
  for (adjustment, name) in adjustments {
    if settings.has(adjustment) {
      out.write_string(name)
    }
  }
  out.write_string("\nSmile moneyness checkpoints: ")
  for i, value in settings.smile_moneyness_checkpoints {
    if i > 0 {
      out.write_char(';')
    }
    out.write_string(value.to_string())
  }
  out.write_char('\n')
  @base.ql_require(!self.dirty, "model outputs are dirty")
  let count = self.expiries.length()
  if count == 0 {
    return out.to_string()
  }
  out.write_string("\nMessages:\n")
  for message in self.messages {
    out.write_string(message)
    out.write_char('\n')
  }
  out.write_string(
    "\nYield termstructure fit:\nexpiry;tenor;atm;annuity;digitalAdj;ytsAdj;marketzerorate;modelzerorate;diff(bp)\n",
  )
  let labels = []
  for i in 0..<count {
    let expiry = self.expiries[i]
    let tenor = self.tenors[i].format_short()
    let market = self.market_zero_rate[i]
    let model = self.model_zero_rate[i]
    let bp = (market - model) * 10000.0
    labels.push("\{expiry}/\{tenor}")
    out.write_string(
      "\{expiry};\{tenor};\{self.atm[i]};\{self.annuity[i]};\{self.digitals_adjustment_factors[i]};\{self.adjustment_factors[i]};\{market};\{model};\{bp}\n",
    )
  }
  out.write_string("\nVolatility smile fit:\n")
  for i, label in labels {
    if i > 0 {
      out.write_char(';')
    }
    out.write_string(
      "strike(\{label});marketCallRaw(\{label};marketCall(\{label});modelCall(\{label});marketPutRaw(\{label});marketPut(\{label});modelPut(\{label});marketVega(\{label})",
    )
  }
  out.write_char('\n')
  for j in 0..<self.smile_strikes[0].length() {
    for i in 0..<count {
      if i > 0 {
        out.write_char(';')
      }
      // Market smiles can have different strike ranges. In C++ the stream
      // operator would read past the end of a shorter row.
      @base.ql_require(
        j < self.smile_strikes[i].length(),
        "missing diagnostic strike \{j} at expiry \{self.expiries[i]}",
      )
      out.write_string(
        "\{self.smile_strikes[i][j]};\{self.market_raw_call_premium[i][j]};\{self.market_call_premium[i][j]};\{self.model_call_premium[i][j]};\{self.market_raw_put_premium[i][j]};\{self.market_put_premium[i][j]};\{self.model_put_premium[i][j]};\{self.market_vega[i][j]}",
      )
    }
    out.write_char('\n')
  }
  out.to_string()
}
