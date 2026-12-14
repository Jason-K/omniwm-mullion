// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 olujicz

import Testing

@testable import MullionHelperCore

@Test func findsEveryOpenSSLVariableOnce() {
  let entries = [
    "PATH=/usr/bin", "OPENSSL_CONF=/tmp/evil.cnf", "OPENSSL_MODULES=/tmp/mods",
    "OPENSSL_ENGINES=", "OPENSSL_CONF_INCLUDE=/tmp/inc", "SSL_CERT_FILE=/x",
    "XOPENSSL_CONF=/y", "OPENSSL_CONF=/again", "OPENSSL_NOVALUE",
  ]
  #expect(
    OpenSSLEnvironment.names(in: entries) == [
      "OPENSSL_CONF", "OPENSSL_MODULES", "OPENSSL_ENGINES", "OPENSSL_CONF_INCLUDE",
      "OPENSSL_NOVALUE",
    ])
  #expect(OpenSSLEnvironment.names(in: []).isEmpty)
}
