// Ported from QuantLib v1.44 ql/pricingengines/basket/denglizhoubasketengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/denglizhoubasketengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// Prices European spread baskets using the Deng–Li–Zhou approximation.
pub struct DengLiZhouBasketEngine {
  priv core : BasketEngineCore
  priv processes : Array[@equity.GeneralizedBlackScholesProcess]
  priv correlation : @linear_algebra.Matrix
}

///|
pub fn DengLiZhouBasketEngine::new(
  processes : Array[@equity.GeneralizedBlackScholesProcess],
  correlation : @linear_algebra.Matrix,
) -> Self raise @base.QlError {
  let size = processes.length()
  @base.ql_require(size > 0, "No Black-Scholes process is given.")
  @base.ql_require(
    correlation.rows() == size && correlation.columns() == size,
    "process and correlation matrix must have the same size.",
  )
  let core = basket_engine_core()
  for process in processes {
    core.node.register_with(@observe.Observable::node(process))
  }
  { core, processes: processes.copy(), correlation: correlation.copy(), }
}

///|
pub impl @observe.Observable for DengLiZhouBasketEngine with fn node(self) {
  self.core.node
}

///|
pub impl @options.BasketOptionEngine for DengLiZhouBasketEngine with fn core(
  self,
) {
  self.core
}

///|
pub impl @valuation.AbstractPricingEngine for DengLiZhouBasketEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for DengLiZhouBasketEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
priv struct DengLiZhouAsset {
  weight : Double
  index : Int32
  spot : Double
  dividend : Double
  variance : Double
}

