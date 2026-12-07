// Ported from QuantLib v1.44 ql/models/marketmodels/evolutiondescription.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolutiondescription.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 Giorgio Facchinetti
// Copyright (C) 2006, 2007 Mark Joshi

///|
pub struct EvolutionDescription {
  number_of_rates : Int32
  rate_times : Array[Double]
  evolution_times : Array[Double]
  relevance_rates : Array[(Int32, Int32)]
  rate_taus : Array[Double]
  first_alive_rate : Array[Int32]
}

///|
pub fn EvolutionDescription::default() -> Self {
  {
    number_of_rates: 0,
    rate_times: [],
    evolution_times: [],
    relevance_rates: [],
    rate_taus: [],
    first_alive_rate: [],
  }
}

///|
pub fn EvolutionDescription::new(
  rate_times : ArrayView[Double],
  evolution_times? : ArrayView[Double],
  relevance_rates? : ArrayView[(Int32, Int32)],
) -> Self raise @base.QlError {
  let rates = rate_times.to_owned()
  let steps = match evolution_times {
    Some(values) if values.length() > 0 => values.to_owned()
    Some(values) => {
      let defaults = Array::make(
        if rates.length() > 0 {
          rates.length() - 1
        } else {
          0
        },
        0.0,
      )
      for i in 0..<defaults.length() {
        defaults[i] = rates[i]
      }
      defaults
    }
    None => {
      let defaults = Array::make(
        if rates.length() > 0 {
          rates.length() - 1
        } else {
          0
        },
        0.0,
      )
      for i in 0..<defaults.length() {
        defaults[i] = rates[i]
      }
      defaults
    }
  }
  let n_rates = if rates.length() == 0 { 0 } else { rates.length() - 1 }
  let taus = Array::make(n_rates, 0.0)
  @base.ql_require(
    rates.length() > 1,
    "at least two times are required, \{rates.length()} provided",
  )
  checkIncreasingTimesAndCalculateTaus(rates, taus)
  checkIncreasingTimes(steps)
  @base.ql_require(
    steps[steps.length() - 1] <= rates[rates.length() - 2],
    "The last evolution time (\{steps[steps.length() - 1]}) is past the last fixing time (\{rates[rates.length() - 2]})",
  )
  let relevance = match relevance_rates {
    Some(values) if values.length() == 0 =>
      Array::make(steps.length(), (0, n_rates))
    Some(values) => {
      @base.ql_require(
        values.length() == steps.length(),
        "relevanceRates / evolutionTimes mismatch",
      )
      values.to_owned()
    }
    None => Array::make(steps.length(), (0, n_rates))
  }
  let first_alive = Array::make(steps.length(), 0)
  let mut current_time = 0.0
  let mut first = 0
  for j in 0..<steps.length() {
    while first < rates.length() && rates[first] <= current_time {
      first += 1
    }
    first_alive[j] = first
    current_time = steps[j]
  }
  {
    number_of_rates: n_rates,
    rate_times: rates,
    evolution_times: steps,
    relevance_rates: relevance,
    rate_taus: taus,
    first_alive_rate: first_alive,
  }
}

///|
pub fn EvolutionDescription::rate_times(self : Self) -> Array[Double] {
  // C++ returns const references. Return copies so callers cannot mutate state, per K0033.
  self.rate_times.copy()
}

///|
pub fn EvolutionDescription::rate_taus(self : Self) -> Array[Double] {
  self.rate_taus.copy()
}

///|
pub fn EvolutionDescription::evolution_times(self : Self) -> Array[Double] {
  self.evolution_times.copy()
}

///|
pub fn EvolutionDescription::first_alive_rate(self : Self) -> Array[Int32] {
  self.first_alive_rate.copy()
}

///|
pub fn EvolutionDescription::relevance_rates(
  self : Self,
) -> Array[(Int32, Int32)] {
  self.relevance_rates.copy()
}

///|
pub fn EvolutionDescription::number_of_rates(self : Self) -> Int32 {
  self.number_of_rates
}

