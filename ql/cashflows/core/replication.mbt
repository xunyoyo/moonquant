// Ported from QuantLib v1.44 `ql/cashflows/replication.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco

///|
/// Scope type for digital option replication strategies in QuantLib.
pub struct Replication {}

///|
/// Strategy used to replicate a digital option payoff.
#derive(Eq)
pub(all) enum ReplicationType {
  /// Replicate with strikes below the digital strike.
  Sub
  /// Replicate symmetrically around the digital strike.
  Central
  /// Replicate with strikes above the digital strike.
  Super
}

///|
/// Formats a replication strategy using QuantLib's stream representation.
pub impl Show for ReplicationType with fn output(self, logger) {
  match self {
    Sub => logger.write_string("Sub")
    Central => logger.write_string("Central")
    Super => logger.write_string("Super")
  }
}

///|
/// Parameters selecting how an embedded digital option is replicated.
pub struct DigitalReplication {
  gap : Double
  replication_type : ReplicationType
}

///|
/// Creates a digital replication specification.
pub fn DigitalReplication::new(
  replication_type~ : ReplicationType = ReplicationType::Central,
  gap~ : Double = 0.0001,
) -> DigitalReplication {
  { gap, replication_type, }
}

///|
/// Returns the replication strategy.
pub fn DigitalReplication::replication_type(
  self : DigitalReplication,
) -> ReplicationType {
  self.replication_type
}

///|
/// Returns the strike gap used by the replication.
pub fn DigitalReplication::gap(self : DigitalReplication) -> Double {
  self.gap
}
