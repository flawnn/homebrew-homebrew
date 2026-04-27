class Instantspaces < Formula
  desc "Disable macOS Space-switching animations by patching Dock at runtime"
  homepage "https://github.com/flawnn/instantspaces"
  head "https://github.com/flawnn/instantspaces.git", branch: "master"

  # ARM64e required — payload.dylib is compiled with PAC for Apple Silicon.
  # macOS 14+ required — pattern-matching targets Sonoma, Sequoia, and Tahoe Dock binaries.
  depends_on arch: :arm64
  depends_on :macos => :sonoma

  # Xcode CLT needed for clang (-arch arm64e) and codesign.
  depends_on :xcode => :build

  def install
    # Build both payload variants + watcher (mode baked at compile time, not runtime).
    # default INJECT_MODE=min0125 matches the recommended mode.
    system "make", "payload-zero.dylib", "payload-min0125.dylib"
    system "make", "watcher"

    # Install artefacts to pkgshare — Homebrew cannot sudo, so we cannot write
    # to /Library/ScriptingAdditions/ or /usr/local/bin/ here.
    # The install-system.sh and install-agent.sh scripts in caveats do the privileged steps.
    (pkgshare/"lib").install "payload-zero.dylib", "payload-min0125.dylib", "watcher"
    (pkgshare/"osax").install "osax/Info.plist"
    pkgshare.install "scripts/install-system.sh"
    pkgshare.install "scripts/install-agent.sh"
    pkgshare.install "eu.flawn.instantspaces.inject.plist"
  end

  def caveats
    <<~EOS
      ┌─ instantspaces requires SIP to be disabled ──────────────────────────────┐
      │  csrutil disable  (in Recovery Mode)                                     │
      └──────────────────────────────────────────────────────────────────────────┘

      Two animation modes are available — choose one at install time:

        min0125 (recommended) — 0.125s, fixes floating window redraws
        zero                  — instant (0s), may cause floating windows to flicker

      1. Install system files (OSAX + watcher binary) — needs sudo:

           sudo bash #{pkgshare}/install-system.sh

         By default this installs the min0125 payload. For zero mode:

           sudo bash #{pkgshare}/install-system.sh --mode zero

         Not sure which to pick? See: #{homepage}#readme

      2. Install the watcher LaunchAgent (auto-injects at login and on Dock restart):

           bash #{pkgshare}/install-agent.sh

      To uninstall:

           bash #{pkgshare}/install-agent.sh --uninstall
           sudo bash #{pkgshare}/install-system.sh --uninstall

      Logs: ~/Library/Logs/instantspaces.watcher.{out,err}.log
            /private/var/tmp/instantspaces.<DockPID>.log
    EOS
  end

  test do
    # Verify both dylibs were built and export the expected patch symbol.
    assert_predicate pkgshare/"lib/payload-zero.dylib", :exist?
    assert_predicate pkgshare/"lib/payload-min0125.dylib", :exist?
    assert_match "_instantspaces_patch",
      shell_output("nm -gU #{pkgshare}/lib/payload-min0125.dylib")
  end
end
