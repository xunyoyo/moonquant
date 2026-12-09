// Ported from QuantLib v1.44 ql/pricingengines/basket/choibasketengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/choibasketengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// Choi's Gaussian quadrature engine for European weighted basket options.
pub struct ChoiBasketEngine {
  priv core : BasketEngineCore
  priv processes : Array[@equity.GeneralizedBlackScholesProcess]
  priv correlation : @linear_algebra.Matrix
  priv lambda : Double
  priv max_integration_steps : Int32
  priv calc_forward_delta : Bool
  priv control_variate : Bool
}

///|
pub fn ChoiBasketEngine::new(
  processes : Array[@equity.GeneralizedBlackScholesProcess],
  correlation : @linear_algebra.Matrix,
  lambda~ : Double = 10.0,
  max_nr_integration_steps~ : Int32 = 2147483647,
  calc_fwd_delta~ : Bool = false,
  control_variate~ : Bool = false,
) -> Self raise @base.QlError {
  let n = processes.length()
  @base.ql_require(n > 0, "No Black-Scholes process is given.")
  @base.ql_require(
    n == correlation.rows() && correlation.rows() == correlation.columns(),
    "process and correlation matrix must have the same size.",
  )
  @base.ql_require(lambda > 0.0, "lambda must be positive")
  let core = basket_engine_core()
  for process in processes {
    core.node.register_with(@observe.Observable::node(process))
  }
  {
    core,
    processes: processes.copy(),
    correlation: correlation.copy(),
    lambda,
    max_integration_steps: max_nr_integration_steps,
    calc_forward_delta: calc_fwd_delta || control_variate,
    control_variate,
  }
}

///|
pub impl @observe.Observable for ChoiBasketEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for ChoiBasketEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for ChoiBasketEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.BasketOptionEngine for ChoiBasketEngine with fn core(self) {
  self.core
}

