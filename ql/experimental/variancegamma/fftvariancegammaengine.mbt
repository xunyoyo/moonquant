// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftvariancegammaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftvariancegammaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
/// FFT pricing engine for vanilla options under a Variance-Gamma process.
pub struct FFTVarianceGammaEngine {
  priv base : FFTEngineBase
  priv process : VarianceGammaProcess
  priv mut dividend_discount : Double
  priv mut risk_free_discount : Double
  priv mut time : Double
  priv mut sigma : Double
  priv mut nu : Double
  priv mut theta : Double
}

///|
pub fn FFTVarianceGammaEngine::new(
  process : VarianceGammaProcess,
  log_strike_spacing~ : Double = 0.001,
) -> FFTVarianceGammaEngine raise @base.QlError {
  {
    base: FFTEngineBase::new(process, log_strike_spacing),
    process,
    dividend_discount: 0.0,
    risk_free_discount: 0.0,
    time: 0.0,
    sigma: 0.0,
    nu: 0.0,
    theta: 0.0,
  }
}

///|
pub fn FFTVarianceGammaEngine::clone(
  self : FFTVarianceGammaEngine,
) -> &FFTEngine raise {
  FFTVarianceGammaEngine::new(self.process, log_strike_spacing=self.base.lambda)
}

///|
pub impl @observe.Observable for FFTVarianceGammaEngine with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @instruments.OneAssetOptionEngine for FFTVarianceGammaEngine with fn core(
  self,
) {
  self.base.core
}

///|
pub impl @valuation.AbstractPricingEngine for FFTVarianceGammaEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FFTVarianceGammaEngine with fn calculate(
  self,
) raise {
  FFTEngine::calculate_fft(self)
}

///|
pub impl @valuation.AbstractPricingEngine for FFTVarianceGammaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl FFTEngine for FFTVarianceGammaEngine with fn fft_base(self) {
  self.base
}

///|
pub impl FFTEngine for FFTVarianceGammaEngine with fn clone(self) raise {
  self.clone()
}

///|
pub impl FFTEngine for FFTVarianceGammaEngine with fn precalculate_expiry(
  self,
  expiry,
) raise {
  self.dividend_discount = self.process.dividend_yield().get().discount(expiry)
  self.risk_free_discount = self.process.risk_free_rate().get().discount(expiry)
  self.time = @curvebase.TermStructure::time_from_reference(
    self.process.risk_free_rate().get(),
    expiry,
  )
  self.sigma = self.process.sigma()
  self.nu = self.process.nu()
  self.theta = self.process.theta()
}

///|
pub impl FFTEngine for FFTVarianceGammaEngine with fn complex_fourier_transform(
  self,
  u,
) raise {
  let imaginary_unit = @complex.Complex::new(0.0, imag=1.0)
  let spot = @processes.StochasticProcess1D::x0(self.base.process)
  let omega = @core_math.ln(
      1.0 - self.theta * self.nu - self.sigma * self.sigma * self.nu / 2.0,
    ) /
    self.nu
  let imaginary_u = imaginary_unit * u
  let drift = imaginary_u.mul_real(@core_math.ln(spot) + omega * self.time)
  let dividend_ratio = self.dividend_discount / self.risk_free_discount
  let dividend = (imaginary_u * @complex.Complex::new(dividend_ratio).log()).exp()
  let skew = imaginary_unit.mul_real(self.theta).mul_real(self.nu) * u
  let diffusion = (u.mul_real(self.sigma * self.sigma * self.nu) * u).div_real(
    2.0,
  )
  let characteristic = @complex.Complex::real_sub(1.0, skew) + diffusion
  drift.exp() * dividend * characteristic.pow_real(-self.time / self.nu)
}

///|
pub impl FFTEngine for FFTVarianceGammaEngine with fn discount_factor(
  self,
  expiry,
) raise {
  self.process.risk_free_rate().get().discount(expiry)
}

///|
pub impl FFTEngine for FFTVarianceGammaEngine with fn dividend_yield(
  self,
  expiry,
) raise {
  self.process.dividend_yield().get().discount(expiry)
}
