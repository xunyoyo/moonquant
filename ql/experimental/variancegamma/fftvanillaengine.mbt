// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
/// FFT pricing engine for vanilla options under a Black-Scholes process.
pub struct FFTVanillaEngine {
  priv base : FFTEngineBase
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut dividend_discount : Double
  priv mut risk_free_discount : Double
  priv mut time : Double
  priv mut variance : Double
}

///|
pub fn FFTVanillaEngine::new(
  process : &@processes.StochasticProcess1D,
  log_strike_spacing~ : Double = 0.001,
) -> FFTVanillaEngine raise @base.QlError {
  let black_scholes_process = @equity.as_generalized_black_scholes_process(
    process,
  )
  @base.ql_require(
    black_scholes_process is Some(_),
    "Generalized Black-Scholes process required",
  )
  {
    base: FFTEngineBase::new(process, log_strike_spacing),
    process: black_scholes_process.unwrap(),
    dividend_discount: 0.0,
    risk_free_discount: 0.0,
    time: 0.0,
    variance: 0.0,
  }
}

///|
pub fn FFTVanillaEngine::clone(self : FFTVanillaEngine) -> &FFTEngine raise {
  FFTVanillaEngine::new(self.base.process, log_strike_spacing=self.base.lambda)
}

///|
pub impl @observe.Observable for FFTVanillaEngine with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @instruments.OneAssetOptionEngine for FFTVanillaEngine with fn core(
  self,
) {
  self.base.core
}

///|
pub impl @valuation.AbstractPricingEngine for FFTVanillaEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FFTVanillaEngine with fn calculate(
  self,
) raise {
  FFTEngine::calculate_fft(self)
}

///|
pub impl @valuation.AbstractPricingEngine for FFTVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl FFTEngine for FFTVanillaEngine with fn fft_base(self) {
  self.base
}

///|
pub impl FFTEngine for FFTVanillaEngine with fn clone(self) raise {
  self.clone()
}

///|
pub impl FFTEngine for FFTVanillaEngine with fn precalculate_expiry(
  self,
  expiry,
) raise {
  self.dividend_discount = self.process.dividend_yield().get().discount(expiry)
  self.risk_free_discount = self.process.risk_free_rate().get().discount(expiry)
  self.time = @curvebase.TermStructure::time_from_reference(
    self.process.risk_free_rate().get(),
    expiry,
  )
  let volatility = self.process.black_volatility().get()
  let constant_volatility = volatility.as_black_constant_vol()
  @base.ql_require(
    constant_volatility is Some(_),
    "Constant volatility required",
  )
  let volatility = @equityfx.BlackVolTermStructure::black_vol_time(
    constant_volatility.unwrap(),
    0.0,
    0.0,
  )
  self.variance = volatility * volatility
}

///|
pub impl FFTEngine for FFTVanillaEngine with fn complex_fourier_transform(
  self,
  u,
) raise {
  let imaginary_unit = @complex.Complex::new(0.0, imag=1.0)
  let spot = @processes.StochasticProcess1D::x0(self.base.process)
  let imaginary_u = imaginary_unit * u
  let exponent = imaginary_u.mul_real(
      @core_math.ln(spot) - self.variance * self.time / 2.0,
    ) -
    (u.mul_real(self.variance) * u).mul_real(self.time).div_real(2.0)
  let dividend_ratio = self.dividend_discount / self.risk_free_discount
  exponent.exp() *
  (imaginary_u * @complex.Complex::new(dividend_ratio).log()).exp()
}

///|
pub impl FFTEngine for FFTVanillaEngine with fn discount_factor(self, expiry) raise {
  self.process.risk_free_rate().get().discount(expiry)
}

///|
pub impl FFTEngine for FFTVanillaEngine with fn dividend_yield(self, expiry) raise {
  self.process.dividend_yield().get().discount(expiry)
}
