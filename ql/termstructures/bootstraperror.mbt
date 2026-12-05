// Ported from QuantLib v1.44 ql/termstructures/bootstraperror.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2007 StatPro Italia srl

// D0057 omits BootstrapError, which QuantLib deprecated in v1.40.
// IterativeBootstrap uses a lambda that updates the curve guess and
// interpolation before returning the helper's quote error.
