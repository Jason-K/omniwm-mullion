// SPDX-License-Identifier: GPL-2.0-only
// Copyright (C) 2026 olujicz

import Testing

@testable import MullionHelperCore

@Test func homebrewFolders() {
  #expect(LibraryPaths.candidates == ["/opt/homebrew/lib", "/usr/local/lib"])
}

private let file: UInt16 = 0o100000

@Test func trustsFilesOfRootOrTheUser() {
  #expect(LibraryPaths.isTrusted(FileStat(owner: 501, group: 20, mode: file | 0o444), user: 501))
  #expect(LibraryPaths.isTrusted(FileStat(owner: 501, group: 20, mode: file | 0o755), user: 501))
  #expect(LibraryPaths.isTrusted(FileStat(owner: 0, group: 20, mode: file | 0o644), user: 501))
}

@Test func refusesOtherOwners() {
  #expect(!LibraryPaths.isTrusted(FileStat(owner: 502, group: 20, mode: file | 0o444), user: 501))
}

@Test func refusesGroupOrWorldWritable() {
  #expect(!LibraryPaths.isTrusted(FileStat(owner: 501, group: 20, mode: file | 0o664), user: 501))
  #expect(!LibraryPaths.isTrusted(FileStat(owner: 0, group: 20, mode: file | 0o646), user: 501))
  #expect(!LibraryPaths.isTrusted(FileStat(owner: 501, group: 20, mode: file | 0o777), user: 501))
}

@Test func refusesWhatIsNotARegularFile() {
  // A directory, then a symlink.
  #expect(!LibraryPaths.isTrusted(FileStat(owner: 501, group: 20, mode: 0o040755), user: 501))
  #expect(!LibraryPaths.isTrusted(FileStat(owner: 501, group: 20, mode: 0o120755), user: 501))
}

private let dir: UInt16 = 0o040000

@Test func trustsFoldersOfRootOrTheUser() {
  #expect(
    LibraryPaths.isTrustedDirectory(FileStat(owner: 0, group: 0, mode: dir | 0o755), user: 501))
  #expect(
    LibraryPaths.isTrustedDirectory(FileStat(owner: 501, group: 20, mode: dir | 0o755), user: 501))
}

@Test func trustsFoldersWritableByAdminOnly() {
  // Homebrew's Cellar and lib: <user>:admin, 775.
  #expect(
    LibraryPaths.isTrustedDirectory(FileStat(owner: 501, group: 80, mode: dir | 0o775), user: 501))
  #expect(
    LibraryPaths.isTrustedDirectory(FileStat(owner: 0, group: 0, mode: dir | 0o775), user: 501))
  #expect(
    !LibraryPaths.isTrustedDirectory(FileStat(owner: 501, group: 20, mode: dir | 0o775), user: 501))
}

@Test func refusesFoldersOthersCanWrite() {
  // Like /tmp: sticky, but writable by everyone.
  #expect(
    !LibraryPaths.isTrustedDirectory(FileStat(owner: 0, group: 0, mode: dir | 0o1777), user: 501))
  #expect(
    !LibraryPaths.isTrustedDirectory(FileStat(owner: 501, group: 80, mode: dir | 0o757), user: 501))
  #expect(
    !LibraryPaths.isTrustedDirectory(FileStat(owner: 502, group: 20, mode: dir | 0o755), user: 501))
  #expect(
    !LibraryPaths.isTrustedDirectory(FileStat(owner: 501, group: 20, mode: file | 0o755), user: 501)
  )
  #expect(
    !LibraryPaths.isTrustedDirectory(FileStat(owner: 501, group: 20, mode: 0o120755), user: 501))
}

@Test func parentsUpToRoot() {
  let parents = LibraryPaths.parents(of: "/opt/homebrew/lib/a.dylib")
  #expect(parents == ["/opt/homebrew/lib", "/opt/homebrew", "/opt", "/"])
  #expect(LibraryPaths.parents(of: "/a") == ["/"])
  #expect(LibraryPaths.parents(of: "/") == ["/"])
}

