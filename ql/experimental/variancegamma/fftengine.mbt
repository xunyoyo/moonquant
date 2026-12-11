// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
struct FftCachedResult {
  expiry : @time.Date
  payoff_base : @instruments.StrikedTypePayoffBase
  value : Double
}

///|
/// Shared state for the FFT vanilla option engine.
pub struct FFTEngineBase {
  core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  process : &@processes.StochasticProcess1D
  lambda : Double
  priv mut results : Array[FftCachedResult]
  priv mut process_revision : UInt64
}

///|
pub fn FFTEngineBase::new(
  process : &@processes.StochasticProcess1D,
  log_strike_spacing : Double,
) -> FFTEngineBase raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let process_node = @observe.Observable::node(process)
  @observe.Observable::node(core).register_with(process_node)
  {
    core,
    process,
    lambda: log_strike_spacing,
    results: [],
    process_revision: process_node.verify(),
  }
}

///|
/// Implement AbstractPricingEngine::calculate by delegating to
/// FFTEngine::calculate_fft to use the shared pricing algorithm (K0055).
pub(open) trait FFTEngine: @instruments.OneAssetOptionEngine {
  fn fft_base(Self) -> FFTEngineBase
  fn clone(Self) -> &FFTEngine raise
  fn precalculate_expiry(Self, @time.Date) -> Unit raise
  fn complex_fourier_transform(Self, @complex.Complex) -> @complex.Complex raise
  fn discount_factor(Self, @time.Date) -> Double raise
  fn dividend_yield(Self, @time.Date) -> Double raise
  fn calculate_fft(Self) -> Unit raise = _
  fn update(Self) -> Unit = _
  fn precalculate(Self, Array[&@valuation.Instrument]) -> Unit raise = _
}

///|
fn find_cached_result(
  results : Array[FftCachedResult],
  expiry : @time.Date,
  payoff : &@instruments.StrikedTypePayoff,
) -> Double? {
  // Each payoff owns a concrete base that survives trait reboxing (K0056).
  let payoff_base = @instruments.StrikedTypePayoff::striked_type_payoff_base(
    payoff,
  )
  for result in results {
    if result.expiry == expiry &&
      physical_equal(result.payoff_base, payoff_base) {
      return Some(result.value)
    }
  }
  None
}

///|
impl FFTEngine with fn calculate_fft(self) raise {
  let base = self.fft_base()
  let arguments = base.core.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("missing exercise")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.ExerciseType::European,
    "not an European Option",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  @base.ql_require(payoff is Some(_), "non-striked payoff given")
  let payoff = payoff.unwrap()
  let expiry = @valuation.Exercise::last_date(exercise)
  let revision = @observe.Observable::node(base.process).verify()
  if base.process_revision != revision {
    base.results = []
    base.process_revision = revision
  }
  let value = match find_cached_result(base.results, expiry, payoff) {
    Some(value) => value
    None => {
      let option = @options.VanillaOption::new(payoff, exercise)
      let option_ref : &@valuation.Instrument = option
      let engine = self.clone()
      engine.precalculate([option_ref])
      option.set_pricing_engine(engine)
      @valuation.Instrument::npv(option)
    }
  }
  let results = base.core.get_results().instrument_results
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
impl FFTEngine with fn update(self) {
  let base = self.fft_base()
  base.results = []
  @valuation.GenericEngine::update(base.core)
}

///|
impl FFTEngine with fn precalculate(self, option_list) raise {
  let base = self.fft_base()
  base.results = []
  base.process_revision = @observe.Observable::node(base.process).verify()
  let groups : @sorted_map.SortedMap[
    @time.Date,
    Array[&@instruments.StrikedTypePayoff],
  ] = @sorted_map.SortedMap([])
  for instrument in option_list {
    let option = @options.as_vanilla_option(instrument)
    @base.ql_require(option is Some(_), "instrument must be option")
    let option = option.unwrap()
    let exercise = @valuation.OptionInstrument::exercise(option)
    @base.ql_require(
      @valuation.Exercise::type_(exercise) == @valuation.ExerciseType::European,
      "not an European Option",
    )
    let payoff = @instruments.as_striked_type_payoff(
      @valuation.OptionInstrument::payoff(option),
    )
    @base.ql_require(payoff is Some(_), "non-striked payoff given")
    let payoff = payoff.unwrap()
    let expiry = @valuation.Exercise::last_date(exercise)
    let payoffs = groups.get_or_init(expiry, () => [])
    payoffs.push(payoff)
  }
  for expiry, payoffs in groups {
    let mut max_strike = 0.0
    for payoff in payoffs {
      let strike = @instruments.StrikedTypePayoff::strike(payoff)
      if strike > max_strike {
        max_strike = strike
      }
    }
    let n_real = 2.0 * (@core_math.ln(max_strike) + base.lambda) / base.lambda
    let log2_n = (@core_math.ln(n_real) / @core_math.ln(2.0)).to_int() + 1
    let n = 1 << log2_n
    let b = n.to_double() * base.lambda / 2.0
    let eta = 2.0 * @base.M_PI / (base.lambda * n.to_double())
    let df = FFTEngine::discount_factor(self, expiry)
    let div = FFTEngine::dividend_yield(self, expiry)
    FFTEngine::precalculate_expiry(self, expiry)
    let alpha = 1.25
    let input = Array::make(n, @complex.Complex::new(0.0))
    for i in 0..<n {
      let v = eta * i.to_double()
      let weight = eta *
        (
          3.0 +
          (if i % 2 == 0 { -1.0 } else { 1.0 }) -
          (if i == 0 { 1.0 } else { 0.0 })
        ) /
        3.0
      let u = @complex.Complex::new(v, imag=-(alpha + 1.0))
      let psi = FFTEngine::complex_fourier_transform(self, u).mul_real(df) /
        @complex.Complex::new(
          alpha * alpha + alpha - v * v,
          imag=(2.0 * alpha + 1.0) * v,
        )
      input[i] = @complex.Complex::new(0.0, imag=b * v).exp() *
        psi.mul_real(weight)
    }
    let fft = @math.FastFourierTransform::new(log2_n)
    let output = Array::make(n, @complex.Complex::new(0.0))
    fft.transform(input, output)
    let strikes = Array::make(n, 0.0)
    let prices = Array::make(n, 0.0)
    for i in 0..<n {
      let ku = -b + base.lambda * i.to_double()
      prices[i] = @core_math.exp(-alpha * ku) * output[i].real() / @base.M_PI
      strikes[i] = @core_math.exp(ku)
    }
    let interpolation = @interpolations.LinearInterpolation::new(
      strikes, prices,
    )
    for payoff in payoffs {
      let call_price = interpolation.call(
        @instruments.StrikedTypePayoff::strike(payoff),
      )
      let value = match @instruments.TypePayoff::option_type(payoff) {
        @valuation.OptionType::Call => call_price
        @valuation.OptionType::Put => {
          let spot = @processes.StochasticProcess1D::x0(base.process)
          call_price -
          spot * div +
          @instruments.StrikedTypePayoff::strike(payoff) * df
        }
      }
      let payoff_base = @instruments.StrikedTypePayoff::striked_type_payoff_base(
        payoff,
      )
      base.results.push({ expiry, payoff_base, value, })
    }
  }
}
