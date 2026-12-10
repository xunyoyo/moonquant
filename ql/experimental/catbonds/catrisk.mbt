// Ported from QuantLib v1.44 ql/experimental/catbonds/catrisk.hpp.
// Ported from QuantLib v1.44 ql/experimental/catbonds/catrisk.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Grzegorz Andruszkiewicz

///|
/// Base state for catastrophe simulations. The dates are protected members in C++.
pub struct CatSimulationBase {
  start_ : @time.Date
  end_ : @time.Date
}

///|
pub fn CatSimulationBase::new(
  start : @time.Date,
  end : @time.Date,
) -> CatSimulationBase {
  { start_: start, end_: end, }
}

///|
pub fn CatSimulationBase::start(self : CatSimulationBase) -> @time.Date {
  self.start_
}

///|
pub fn CatSimulationBase::end(self : CatSimulationBase) -> @time.Date {
  self.end_
}

///|
pub(open) trait CatSimulation {
  fn base(Self) -> CatSimulationBase
  fn nextPath(Self, Array[(@time.Date, Double)]) -> Bool raise @base.QlError
}

///|
pub(open) trait CatRisk {
  fn newSimulation(Self, @time.Date, @time.Date) -> &CatSimulation raise @base.QlError
}

///|
/// Historical event-set simulation.
pub struct EventSetSimulation {
  simulation : CatSimulationBase
  events : Array[(@time.Date, Double)]
  events_start : @time.Date
  events_end : @time.Date
  years : Int32
  mut period_start : @time.Date
  mut period_end : @time.Date
  mut i : Int32
}

///|
pub fn EventSetSimulation::new(
  events : Array[(@time.Date, Double)],
  eventsStart : @time.Date,
  eventsEnd : @time.Date,
  start : @time.Date,
  end : @time.Date,
) -> EventSetSimulation raise @base.QlError {
  let years = end.year() - start.year()
  let start_in_event_year = if (eventsStart.month(), eventsStart.day()) <=
    (start.month(), start.day()) {
    @time.Date::new(eventsStart.year(), start.month(), start.day())
  } else {
    @time.Date::new(eventsStart.year() + 1, start.month(), start.day())
  }
  let period_end = @time.Date::new(
    start_in_event_year.year() + years,
    end.month(),
    end.day(),
  )
  let mut i = 0
  while i < events.length() && events[i].0 < start_in_event_year {
    i += 1
  }
  {
    simulation: CatSimulationBase::new(start, end),
    events,
    events_start: eventsStart,
    events_end: eventsEnd,
    years,
    period_start: start_in_event_year,
    period_end,
    i,
  }
}

///|
pub impl CatSimulation for EventSetSimulation with fn base(self) {
  self.simulation
}

///|
pub impl CatSimulation for EventSetSimulation with fn nextPath(self, path) raise @base.QlError {
  path.clear()
  if self.period_end > self.events_end {
    return false
  }
  while self.i < self.events.length() &&
        self.events[self.i].0 < self.period_start {
    self.i += 1
  }
  while self.i < self.events.length() &&
        self.events[self.i].0 <= self.period_end {
    let event = self.events[self.i]
    let shifted = event.0.add_period(
      @time.Period::new(
        self.simulation.start().year() - self.period_start.year(),
        @time.TimeUnit::Years,
      ),
    )
    path.push((shifted, event.1))
    self.i += 1
  }
  let next_years = if self.simulation
    .start()
    .add_period(@time.Period::new(self.years, @time.TimeUnit::Years)) <
    self.simulation.end() {
    self.years + 1
  } else {
    self.years
  }
  self.period_start = self.period_start.add_period(
    @time.Period::new(next_years, @time.TimeUnit::Years),
  )
  self.period_end = self.period_end.add_period(
    @time.Period::new(next_years, @time.TimeUnit::Years),
  )
  true
}

///|
/// Immutable set of historical catastrophe events.
pub struct EventSet {
  events : Array[(@time.Date, Double)]
  events_start : @time.Date
  events_end : @time.Date
}

///|
pub fn EventSet::new(
  events : Array[(@time.Date, Double)],
  eventsStart : @time.Date,
  eventsEnd : @time.Date,
) -> EventSet {
  { events, events_start: eventsStart, events_end: eventsEnd, }
}

///|
pub impl CatRisk for EventSet with fn newSimulation(self, start, end) raise @base.QlError {
  let simulation : &CatSimulation = EventSetSimulation::new(
    self.events,
    self.events_start,
    self.events_end,
    start,
    end,
  )
  simulation
}

///|
pub struct BetaRiskSimulation {
  simulation : CatSimulationBase
  max_loss : Double
  lambda : Double
  alpha : Double
  beta : Double
  day_count : Int32
  year_fraction : Double
  rng : @randomnumbers.MersenneTwisterUniformRng
  priv alpha_normal : Ref[Double?]
  priv beta_normal : Ref[Double?]
}