private let homebrew: [String: FileStat] = [
  "/": FileStat(owner: 0, group: 0, mode: dir | 0o755),
  "/opt": FileStat(owner: 0, group: 0, mode: dir | 0o755),
  "/opt/homebrew": FileStat(owner: 501, group: 80, mode: dir | 0o755),
  "/opt/homebrew/Cellar": FileStat(owner: 501, group: 80, mode: dir | 0o775),
  "/opt/homebrew/Cellar/libplist": FileStat(owner: 501, group: 80, mode: dir | 0o755),
  "/opt/homebrew/Cellar/libplist/lib": FileStat(owner: 501, group: 80, mode: dir | 0o755),
  "/opt/homebrew/Cellar/libplist/lib/libplist.dylib": FileStat(
    owner: 501, group: 80, mode: file | 0o444),
]
private let lib = "/opt/homebrew/Cellar/libplist/lib/libplist.dylib"

@Test func acceptsAHomebrewLibrary() {
  #expect(LibraryPaths.problem(path: lib, user: 501) { homebrew[$0] } == nil)
}

@Test func refusesAnUntrustedFolderOnThePath() {
  var tree = homebrew
  tree["/opt/homebrew"] = FileStat(owner: 502, group: 20, mode: dir | 0o755)
  #expect(
    LibraryPaths.problem(path: lib, user: 501) { tree[$0] }?.hasPrefix("/opt/homebrew ") == true)
  tree = homebrew
  tree["/opt"] = FileStat(owner: 0, group: 0, mode: dir | 0o777)
  #expect(LibraryPaths.problem(path: lib, user: 501) { tree[$0] }?.hasPrefix("/opt ") == true)
}

@Test func missingWeakLibraryNeedsTrustedFolders() {
  // Missing file and folder: only the folders that exist are checked.
  let gone = "/opt/homebrew/Cellar/libgone/lib/libgone.dylib"
  #expect(LibraryPaths.missingProblem(path: gone, user: 501) { homebrew[$0] } == nil)
  var tree = homebrew
  tree["/opt/homebrew/Cellar"] = FileStat(owner: 501, group: 20, mode: dir | 0o777)
  #expect(
    LibraryPaths.missingProblem(path: gone, user: 501) { tree[$0] }?
      .hasPrefix("/opt/homebrew/Cellar ") == true)
  #expect(
    LibraryPaths.missingProblem(path: "/opt/../tmp/x.dylib", user: 501) { homebrew[$0] } != nil)
}

@Test func refusesAnUntrustedOrMissingFile() {
  var tree = homebrew
  tree[lib] = FileStat(owner: 501, group: 80, mode: file | 0o664)
  #expect(LibraryPaths.problem(path: lib, user: 501) { tree[$0] } != nil)
  tree[lib] = nil
  #expect(LibraryPaths.problem(path: lib, user: 501) { tree[$0] } != nil)
  tree = homebrew
  tree["/opt"] = nil
  #expect(LibraryPaths.problem(path: lib, user: 501) { tree[$0] } != nil)
}

@Test func refusesUnresolvedPaths() {
  #expect(LibraryPaths.problem(path: "opt/lib.dylib", user: 501) { homebrew[$0] } != nil)
  let dotted = "/opt/homebrew/../homebrew/Cellar/libplist/lib/libplist.dylib"
  #expect(LibraryPaths.problem(path: dotted, user: 501) { homebrew[$0] } != nil)
}

/// Homebrew's links: lib/libplist.dylib → ../opt/libplist/lib/libplist.dylib,
/// and opt/libplist → ../Cellar/libplist, as dyld follows them.
private let links = [
  "/opt/homebrew/lib/libplist.dylib": "../opt/libplist/lib/libplist.dylib",
  "/opt/homebrew/opt/libplist": "../Cellar/libplist",
]
private let linked: [String: FileStat] = homebrew.merging([
  "/opt/homebrew/lib": FileStat(owner: 501, group: 80, mode: dir | 0o775),
  "/opt/homebrew/opt": FileStat(owner: 501, group: 80, mode: dir | 0o755),
]) { $1 }

@Test func followsEverySymlinkHop() {
  #expect(
    LibraryPaths.linkFolders(of: "/opt/homebrew/lib/libplist.dylib") { links[$0] }
      == ["/opt/homebrew/lib", "/opt/homebrew/opt"])
  #expect(LibraryPaths.linkFolders(of: lib) { links[$0] } == [])
  #expect(LibraryPaths.linkFolders(of: "/a/b") { $0 == "/a" ? "/c" : nil } == ["/"])
  #expect(LibraryPaths.linkFolders(of: "/a/x") { $0 == "/a/x" ? "/a/x" : nil } == nil)
}