///|
pub fn EvolutionDescription::number_of_steps(self : Self) -> Int32 {
  self.evolution_times.length()
}

///|
pub fn checkCompatibility(
  evolution : EvolutionDescription,
  numeraires : ArrayView[Int32],
) -> Unit raise @base.QlError {
  let evolution_times = evolution.evolution_times()
  @base.ql_require(
    numeraires.length() == evolution_times.length(),
    "Size mismatch between numeraires (\{numeraires.length()}) and evolution times (\{evolution_times.length()})",
  )
  let rate_times = evolution.rate_times()
  for i in 0..<(evolution_times.length() - 1) {
    let n = numeraires[i]
    @base.ql_require(
      n >= 0 && n < rate_times.length() && rate_times[n] >= evolution_times[i],
      "\{ordinal(i + 1)} step, evolution time \{evolution_times[i]}: the numeraire (\{n}) is expired or out of range",
    )
  }
}

///|
fn ordinal(n : Int32) -> String {
  let suffix = if n % 100 >= 11 && n % 100 <= 13 {
    "th"
  } else {
    match n % 10 {
      1 => "st"
      2 => "nd"
      3 => "rd"
      _ => "th"
    }
  }
  "\{n}\{suffix}"
}

///|
pub fn isInTerminalMeasure(
  evolution : EvolutionDescription,
  numeraires : ArrayView[Int32],
) -> Bool {
  let rate_times = evolution.rate_times()
  let minimum = numeraires.fold(init=2147483647, (a, b) => {
    if a < b {
      a
    } else {
      b
    }
  })
  minimum == rate_times.length() - 1
}

///|
pub fn isInMoneyMarketPlusMeasure(
  evolution : EvolutionDescription,
  numeraires : ArrayView[Int32],
  offset~ : Int32 = 1,
) -> Bool raise @base.QlError {
  let rate_times = evolution.rate_times()
  let max_numeraire = rate_times.length() - 1
  @base.ql_require(
    offset >= 0 && offset <= max_numeraire,
    "offset (\{offset}) is greater than the max allowed value for numeraire (\{max_numeraire})",
  )
  let evolution_times = evolution.evolution_times()
  let mut j = 0
  let mut result = true
  for i in 0..<evolution_times.length() {
    while j < rate_times.length() && rate_times[j] < evolution_times[i] {
      j += 1
    }
    let candidate = j + offset
    let expected = if candidate < max_numeraire {
      candidate
    } else {
      max_numeraire
    }
    result = numeraires[i] == expected && result
  }
  result
}

///|
pub fn isInMoneyMarketMeasure(
  evolution : EvolutionDescription,
  numeraires : ArrayView[Int32],
) -> Bool raise @base.QlError {
  isInMoneyMarketPlusMeasure(evolution, numeraires, offset=0)
}

///|
pub fn terminalMeasure(evolution : EvolutionDescription) -> Array[Int32] {
  Array::make(
    evolution.evolution_times().length(),
    evolution.rate_times().length() - 1,
  )
}

///|
pub fn moneyMarketPlusMeasure(
  evolution : EvolutionDescription,
  offset~ : Int32 = 1,
) -> Array[Int32] raise @base.QlError {
  let rate_times = evolution.rate_times()
  let max_numeraire = rate_times.length() - 1
  @base.ql_require(
    offset >= 0 && offset <= max_numeraire,
    "offset (\{offset}) is greater than the max allowed value for numeraire (\{max_numeraire})",
  )
  let evolution_times = evolution.evolution_times()
  let numeraires = Array::make(evolution_times.length(), 0)
  let mut j = 0
  for i in 0..<evolution_times.length() {
    while j < rate_times.length() && rate_times[j] < evolution_times[i] {
      j += 1
    }
    let candidate = j + offset
    numeraires[i] = if candidate < max_numeraire {
      candidate
    } else {
      max_numeraire
    }
  }
  numeraires
}

///|
pub fn moneyMarketMeasure(
  evolution : EvolutionDescription,
) -> Array[Int32] raise @base.QlError {
  moneyMarketPlusMeasure(evolution, offset=0)
}