///|
pub fn DengLiZhouBasketEngine::calculate(self : Self) -> Unit raise {
  let args = self.core.get_arguments()
  let exercise = args.exercise.bind(exercise => exercise.as_european_exercise())
  @base.ql_require(exercise is Some(_), "not an European exercise")
  let maturity = @valuation.Exercise::last_date(exercise.unwrap())
  let average = match args.payoff {
    Some(basket) =>
      match @options.as_average_basket_payoff(basket) {
        Some(average) => Some(average)
        None =>
          @options.as_spread_basket_payoff(basket).map(spread => {
            @options.AverageBasketPayoff::new(
              spread.payoff,
              @linear_algebra.QlArray::from_buffer([1.0, -1.0]),
            )
          })
      }
    None => None
  }
  @base.ql_require(
    average is Some(_),
    "average or spread basket payoff expected",
  )
  let average = average.unwrap()
  let size = self.processes.length()
  let weights = average.weights()
  @base.ql_require(
    size == weights.length() && size > 1,
    "wrong number of weights arguments in payoff",
  )
  let extractor = VectorBsmProcessExtractor::new(self.processes)
  let spots = extractor.getSpot()
  let dividends = extractor.getDividendYieldDf(maturity)
  let variances = extractor.getBlackVariance(maturity)
  let discount = extractor.getInterestRateDf(maturity)
  let assets : Array[DengLiZhouAsset] = Array::new(capacity=size + 1)
  for i in 0..<size {
    assets.push({
      weight: weights[i],
      index: i,
      spot: spots[i],
      dividend: dividends[i],
      variance: variances[i],
    })
  }

  let payoff = @instruments.as_plain_vanilla_payoff(average.payoff)
  @base.ql_require(payoff is Some(_), "non-plain vanilla payoff given")
  let payoff = payoff.unwrap()
  let payoff_strike = @instruments.StrikedTypePayoff::strike(payoff)
  let correlation = if payoff_strike < 0.0 {
    // Move the negative strike to the positive side as a deterministic asset.
    assets.push({
      weight: 1.0,
      index: size,
      spot: -payoff_strike,
      dividend: discount,
      variance: 0.0,
    })
    let extended = @linear_algebra.Matrix::new(size + 1, size + 1)
    for i in 0..<size {
      for j in 0..<size {
        extended[(i, j)] = self.correlation[(i, j)]
      }
    }
    extended[(size, size)] = 1.0
    extended
  } else {
    self.correlation
  }
  let strike = if payoff_strike > 0.0 { payoff_strike } else { 0.0 }
  // QuantLib sorts descending by weight, then by the original asset index.
  assets.sort_by((left, right) => {
    if left.weight < right.weight {
      1
    } else if right.weight < left.weight {
      -1
    } else {
      right.index.compare(left.index)
    }
  })
  let mut positive = 0
  for asset in assets {
    if !(asset.weight > 0.0) {
      break
    }
    positive += 1
  }
  @base.ql_require(
    positive > 0,
    "at least one positive asset weight must be given",
  )
  @base.ql_require(
    positive < assets.length(),
    "at least one negative asset weight must be given",
  )

  let remaining = assets.length() - positive
  let reduced_spots = @linear_algebra.QlArray::new(remaining + 1)
  let reduced_dividends = @linear_algebra.QlArray::new(remaining + 1)
  let reduced_variances = @linear_algebra.QlArray::new(remaining + 1)
  let reduced_correlation = @linear_algebra.Matrix::new(
    remaining + 1,
    remaining + 1,
  )
  if positive > 1 {
    let forwards = @linear_algebra.QlArray::new(positive)
    let vol = @linear_algebra.QlArray::new(positive)
    let mut spot_sum = 0.0
    let mut forward_sum = 0.0
    for i in 0..<positive {
      let asset = assets[i]
      vol[i] = asset.variance.sqrt()
      forwards[i] = asset.weight * asset.spot * asset.dividend / discount
      spot_sum += asset.weight * asset.spot
      forward_sum += forwards[i]
    }
    let mut variance = 0.0
    for i in 0..<positive {
      for j in 0..<positive {
        variance += vol[i] *
          vol[j] *
          forwards[i] *
          forwards[j] *
          correlation[(assets[i].index, assets[j].index)]
      }
    }
    variance /= forward_sum * forward_sum
    reduced_spots[0] = spot_sum
    reduced_dividends[0] = forward_sum / spot_sum * discount
    reduced_variances[0] = variance
    reduced_correlation[(0, 0)] = 1.0
    for i in 0..<remaining {
      let mut covariance = 0.0
      for j in 0..<positive {
        covariance += correlation[(assets[positive + i].index, assets[j].index)] *
          vol[j] *
          forwards[j]
      }
      let rho = 1.0.min(
        (-1.0).max(covariance / (variance.sqrt() * forward_sum)),
      )
      reduced_correlation[(i + 1, 0)] = rho
      reduced_correlation[(0, i + 1)] = rho
    }
  } else {
    let first = assets[0]
    reduced_spots[0] = (first.weight * first.spot).abs()
    reduced_dividends[0] = first.dividend
    reduced_variances[0] = first.variance
    for i in 0..<=remaining {
      let rho = correlation[(assets[i].index, first.index)]
      reduced_correlation[(0, i)] = rho
      reduced_correlation[(i, 0)] = rho
    }
  }
  for i in 0..<remaining {
    let asset = assets[positive + i]
    reduced_spots[i + 1] = (asset.weight * asset.spot).abs()
    reduced_dividends[i + 1] = asset.dividend
    reduced_variances[i + 1] = asset.variance
    for j in 0..<remaining {
      reduced_correlation[(i + 1, j + 1)] = correlation[(
          asset.index,
          assets[positive + j].index,
        )]
    }
  }

  let call_value = deng_li_zhou_call(
    reduced_spots.log(),
    discount,
    reduced_dividends,
    reduced_variances,
    reduced_correlation,
    strike,
  )
  let price = if @instruments.TypePayoff::option_type(payoff) == @valuation.Call {
    call_value
  } else {
    let mut negative_forward = 0.0
    for i in 1..<=remaining {
      negative_forward += reduced_spots[i] * reduced_dividends[i]
    }
    let forward = reduced_spots[0] * reduced_dividends[0] -
      discount * strike -
      negative_forward
    call_value - forward
  }
  let value = if price > 0.0 { price } else { 0.0 }
  self.core.get_results().instrument_results.set_values(value~)
}

///|
fn deng_li_zhou_integral(
  u : Double,
  trace_f2 : Double,
  d : @linear_algebra.Matrix,
  df : @linear_algebra.Matrix,
  row : Int32,
  density : @distributions.NormalDistribution,
  normal : @distributions.CumulativeNormalDistribution,
) -> Double {
  let mut d2 = 0.0
  let mut vfv = 0.0
  let mut vffv = 0.0
  for j in 0..<d.columns() {
    d2 += d[(row, j)] * d[(row, j)]
    vfv += df[(row, j)] * d[(row, j)]
    vffv += df[(row, j)] * d[(row, j)]
  }
  let psi = 1.0 / (1.0 + d2)
  let sqrt_psi = psi.sqrt()
  let density_value = density.evaluate(u * sqrt_psi)
  let j0 = normal.evaluate(u * sqrt_psi)
  let j1 = psi * sqrt_psi * (psi * u * u - 1.0) * vfv * density_value
  let j2 = u *
    psi *
    sqrt_psi *
    density_value *
    (
      2.0 * trace_f2 +
      vfv *
      vfv *
      (
        @ql_math.squared(@ql_math.squared(psi * u)) -
        10.0 * psi * psi * psi * u * u +
        15.0 * psi * psi
      ) +
      vffv * (4.0 * psi * psi * u * u - 12.0 * psi)
    )
  j0 + j1 - 0.5 * j2
}

