// Ported from QuantLib v1.44 ql/methods/montecarlo/mctraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
/// Exposes the error-estimate capability supplied by a random-number policy.
pub(open) trait MonteCarloRngPolicy {
  fn allows_error_estimate(Self) -> Bool
}

///|
pub impl[R, I] MonteCarloRngPolicy for @randomnumbers.GenericPseudoRandom[R, I] with fn allows_error_estimate(
  self : @randomnumbers.GenericPseudoRandom[R, I],
) -> Bool {
  @randomnumbers.GenericPseudoRandom::allows_error_estimate(self)
}

///|
pub impl[S, I] MonteCarloRngPolicy for @randomnumbers.GenericLowDiscrepancy[
  S,
  I,
] with fn allows_error_estimate(
  self : @randomnumbers.GenericLowDiscrepancy[S, I],
) -> Bool {
  @randomnumbers.GenericLowDiscrepancy::allows_error_estimate(self)
}

///|
/// Type-level mapping of the C++ `SingleVariate::path_type` alias.
pub type SingleVariatePathType = Path

///|
/// Type-level mapping of the C++ `SingleVariate::path_pricer_type` alias.
pub type SingleVariatePathPricerType = PathPricer[SingleVariatePathType]

///|
/// Type-level mapping of the C++ `SingleVariate::path_generator_type` alias.
pub type SingleVariatePathGeneratorType[SequenceGenerator] = PathGenerator[
  SequenceGenerator,
]

///|
/// Type-level mapping of the C++ `MultiVariate::path_type` alias.
pub type MultiVariatePathType = MultiPath

///|
/// Type-level mapping of the C++ `MultiVariate::path_pricer_type` alias.
pub type MultiVariatePathPricerType = PathPricer[MultiVariatePathType]

///|
/// Type-level mapping of the C++ `MultiVariate::path_generator_type` alias.
pub type MultiVariatePathGeneratorType[SequenceGenerator] = MultiPathGenerator[
  SequenceGenerator,
]

///|
/// Sequence-generator type selected by the default pseudo-random RNG policy.
pub type PseudoRandomRsgType = @randomnumbers.InverseCumulativeRsg[
  @randomnumbers.RandomSequenceGenerator[
    @randomnumbers.MersenneTwisterUniformRng,
  ],
  &@randomnumbers.InverseCumulative,
]

///|
/// Type-level mapping of `GenericPseudoRandom::rsg_type`.
pub type GenericPseudoRandomRsgType[R] = @randomnumbers.InverseCumulativeRsg[
  @randomnumbers.RandomSequenceGenerator[R],
  &@randomnumbers.InverseCumulative,
]

///|
/// Type-level mapping of `GenericLowDiscrepancy::rsg_type`.
pub type GenericLowDiscrepancyRsgType[SequenceGenerator] = @randomnumbers.InverseCumulativeRsg[
  SequenceGenerator,
  &@randomnumbers.InverseCumulative,
]

///|
/// Runtime witness for QuantLib's single-variate Monte Carlo policy.
/// `SequenceGenerator` is the type-level projection of the RNG's `rsg_type`.
pub struct SingleVariate[RngTraits, SequenceGenerator] {
  priv rng_traits : RngTraits
  priv make_sequence_generator : (Int32, UInt64) -> SequenceGenerator raise
}

///|
/// Single-variate policy type for QuantLib's default pseudo-random RNG traits.
pub type PseudoRandomSingleVariate = SingleVariate[
  @randomnumbers.PseudoRandom,
  PseudoRandomRsgType,
]

///|
/// Single-variate policy type for QuantLib's low-discrepancy RNG traits.
pub type LowDiscrepancySingleVariate = SingleVariate[
  @randomnumbers.LowDiscrepancy,
  GenericLowDiscrepancyRsgType[@randomnumbers.SobolRsg],
]

///|
/// Creates a single-variate policy from pseudo-random RNG traits.
pub fn[R : @randomnumbers.UniformRng, I : @randomnumbers.InverseCumulative] SingleVariate::from_pseudo_random(
  rng_traits : @randomnumbers.GenericPseudoRandom[R, I],
) -> SingleVariate[
  @randomnumbers.GenericPseudoRandom[R, I],
  GenericPseudoRandomRsgType[R],
] {
  {
    rng_traits,
    make_sequence_generator: fn(
      dimension : Int32,
      seed : UInt64,
    ) -> @randomnumbers.InverseCumulativeRsg[
      @randomnumbers.RandomSequenceGenerator[R],
      &@randomnumbers.InverseCumulative,
    ] raise {
      rng_traits.make_sequence_generator(dimension, seed~)
    },
  }
}

///|
/// Creates a single-variate policy from low-discrepancy RNG traits.
pub fn[S : @randomnumbers.UniformRsg, I : @randomnumbers.InverseCumulative] SingleVariate::from_low_discrepancy(
  rng_traits : @randomnumbers.GenericLowDiscrepancy[S, I],
) -> SingleVariate[
  @randomnumbers.GenericLowDiscrepancy[S, I],
  GenericLowDiscrepancyRsgType[S],
] {
  {
    rng_traits,
    make_sequence_generator: fn(
      dimension : Int32,
      seed : UInt64,
    ) -> @randomnumbers.InverseCumulativeRsg[
      S,
      &@randomnumbers.InverseCumulative,
    ] raise {
      rng_traits.make_sequence_generator(dimension, seed~)
    },
  }
}

