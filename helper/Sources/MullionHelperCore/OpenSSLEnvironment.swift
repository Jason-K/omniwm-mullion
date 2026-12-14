// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 olujicz

/// The environment variables mullion-helper-idevices clears before it
/// loads libimobiledevice. OpenSSL, which it loads, reads a config file
/// and provider and engine modules from where OPENSSL_CONF,
/// OPENSSL_CONF_INCLUDE, OPENSSL_MODULES and OPENSSL_ENGINES say, and may
/// dlopen a module after the loaded images were checked. Every OPENSSL_*
/// variable goes, so one added in a later OpenSSL goes too.
public enum OpenSSLEnvironment {
  /// The names of the OPENSSL_* variables among `entries` (NAME=value, as
  /// in environ), each once.
  public static func names(in entries: [String]) -> [String] {
    var names: [String] = []
    for entry in entries where entry.hasPrefix("OPENSSL_") {
      let name = String(entry.prefix { $0 != "=" })
      if !names.contains(name) { names.append(name) }
    }
    return names
  }
}