///|
pub fn ChoiBasketEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise.as_european_exercise()
    None => None
  }
  @base.ql_require(exercise is Some(_), "not an European exercise")
  let exercise = exercise.unwrap()
  let maturity = @valuation.Exercise::last_date(exercise)
  let extractor = VectorBsmProcessExtractor::new(self.processes)
  let spots = extractor.getSpot()
  let dividend_discounts = extractor.getDividendYieldDf(maturity)
  let risk_free_discount = extractor.getInterestRateDf(maturity)
  let standard_deviations = extractor.getBlackVariance(maturity).sqrt()
  for i in 0..<standard_deviations.length() {
    standard_deviations.set(
      i,
      standard_deviations[i].max(@base.QL_EPSILON * @base.QL_EPSILON),
    )
  }
  let forwards = (spots * dividend_discounts).div_scalar(risk_free_discount)
  let average_payoff = match arguments.payoff {
    Some(payoff) =>
      match @options.as_average_basket_payoff(payoff) {
        Some(average) => average
        None =>
          match @options.as_spread_basket_payoff(payoff) {
            Some(spread) => {
              let weights = @linear_algebra.QlArray::new(2)
              weights.set(0, 1.0)
              weights.set(1, -1.0)
              @options.AverageBasketPayoff::new(
                @options.BasketPayoff::base_payoff(spread),
                weights,
              )
            }
            None => @base.ql_fail("average or spread basket payoff expected")
          }
      }
    None => @base.ql_fail("average or spread basket payoff expected")
  }
  let weights = average_payoff.weights()
  let n = self.processes.length()
  @base.ql_require(
    n == weights.length() && n > 1,
    "wrong number of weights arguments in payoff",
  )
  let weighted_forwards = weights * forwards
  let g = weighted_forwards.div_scalar(weighted_forwards.norm2())
  let covariance = @linear_algebra.Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      covariance.set(
        (i, j),
        standard_deviations[i] *
        self.correlation.at((i, j)) *
        standard_deviations[j],
      )
    }
  }
  let mut v_star = covariance.mul_vector(g)
  v_star = v_star.div_scalar(g.dot_product(v_star).sqrt())
  let cholesky = @linear_algebra.cholesky_decomposition(covariance)
  let eps = 100.0 * @base.QL_EPSILON.sqrt()
  let tolerance = 100.0 * @base.QL_EPSILON.sqrt()
  let q1 = @linear_algebra.QlArray::new(n)
  let mut flipped = false
  for i in 0..<n {
    let sign_g = if g[i] > 0.0 { 1.0 } else if g[i] < 0.0 { -1.0 } else { 0.0 }
    if sign_g * v_star[i] < tolerance * standard_deviations[i] {
      flipped = true
      v_star.set(i, eps * sign_g * standard_deviations[i])
    }
  }
  if flipped {
    for i in 0..<n {
      let mut inner = 0.0
      for j in 0..<i {
        inner += cholesky.at((i, j)) * q1[j]
      }
      q1.set(i, (v_star[i] - inner) / cholesky.at((i, i)))
    }
    v_star = v_star.div_scalar(q1.norm2())
  } else {
    let transposed = @linear_algebra.transpose(cholesky)
    let transposed_product = transposed.mul_vector(g)
    for i in 0..<n {
      q1.set(i, transposed_product[i])
    }
  }
  q1.div_scalar_assign(q1.norm2())
  let e1 = @linear_algebra.QlArray::new(n)
  e1.set(0, 1.0)
  let reflection = @linear_algebra.HouseholderReflection::new(e1)
  let householder = @linear_algebra.HouseholderTransformation::new(
    reflection.reflectionVector(q1),
  )
  let full_rotation = householder.getMatrix()
  let rotation = @linear_algebra.Matrix::new(n, n - 1)
  for i in 0..<n {
    for j in 0..<(n - 1) {
      rotation.set((i, j), full_rotation.at((i, j + 1)))
    }
  }
  let svd = @linear_algebra.SVD::new(cholesky.mul_checked(rotation))
  let left_vectors = svd.u()
  let singular_values = svd.singularValues()
  let v = @linear_algebra.Matrix::new(n, n - 1)
  for i in 0..<n {
    for j in 0..<(n - 1) {
      v.set((i, j), left_vectors.at((i, j)) * singular_values[j])
    }
  }
  let alpha = 1.0 / g.dot_product(v_star).abs()
  let mut current_lambda = self.lambda
  let orders = Array::make(n - 1, 1)
  let mut order_product = self.max_integration_steps.to_int64() + 1L
  while order_product > self.max_integration_steps.to_int64() {
    let int_scale = current_lambda * alpha
    order_product = 1
    for i in 0..<(n - 1) {
      let order = (1.0 + int_scale * singular_values[i] + 0.5).to_int()
      orders[i] = order
      order_product *= order.to_int64()
    }
    current_lambda *= 0.9
    @base.ql_require(
      current_lambda / self.lambda > 1.0e-10,
      "can not rescale lambda to fit max integration order",
    )
  }

  let spot_quotes = Array::make(n, @quotes.SimpleQuote::new(None))
  let one_factor_processes = Array::make(n, self.processes[0])
  for i in 0..<n {
    let process = self.processes[i]
    let quote = @quotes.SimpleQuote::new(Some(forwards[i]))
    spot_quotes[i] = quote
    let vol_structure = process.black_volatility().get()
    let year_fraction = @curvebase.TermStructure::time_from_reference(
      vol_structure, maturity,
    )
    let vol = v_star[i] / year_fraction.sqrt()
    let volatility_quote = @quotes.SimpleQuote::new(Some(vol))
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
      @curvebase.TermStructure::reference_date(vol_structure),
      @curvebase.TermStructure::calendar(vol_structure),
      @quotes.quote_handle(volatility_quote),
      @curvebase.TermStructure::day_counter(vol_structure),
    )
    let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(fn(
        curve : &@equityfx.BlackVolTermStructure,
      ) {
        @observe.Observable::node(curve)
      },
    )
    volatility_handle.link_to(Some(vol_curve))
    let black_process = @equity.BlackProcess::new(
      @quotes.quote_handle(quote),
      process.risk_free_rate(),
      volatility_handle,
    )
    let process_1d : &@processes.StochasticProcess1D = black_process
    one_factor_processes[i] = @equity.as_generalized_black_scholes_process(
      process_1d,
    ).unwrap()
  }
  let option = @options.BasketOption::new(average_payoff, exercise)
  option.set_pricing_engine(
    SingleFactorBsmBasketEngine::new(one_factor_processes),
  )
  let variance_correction = @linear_algebra.QlArray::new(n)
  for i in 0..<n {
    let mut sum_squares = 0.0
    for j in 0..<(n - 1) {
      let element = v.at((i, j))
      sum_squares += element * element
    }
    variance_correction.set(i, 0.5 * sum_squares)
  }
  let integration = @integrals.MultiDimGaussianIntegration::new(orders, order => {
    @integrals.GaussianQuadrature::new(
      order,
      @integrals.GaussHermitePolynomial::new(),
    )
  })
  let norm_factor = @math.pow(@math.PI, -0.5 * (n - 1).to_double())
  let d_store = Array::new()
  let price_integrand = fn(z : Array[Double]) raise {
    let correlated = v.mul_vector(@linear_algebra.QlArray::from_iter(z.iter()))
    for i in 0..<n {
      let forward = @math.exp(
          -2.0.sqrt() * correlated[i] - variance_correction[i],
        ) *
        forwards[i]
      spot_quotes[i].set_value(forward)
    }
    match @valuation.Instrument::result(option, "d") {
      @valuation.Real(d) => d_store.push(d)
      _ => @base.ql_fail("missing one-factor basket boundary")
    }
    @math.exp(-z.iter().fold(init=0.0, (sum, value) => sum + value * value)) *
    @valuation.Instrument::npv(option)
  }
  let result_value = integration.call(price_integrand) * norm_factor
  let results = self.core.get_results().instrument_results
  results.set_values(value=result_value)
  if self.calc_forward_delta {
    let payoff = @instruments.as_plain_vanilla_payoff(
      @options.BasketPayoff::base_payoff(average_payoff),
    )
    @base.ql_require(payoff is Some(_), "non-plain vanilla payoff given")
    let payoff = payoff.unwrap()
    let put_indicator = if @instruments.TypePayoff::option_type(payoff) ==
      @valuation.Call {
      0.0
    } else {
      -1.0
    }
    let normal = @distributions.CumulativeNormalDistribution::new()
    let forward_delta = @linear_algebra.QlArray::new(n)
    for k in 0..<n {
      let mut d_store_counter = 0
      let delta_integrand = fn(z : Array[Double]) raise {
        let d = d_store[d_store_counter]
        d_store_counter += 1
        let mut vz = 0.0
        for j in 0..<(n - 1) {
          vz += v.at((k, j)) * z[j]
        }
        let f = @math.exp(-2.0.sqrt() * vz - variance_correction[k])
        let mut z_norm = 0.0
        for j in 0..<z.length() {
          z_norm += z[j] * z[j]
        }
        @math.exp(-z_norm) * f * normal.evaluate(d + v_star[k])
      }
      let delta = risk_free_discount *
        weights[k] *
        (integration.call(delta_integrand) * norm_factor + put_indicator)
      forward_delta.set(k, delta)
      results.additional_results["forwardDelta " + k.to_string()] = @valuation.Real(
        delta,
      )
    }
    if self.control_variate {
      let f_hat = @linear_algebra.QlArray::new(n)
      for k in 0..<n {
        let f_hat_integrand = fn(z : Array[Double]) raise {
          let mut vz = 0.0
          let mut z_norm = 0.0
          for j in 0..<(n - 1) {
            vz += v.at((k, j)) * z[j]
            z_norm += z[j] * z[j]
          }
          @math.exp(-z_norm - 2.0.sqrt() * vz - variance_correction[k])
        }
        f_hat.set(k, integration.call(f_hat_integrand) * norm_factor)
      }
      let correction = forward_delta * forwards * f_hat.sub_scalar(1.0)
      results.set_values(
        value=result_value -
          correction.iter().fold(init=0.0, (sum, value) => sum + value),
      )
    }
  }
}