///|
/// Creates the default single-variate policy using pseudo-random traits.
pub fn SingleVariate::pseudo_random() -> SingleVariate[
  @randomnumbers.PseudoRandom,
  PseudoRandomRsgType,
] {
  SingleVariate::from_pseudo_random(@randomnumbers.pseudo_random())
}

///|
/// Returns the RNG traits type selected by this single-variate policy.
pub fn[RngTraits, SequenceGenerator] SingleVariate::rng_traits(
  self : SingleVariate[RngTraits, SequenceGenerator],
) -> RngTraits {
  self.rng_traits
}

///|
/// Creates the RNG-selected sequence-generator type.
pub fn[RngTraits, SequenceGenerator] SingleVariate::make_sequence_generator(
  self : SingleVariate[RngTraits, SequenceGenerator],
  dimension : Int32,
  seed : UInt64,
) -> SequenceGenerator raise {
  (self.make_sequence_generator)(dimension, seed)
}

///|
/// Returns the error-estimate capability declared by the RNG policy.
pub fn[RngTraits : MonteCarloRngPolicy, SequenceGenerator] SingleVariate::allows_error_estimate(
  self : SingleVariate[RngTraits, SequenceGenerator],
) -> Bool {
  MonteCarloRngPolicy::allows_error_estimate(self.rng_traits)
}

///|
/// Runtime witness for QuantLib's multi-variate Monte Carlo policy.
/// `SequenceGenerator` is the type-level projection of the RNG's `rsg_type`.
pub struct MultiVariate[RngTraits, SequenceGenerator] {
  priv rng_traits : RngTraits
  priv make_sequence_generator : (Int32, UInt64) -> SequenceGenerator raise
}

///|
/// Multi-variate policy type for QuantLib's default pseudo-random RNG traits.
pub type PseudoRandomMultiVariate = MultiVariate[
  @randomnumbers.PseudoRandom,
  PseudoRandomRsgType,
]

///|
/// Multi-variate policy type for QuantLib's low-discrepancy RNG traits.
pub type LowDiscrepancyMultiVariate = MultiVariate[
  @randomnumbers.LowDiscrepancy,
  GenericLowDiscrepancyRsgType[@randomnumbers.SobolRsg],
]

///|
/// Creates a multi-variate policy from pseudo-random RNG traits.
pub fn[R : @randomnumbers.UniformRng, I : @randomnumbers.InverseCumulative] MultiVariate::from_pseudo_random(
  rng_traits : @randomnumbers.GenericPseudoRandom[R, I],
) -> MultiVariate[
  @randomnumbers.GenericPseudoRandom[R, I],
  GenericPseudoRandomRsgType[R],
] {
  {
    rng_traits,
    make_sequence_generator: fn(
      dimension : Int32,
      seed : UInt64,
    ) -> @randomnumbers.InverseCumulativeRsg[
      @randomnumbers.RandomSequenceGenerator[R],
      &@randomnumbers.InverseCumulative,
    ] raise {
      rng_traits.make_sequence_generator(dimension, seed~)
    },
  }
}

///|
/// Creates a multi-variate policy from low-discrepancy RNG traits.
pub fn[S : @randomnumbers.UniformRsg, I : @randomnumbers.InverseCumulative] MultiVariate::from_low_discrepancy(
  rng_traits : @randomnumbers.GenericLowDiscrepancy[S, I],
) -> MultiVariate[
  @randomnumbers.GenericLowDiscrepancy[S, I],
  GenericLowDiscrepancyRsgType[S],
] {
  {
    rng_traits,
    make_sequence_generator: fn(
      dimension : Int32,
      seed : UInt64,
    ) -> @randomnumbers.InverseCumulativeRsg[
      S,
      &@randomnumbers.InverseCumulative,
    ] raise {
      rng_traits.make_sequence_generator(dimension, seed~)
    },
  }
}

///|
/// Creates the default multi-variate policy using pseudo-random traits.
pub fn MultiVariate::pseudo_random() -> MultiVariate[
  @randomnumbers.PseudoRandom,
  PseudoRandomRsgType,
] {
  MultiVariate::from_pseudo_random(@randomnumbers.pseudo_random())
}

///|
/// Returns the RNG traits type selected by this multi-variate policy.
pub fn[RngTraits, SequenceGenerator] MultiVariate::rng_traits(
  self : MultiVariate[RngTraits, SequenceGenerator],
) -> RngTraits {
  self.rng_traits
}

///|
/// Creates the RNG-selected sequence-generator type.
pub fn[RngTraits, SequenceGenerator] MultiVariate::make_sequence_generator(
  self : MultiVariate[RngTraits, SequenceGenerator],
  dimension : Int32,
  seed : UInt64,
) -> SequenceGenerator raise {
  (self.make_sequence_generator)(dimension, seed)
}

///|
/// Returns the error-estimate capability declared by the RNG policy.
pub fn[RngTraits : MonteCarloRngPolicy, SequenceGenerator] MultiVariate::allows_error_estimate(
  self : MultiVariate[RngTraits, SequenceGenerator],
) -> Bool {
  MonteCarloRngPolicy::allows_error_estimate(self.rng_traits)
}
