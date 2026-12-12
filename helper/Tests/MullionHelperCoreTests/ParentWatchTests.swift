// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 olujicz

import Testing

@testable import MullionHelperCore

@Test func keepsWatchingWhileTheParentStays() {
  #expect(!ParentWatch.shouldStop(parent: 500, current: 500, stopRequested: false))
}

@Test func stopsWhenAskedOrReparented() {
  #expect(ParentWatch.shouldStop(parent: 500, current: 500, stopRequested: true))
  #expect(ParentWatch.shouldStop(parent: 500, current: 1, stopRequested: false))
  #expect(ParentWatch.shouldStop(parent: 500, current: 600, stopRequested: false))
}

@Test func stopsUnderLaunchd() {
  // Started with launchd as its parent: the same pid, but nothing to watch.
  #expect(ParentWatch.shouldStop(parent: 1, current: 1, stopRequested: false))
}
