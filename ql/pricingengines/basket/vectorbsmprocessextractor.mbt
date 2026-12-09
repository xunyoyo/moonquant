// Ported from QuantLib v1.44 ql/pricingengines/basket/vectorbsmprocessextractor.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/vectorbsmprocessextractor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// Extracts spot, variance and discount data from a collection of Black-Scholes processes.
pub struct VectorBsmProcessExtractor {
  priv processes : Array[@equity.GeneralizedBlackScholesProcess]
}

///|
pub fn VectorBsmProcessExtractor::new(
  processes : Array[@equity.GeneralizedBlackScholesProcess],
) -> VectorBsmProcessExtractor {
  { processes: processes.copy(), }
}

///|
fn VectorBsmProcessExtractor::extract_processes(
  self : VectorBsmProcessExtractor,
  extract : (@equity.GeneralizedBlackScholesProcess) -> Double raise @base.QlError,
) -> @linear_algebra.QlArray raise @base.QlError {
  let values = @linear_algebra.QlArray::new(self.processes.length())
  for index in 0..<self.processes.length() {
    values.set(index, extract(self.processes[index]))
  }
  values
}

///|
pub fn VectorBsmProcessExtractor::getSpot(
  self : VectorBsmProcessExtractor,
) -> @linear_algebra.QlArray raise {
  self.extract_processes(process => @processes.StochasticProcess1D::x0(process))
}

///|
pub fn VectorBsmProcessExtractor::getBlackVariance(
  self : VectorBsmProcessExtractor,
  maturity : @time.Date,
) -> @linear_algebra.QlArray raise {
  self.extract_processes(process => {
    let vol = process.black_volatility().get()
    let spot = @processes.StochasticProcess1D::x0(process)
    @equityfx.BlackVolTermStructure::black_variance(vol, maturity, spot)
  })
}

///|
pub fn VectorBsmProcessExtractor::getBlackStdDev(
  self : VectorBsmProcessExtractor,
  maturity : @time.Date,
) -> @linear_algebra.QlArray raise {
  self.extract_processes(process => {
    let vol = process.black_volatility().get()
    let time = @curvebase.TermStructure::time_from_reference(vol, maturity)
    let spot = @processes.StochasticProcess1D::x0(process)
    @equityfx.BlackVolTermStructure::black_vol(vol, maturity, spot) *
    time.sqrt()
  })
}

///|
pub fn VectorBsmProcessExtractor::getDividendYieldDf(
  self : VectorBsmProcessExtractor,
  maturity : @time.Date,
) -> @linear_algebra.QlArray raise {
  self.extract_processes(process => {
    @yield.YieldTermStructure::discount(
      process.dividend_yield().get(),
      maturity,
    )
  })
}

///|
pub fn VectorBsmProcessExtractor::getInterestRateDf(
  self : VectorBsmProcessExtractor,
  maturity : @time.Date,
) -> Double raise {
  let discounts = self.extract_processes(process => {
    @yield.YieldTermStructure::discount(
      process.risk_free_rate().get(),
      maturity,
    )
  })
  @base.ql_require(!discounts.is_empty(), "empty process array")
  for index in 1..<discounts.length() {
    @base.ql_require(
      @ql_math.close_enough(discounts[index], discounts[index - 1]),
      "interest rates need to be the same for all underlyings",
    )
  }
  discounts[0]
}
