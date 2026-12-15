// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 olujicz

import Darwin

/// Seconds on a steady clock, without CoreFoundation: it never jumps when
/// the wall clock is set, so deadlines and hold delays stay true.
public func monotonicSeconds() -> Double {
  Double(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / 1e9
}