@Test func checksFoldersLeftByDotDot() {
  // /h/l → a/b/../../x: /h/a and /h/a/b are entered, then left.
  let target = { (path: String) in path == "/h/l" ? "a/b/../../x" : nil }
  #expect(LibraryPaths.linkFolders(of: "/h/l", link: target) == ["/h", "/h/a/b", "/h/a"])
  let trusted = FileStat(owner: 0, group: 0, mode: dir | 0o755)
  var tree: [String: FileStat] = ["/": trusted, "/h": trusted, "/h/a": trusted, "/h/a/b": trusted]
  #expect(
    LibraryPaths.linkProblem(path: "/h/l", user: 501, lookup: { tree[$0] }, link: target) == nil)
  tree["/h/a/b"] = FileStat(owner: 501, group: 20, mode: dir | 0o777)
  #expect(
    LibraryPaths.linkProblem(path: "/h/l", user: 501, lookup: { tree[$0] }, link: target)?
      .hasPrefix("/h/a/b ") == true)
  tree["/h/a/b"] = trusted
  tree["/h/a"] = nil
  #expect(
    LibraryPaths.linkProblem(path: "/h/l", user: 501, lookup: { tree[$0] }, link: target)?
      .hasPrefix("/h/a ") == true)
}

@Test func acceptsTrustedFoldersHoldingSymlinks() {
  let name = "/opt/homebrew/lib/libplist.dylib"
  #expect(
    LibraryPaths.linkProblem(path: name, user: 501, lookup: { linked[$0] }, link: { links[$0] })
      == nil)
  // Without links, there is nothing to check here.
  #expect(
    LibraryPaths.linkProblem(path: lib, user: 501, lookup: { _ in nil }, link: { _ in nil }) == nil)
}

@Test func refusesAWritableFolderHoldingASymlink() {
  let name = "/opt/homebrew/lib/libplist.dylib"
  for folder in ["/opt/homebrew/lib", "/opt/homebrew/opt"] {
    var tree = linked
    tree[folder] = FileStat(owner: 501, group: 20, mode: dir | 0o777)
    let reason = LibraryPaths.linkProblem(
      path: name, user: 501, lookup: { tree[$0] }, link: { links[$0] })
    #expect(reason?.hasPrefix(folder + " ") == true)
  }
  #expect(
    LibraryPaths.linkProblem(
      path: "lib.dylib", user: 501, lookup: { linked[$0] }, link: { links[$0] })
      != nil)
}

@Test func systemImages() {
  #expect(LibraryPaths.isSystemImage("/usr/lib/libSystem.B.dylib"))
  #expect(
    LibraryPaths.isSystemImage(
      "/System/Library/Frameworks/CoreFoundation.framework/Versions/A/CoreFoundation"))
  #expect(!LibraryPaths.isSystemImage("/usr/local/lib/libplist-2.0.dylib"))
  #expect(!LibraryPaths.isSystemImage("/usr/libexec/x"))
  #expect(!LibraryPaths.isSystemImage("/usr/lib/../../opt/homebrew/lib/x.dylib"))
  #expect(!LibraryPaths.isSystemImage("/opt/homebrew/lib/libimobiledevice-1.0.dylib"))
  #expect(!LibraryPaths.isSystemImage("/System/Volumes/Data/opt/homebrew/lib/libplist-2.0.dylib"))
  #expect(!LibraryPaths.isSystemImage("/System/Volumes/Preboot/x.dylib"))
}

@Test func refusesACLWriters() {
  let file = { (writers: [ACLWriter]) in
    FileStat(owner: 0, group: 0, mode: 0o100644, aclWriters: writers)
  }
  #expect(LibraryPaths.isTrusted(file([.user(0), .user(501)]), user: 501))
  #expect(!LibraryPaths.isTrusted(file([.user(502)]), user: 501))
  #expect(!LibraryPaths.isTrusted(file([.group(80)]), user: 501))
  #expect(!LibraryPaths.isTrusted(file([.unknown]), user: 501))
  let folder = { (writers: [ACLWriter]) in
    FileStat(owner: 0, group: 80, mode: 0o040775, aclWriters: writers)
  }
  #expect(LibraryPaths.isTrustedDirectory(folder([.group(80), .user(501)]), user: 501))
  #expect(!LibraryPaths.isTrustedDirectory(folder([.group(20)]), user: 501))
  #expect(!LibraryPaths.isTrustedDirectory(folder([.user(502)]), user: 501))
  #expect(!LibraryPaths.isTrustedDirectory(folder([.unknown]), user: 501))
}
