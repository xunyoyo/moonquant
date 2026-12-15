// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/bumpinstrumentjacobian.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/bumpinstrumentjacobian.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
pub(all) struct Swaption {
  mut startIndex_ : Int32
  mut endIndex_ : Int32
}

///|
pub fn Swaption::new(start_index : Int32, end_index : Int32) -> Self {
  { startIndex_: start_index, endIndex_: end_index, }
}

///|
pub fn Swaption::start_index(self : Self) -> Int32 {
  self.startIndex_
}

///|
pub fn Swaption::end_index(self : Self) -> Int32 {
  self.endIndex_
}

///|
pub(all) struct Cap {
  mut startIndex_ : Int32
  mut endIndex_ : Int32
  mut strike_ : Double
}

///|
pub fn Cap::new(
  start_index : Int32,
  end_index : Int32,
  strike : Double,
) -> Self {
  { startIndex_: start_index, endIndex_: end_index, strike_: strike, }
}

///|
pub fn Cap::start_index(self : Self) -> Int32 {
  self.startIndex_
}

///|
pub fn Cap::end_index(self : Self) -> Int32 {
  self.endIndex_
}

///|
pub fn Cap::strike(self : Self) -> Double {
  self.strike_
}

///|
pub struct VolatilityBumpInstrumentJacobian {
  priv bumps : VegaBumpCollection
  priv swaptions : Array[Swaption]
  priv caps : Array[Cap]
  priv computed : Array[Bool]
  priv mut all_computed : Bool
  priv derivatives : Array[Array[Double]]
  priv one_percent_bumps : Array[Array[Double]]
  priv bump_matrix : @linear_algebra.Matrix
}

///|
pub fn VolatilityBumpInstrumentJacobian::new(
  bumps : VegaBumpCollection,
  swaptions : ArrayView[Swaption],
  caps : ArrayView[Cap],
) -> Self raise @base.QlError {
  let number_instruments = swaptions.length() + caps.length()
  let number_bumps = bumps.number_bumps()
  let derivatives = Array::makei(number_instruments, _ => {
    Array::make(number_bumps, 0.0)
  })
  {
    bumps,
    swaptions: swaptions.to_owned(),
    caps: caps.to_owned(),
    computed: Array::make(number_instruments, false),
    all_computed: false,
    one_percent_bumps: Array::makei(number_instruments, _ => {
      Array::make(number_bumps, 0.0)
    }),
    derivatives,
    bump_matrix: @linear_algebra.Matrix::new(number_instruments, number_bumps),
  }
}

///|
pub fn VolatilityBumpInstrumentJacobian::getInputBumps(
  self : Self,
) -> VegaBumpCollection {
  self.bumps
}

///|
pub fn VolatilityBumpInstrumentJacobian::derivativesVolatility(
  self : Self,
  index : Int32,
) -> Array[Double] raise @base.QlError {
  let number_instruments = self.swaptions.length() + self.caps.length()
  @base.ql_require(
    index >= 0 && index < number_instruments,
    "too high index passed to VolatilityBumpInstrumentJacobian::derivativesVolatility",
  )
  if self.computed[index] {
    return self.derivatives[index].copy()
  }

  let number_bumps = self.bumps.number_bumps()
  let mut sizesq = 0.0
  self.computed[index] = true

  if index < self.swaptions.length() {
    let swaption = self.swaptions[index]
    let pseudo = SwaptionPseudoDerivative::new(
      self.bumps.associated_model(),
      swaption.startIndex_,
      swaption.endIndex_,
    )
    for bump_index in 0..<number_bumps {
      let cluster = self.bumps.all_bumps()[bump_index]
      let mut value = 0.0
      for step in cluster.step_begin()..<cluster.step_end() {
        let full_derivative = pseudo.volatility_derivative(step)
        for factor in cluster.factor_begin()..<cluster.factor_end() {
          for rate in cluster.rate_begin()..<cluster.rate_end() {
            value += full_derivative[(rate, factor)]
          }
        }
      }
      self.derivatives[index][bump_index] = value
      sizesq += value * value
    }
  } else {
    let cap_index = index - self.swaptions.length()
    let cap = self.caps[cap_index]
    let pseudo = @base.ql_wrap(() => {
      CapPseudoDerivative::new(
        self.bumps.associated_model(),
        cap.strike_,
        cap.startIndex_,
        cap.endIndex_,
        1.0,
      )
    })
    for bump_index in 0..<number_bumps {
      let cluster = self.bumps.all_bumps()[bump_index]
      let mut value = 0.0
      for step in cluster.step_begin()..<cluster.step_end() {
        let full_derivative = pseudo.volatility_derivative(step)
        for factor in cluster.factor_begin()..<cluster.factor_end() {
          for rate in cluster.rate_begin()..<cluster.rate_end() {
            value += full_derivative[(rate, factor)]
          }
        }
      }
      sizesq += value * value
      self.derivatives[index][bump_index] = value
    }
  }

  for bump_index in 0..<number_bumps {
    let bump = 0.01 * self.derivatives[index][bump_index] / sizesq
    self.bump_matrix[(index, bump_index)] = bump
    self.one_percent_bumps[index][bump_index] = bump
  }
  self.derivatives[index].copy()
}

