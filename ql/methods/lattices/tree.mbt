// Ported from QuantLib v1.44 ql/methods/lattices/tree.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// State inherited by concrete trees from the C++ CRTP Tree base.
pub struct TreeBase {
  priv columns_ : Int32
}

///|
pub fn TreeBase::new(columns : Int32) -> TreeBase {
  { columns_: columns, }
}

///|
/// C++ `Tree::columns()`.
pub(open) trait Tree {
  fn base(Self) -> TreeBase
  fn columns(Self) -> Int32 = _
}

///|
impl Tree with fn columns(self) {
  self.base().columns_
}