///|
pub fn BetaRiskSimulation::new(
  start : @time.Date,
  end : @time.Date,
  maxLoss : Double,
  lambda : Double,
  alpha : Double,
  beta : Double,
) -> BetaRiskSimulation raise @base.QlError {
  let counter = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISDA,
  )
  {
    simulation: CatSimulationBase::new(start, end),
    max_loss: maxLoss,
    lambda,
    alpha,
    beta,
    day_count: counter.day_count(start, end),
    year_fraction: counter.year_fraction(start, end),
    rng: @randomnumbers.MersenneTwisterUniformRng::new(seed=5489UL),
    alpha_normal: Ref(None),
    beta_normal: Ref(None),
  }
}

///|
pub impl CatSimulation for BetaRiskSimulation with fn base(self) {
  self.simulation
}

///|
// std::generate_canonical<double> consumes the low MT19937 word first.
fn BetaRiskSimulation::uniform(self : BetaRiskSimulation) -> Double {
  let radix = 4294967296.0
  let low = self.rng.nextInt32().to_double()
  let high = self.rng.nextInt32().to_double()
  ((low + high * radix) / (radix * radix)).min(0.9999999999999999)
}

///|
fn BetaRiskSimulation::exponential(self : BetaRiskSimulation) -> Double {
  -@core_math.ln(1.0 - self.uniform()) / self.lambda
}

///|
// Each std::gamma_distribution has its own cached polar normal variate.
fn BetaRiskSimulation::normal(
  self : BetaRiskSimulation,
  spare : Ref[Double?],
) -> Double {
  if spare.val is Some(value) {
    spare.val = None
    return value
  }
  for ;; {
    let x = 2.0 * self.uniform() - 1.0
    let y = 2.0 * self.uniform() - 1.0
    let radius = x * x + y * y
    if radius > 0.0 && radius <= 1.0 {
      let scale = (-2.0 * @core_math.ln(radius) / radius).sqrt()
      spare.val = Some(x * scale)
      break y * scale
    }
  }
}

///|
fn BetaRiskSimulation::gamma(
  self : BetaRiskSimulation,
  shape : Double,
  spare : Ref[Double?],
) -> Double {
  let d = (if shape < 1.0 { shape + 1.0 } else { shape }) - 1.0 / 3.0
  let c = 1.0 / (9.0 * d).sqrt()
  for ;; {
    let normal = self.normal(spare)
    let root = 1.0 + c * normal
    if root <= 0.0 {
      continue
    }
    let v = root * root * root
    let u = self.uniform()
    let square = normal * normal
    if u < 1.0 - 0.0331 * square * square ||
      @core_math.ln(u) < 0.5 * square + d * (1.0 - v + @core_math.ln(v)) {
      if shape < 1.0 {
        let mut scale = self.uniform()
        while scale == 0.0 {
          scale = self.uniform()
        }
        break @core_math.pow(scale, 1.0 / shape) * d * v
      }
      break d * v
    }
  }
}

///|
pub fn BetaRiskSimulation::generateBeta(self : BetaRiskSimulation) -> Double {
  let x = self.gamma(self.alpha, self.alpha_normal)
  let y = self.gamma(self.beta, self.beta_normal)
  x * self.max_loss / (x + y)
}

///|
pub impl CatSimulation for BetaRiskSimulation with fn nextPath(self, path) raise @base.QlError {
  path.clear()
  let mut event_fraction = self.exponential()
  while event_fraction <= self.year_fraction {
    let days = (event_fraction * self.day_count.to_double() / self.year_fraction +
    0.5).to_int()
    let event_date = self.simulation.start().add_days(days)
    if event_date <= self.simulation.end() {
      path.push((event_date, self.generateBeta()))
    } else {
      break
    }
    event_fraction = self.exponential()
  }
  true
}

///|
pub struct BetaRisk {
  max_loss : Double
  lambda : Double
  alpha : Double
  beta : Double
}

///|
pub fn BetaRisk::new(
  maxLoss : Double,
  years : Double,
  mean : Double,
  stdDev : Double,
) -> BetaRisk raise @base.QlError {
  @base.ql_require(mean < maxLoss, "Mean must be less than the maximum loss")
  let normalized_mean = mean / maxLoss
  let normalized_variance = stdDev * stdDev / (maxLoss * maxLoss)
  @base.ql_require(
    normalized_variance < normalized_mean * (1.0 - normalized_mean),
    "Standard deviation is impossible to achieve in beta distribution",
  )
  let nu = normalized_mean * (1.0 - normalized_mean) / normalized_variance - 1.0
  {
    max_loss: maxLoss,
    lambda: 1.0 / years,
    alpha: normalized_mean * nu,
    beta: (1.0 - normalized_mean) * nu,
  }
}

///|
pub impl CatRisk for BetaRisk with fn newSimulation(self, start, end) raise @base.QlError {
  let simulation : &CatSimulation = BetaRiskSimulation::new(
    start,
    end,
    self.max_loss,
    self.lambda,
    self.alpha,
    self.beta,
  )
  simulation
}
