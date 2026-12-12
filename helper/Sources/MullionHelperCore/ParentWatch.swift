// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 olujicz

/// When watch-hyper stops on its own.
public enum ParentWatch {
  /// A signal asked to stop (`stopRequested`), or the parent the watcher
  /// started under (`parent`) went away, as getppid (`current`) tells:
  /// reparented, to launchd (pid 1) or otherwise. Under launchd from the
  /// start it stops too: then there is no parent left to watch.
  public static func shouldStop(parent: Int32, current: Int32, stopRequested: Bool) -> Bool {
    stopRequested || current != parent || current == 1
  }
}