///|
fn deng_li_zhou_call(
  log_spots : @linear_algebra.QlArray,
  discount : Double,
  dividends : @linear_algebra.QlArray,
  variances : @linear_algebra.QlArray,
  correlation : @linear_algebra.Matrix,
  strike : Double,
) -> Double raise {
  let mu = log_spots +
    dividends.div_scalar(discount).log() -
    variances.scalar_mul(0.5)
  let nu = variances.sqrt()
  let size = log_spots.length() - 1
  let mut r = 0.0
  for i in 1..<=size {
    r += @math.exp(mu[i])
  }
  let sig11 = @linear_algebra.Matrix::new(size, size)
  let sig10 = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    sig10[i] = correlation[(0, i + 1)]
    for j in 0..<size {
      sig11[(i, j)] = correlation[(i + 1, j + 1)]
    }
  }
  let sqrt_sig11 = @optimization.pseudoSqrt(
    sig11,
    salvaging_algorithm=@optimization.Principal,
  )
  let inverse_sig10 = @linear_algebra.cholesky_solve_for(
    @linear_algebra.cholesky_decomposition(sig11),
    sig10,
  )
  let sig_xy = 1.0 - sig10.dot_product(inverse_sig10)
  @base.ql_require(sig_xy > 0.0, "approximation loses validity")
  let sqrt_sig_xy = sig_xy.sqrt()
  let a = -0.5 / sqrt_sig_xy
  let level = r + strike
  let e = @linear_algebra.Matrix::new(size, size)
  for i in 1..<=size {
    for j in i..<=size {
      let diagonal = if i == j {
        @ql_math.squared(nu[j]) * @math.exp(mu[j]) / (nu[0] * level)
      } else {
        0.0
      }
      let value = a *
        (
          diagonal -
          nu[i] *
          nu[j] *
          @math.exp(mu[i] + mu[j]) /
          (nu[0] * @ql_math.squared(level))
        )
      e[(i - 1, j - 1)] = value
      e[(j - 1, i - 1)] = value
    }
  }
  let f = sqrt_sig11.mul_checked(e).mul_checked(sqrt_sig11)
  let mut trace_f = 0.0
  let mut trace_f2 = 0.0
  for i in 0..<size {
    trace_f += f[(i, i)]
    let mut upper = 0.0
    for j in (i + 1)..<size {
      upper += @ql_math.squared(f[(i, j)])
    }
    trace_f2 += @ql_math.squared(f[(i, i)]) + 2.0 * upper
  }

  let c = -(@math.ln(level) - mu[0]) / (nu[0] * sqrt_sig_xy)
  let negative_terms = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    negative_terms[i] = @math.exp(mu[i + 1]) * nu[i + 1]
  }
  let d = (inverse_sig10 - negative_terms.div_scalar(nu[0] * level)).div_scalar(
    sqrt_sig_xy,
  )
  let e_sig10 = e.mul_vector(sig10)
  let e_sig11 = e.mul_checked(sig11)
  let sig11_d = sig11.mul_vector(d)
  let offsets = @linear_algebra.QlArray::new(size + 2)
  offsets[0] = c +
    trace_f +
    nu[0] * sqrt_sig_xy +
    nu[0] * sig10.dot_product(d) +
    @ql_math.squared(nu[0]) * sig10.dot_product(e_sig10)
  offsets[size + 1] = c + trace_f

  let directions = [sqrt_sig11.mul_vector(d + e_sig10.scalar_mul(2.0 * nu[0]))]
  for k in 1..<=size {
    let column = @linear_algebra.QlArray::from_iter(e_sig11.column_iter(k - 1))
    let row = @linear_algebra.QlArray::from_iter(sig11.row_iter(k - 1))
    offsets[k] = c +
      trace_f +
      nu[k] * sig11_d[k - 1] +
      @ql_math.squared(nu[k]) * row.dot_product(column)
    directions.push(sqrt_sig11.mul_vector(d + column.scalar_mul(2.0 * nu[k])))
  }
  directions.push(sqrt_sig11.mul_vector(d))
  let dm = @linear_algebra.Matrix::new(size + 2, size)
  for k in 0..<(size + 2) {
    for j in 0..<size {
      dm[(k, j)] = directions[k][j]
    }
  }
  let df = dm.mul_checked(f)
  let density = @distributions.NormalDistribution::new()
  let normal = @distributions.CumulativeNormalDistribution::new()
  let integral = k => {
    deng_li_zhou_integral(offsets[k], trace_f2, dm, df, k, density, normal)
  }
  let mut value = discount *
    @math.exp(mu[0] + 0.5 * @ql_math.squared(nu[0])) *
    integral(0) -
    strike * discount * integral(size + 1)
  for k in 1..<=size {
    value -= discount *
      @math.exp(mu[k] + 0.5 * @ql_math.squared(nu[k])) *
      integral(k)
  }
  value
}
