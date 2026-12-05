// Ported from QuantLib v1.44 ql/math/randomnumbers/seedgenerator.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
/// Stateful source of initialization seeds.
pub struct SeedGenerator {
  rng : Ref[MersenneTwisterUniformRng]
}

///|
let seed_generator_instance : Ref[SeedGenerator?] = Ref(None)

///|
/// Return the shared seed generator.
pub fn SeedGenerator::instance() -> SeedGenerator {
  match seed_generator_instance.val {
    Some(generator) => generator
    None => {
      let generator = { rng: Ref(MersenneTwisterUniformRng::new(seed=42)), }
      generator.initialize()
      seed_generator_instance.val = Some(generator)
      generator
    }
  }
}

///|
/// Return the next seed value.
pub fn SeedGenerator::get(self : SeedGenerator) -> UInt64 {
  self.rng.val.nextInt32().to_uint64()
}

///|
/// Initialize the shared stream from four generated words and advance it.
fn SeedGenerator::initialize(self : SeedGenerator) -> Unit {
  let first = MersenneTwisterUniformRng::new(seed=@env.now() / 1000UL)
  let second_seed = first.nextInt32().to_uint64()
  let second = MersenneTwisterUniformRng::new(seed=second_seed)
  let skip = (second.nextInt32() % 1000U).reinterpret_as_int()
  let seeds : Array[UInt64] = []
  for _ in 0..<4 {
    seeds.push(second.nextInt32().to_uint64())
  }
  let rng = MersenneTwisterUniformRng::from_seeds(seeds)
  for _ in 0..<skip {
    let _ = rng.nextInt32()
  }
  self.rng.val = rng
}