///|
pub fn VolatilityBumpInstrumentJacobian::onePercentBump(
  self : Self,
  index : Int32,
) -> Array[Double] raise @base.QlError {
  ignore(self.derivativesVolatility(index))
  self.one_percent_bumps[index].copy()
}

///|
/// Returns a copy because Matrix is mutable in MoonBit. See K0033.
pub fn VolatilityBumpInstrumentJacobian::getAllOnePercentBumps(
  self : Self,
) -> @linear_algebra.Matrix raise @base.QlError {
  if !self.all_computed {
    for index in 0..<(self.swaptions.length() + self.caps.length()) {
      ignore(self.derivativesVolatility(index))
    }
    self.all_computed = true
  }
  self.bump_matrix.copy()
}

///|
pub struct OrthogonalizedBumpFinder {
  priv derivatives_producer : VolatilityBumpInstrumentJacobian
  priv multiplier_cutoff : Double
  priv tolerance : Double
}

///|
pub fn OrthogonalizedBumpFinder::new(
  bumps : VegaBumpCollection,
  swaptions : ArrayView[Swaption],
  caps : ArrayView[Cap],
  multiplier_cutoff : Double,
  tolerance : Double,
) -> Self raise @base.QlError {
  {
    derivatives_producer: VolatilityBumpInstrumentJacobian::new(
      bumps, swaptions, caps,
    ),
    multiplier_cutoff,
    tolerance,
  }
}

///|
pub fn OrthogonalizedBumpFinder::getVegaBumps(
  self : Self,
) -> Array[Array[@linear_algebra.Matrix]] raise @base.QlError {
  let projector = @linear_algebra.OrthogonalProjections::new(
    self.derivatives_producer.getAllOnePercentBumps(),
    self.multiplier_cutoff,
    self.tolerance,
  )
  let number_restricted_bumps = projector.number_valid_vectors()
  let bumps = self.derivatives_producer.getInputBumps()
  let model = bumps.associated_model()
  let evolution = model.evolution()
  let number_steps = evolution.number_of_steps()
  let number_rates = evolution.number_of_rates()
  let factors = model.number_of_factors()
  let the_bumps = Array::makei(number_steps, _ => {
    Array::makei(number_restricted_bumps, _ => {
      @linear_algebra.Matrix::new(number_rates, factors)
    })
  })
  let bump_clusters = bumps.all_bumps()
  let valid_vectors = projector.valid_vectors()
  let mut bump_index = 0

  for instrument in 0..<valid_vectors.length() {
    if valid_vectors[instrument] {
      let projected_vector = projector.get_vector(instrument)
      for cluster_index in 0..<bump_clusters.length() {
        let cluster = bump_clusters[cluster_index]
        let magnitude = projected_vector[cluster_index]
        for step in cluster.step_begin()..<cluster.step_end() {
          for rate in cluster.rate_begin()..<cluster.rate_end() {
            for factor in cluster.factor_begin()..<cluster.factor_end() {
              the_bumps[step][bump_index][(rate, factor)] = magnitude
            }
          }
        }
      }
      bump_index += 1
    }
  }
  the_bumps
}
