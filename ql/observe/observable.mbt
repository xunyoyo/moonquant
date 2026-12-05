// Ported from QuantLib v1.44 ql/patterns/observable.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2011, 2012 Ferdinando Ametrano
// Copyright (C) 2013 Chris Higgs
// Copyright (C) 2015 Klaus Spanderen
//
// Ported from QuantLib v1.44 ql/patterns/observable.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Chris Higgs
// Copyright (C) 2015 Klaus Spanderen
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Controls when source revisions become visible to the next pull.
struct ObservableSettings {
  mut update_type : UpdateType
  mut deferred_update_order : UInt64
  mut deferred_nodes : Array[Node]
}

///|
priv struct DeferredUpdate {
  order : UInt64
  revision : UInt64
}

///|
priv enum UpdateType {
  UpdatesEnabled
  UpdatesDisabled
  UpdatesDeferred
}

///|
let observable_settings : ObservableSettings = {
  update_type: UpdatesEnabled,
  deferred_update_order: 0UL,
  deferred_nodes: [],
}

///|
fn publish_update(node : Node, invalidates_self : Bool) -> Unit {
  match observable_settings.update_type {
    UpdatesEnabled => {
      revision.val += 1UL
      node.immediate_at = current_revision()
      if invalidates_self {
        node.local_revision = current_revision()
      }
    }
    UpdatesDisabled => ()
    UpdatesDeferred => {
      if node.pending_update_order == 0UL {
        observable_settings.deferred_nodes.push(node)
      }
      // Another change after an observer unregisters queues a fresh update.
      observable_settings.deferred_update_order += 1UL
      node.pending_update_order = observable_settings.deferred_update_order
      node.pending_update_invalidates_self = node.pending_update_invalidates_self ||
        invalidates_self
    }
  }
}

///|
/// Discards new changes by default. Pass `deferred=true` to publish new
/// changes on the next `enable_updates` call. Pending changes survive a mode
/// switch.
pub fn ObservableSettings::disable_updates(deferred~ : Bool = false) -> Unit {
  observable_settings.update_type = if deferred {
    UpdatesDeferred
  } else {
    UpdatesDisabled
  }
}

///|
/// Publishes each deferred source revision so that dependents can pull it.
pub fn ObservableSettings::enable_updates() -> Unit {
  observable_settings.update_type = UpdatesEnabled
  let pending = observable_settings.deferred_nodes
  observable_settings.deferred_nodes = []
  for node in pending {
    node.commit_deferred_update()
  }
}

///|
/// Keeps notifications already published before removing the upstream link.
/// In deferred mode, also cancels updates queued so far for this observer.
fn ObservableSettings::unregister_deferred_observer(node : Node) -> Unit {
  ignore(node.verify())
  if observable_settings.update_type is UpdatesDeferred {
    node.cancelled_deferred_through = observable_settings.deferred_update_order
  }
}

///|
pub fn ObservableSettings::updates_enabled() -> Bool {
  observable_settings.update_type is UpdatesEnabled
}

///|
pub fn ObservableSettings::updates_deferred() -> Bool {
  observable_settings.update_type is UpdatesDeferred
}
