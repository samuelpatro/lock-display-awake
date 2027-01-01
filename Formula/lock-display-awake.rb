class LockDisplayAwake < Formula
  desc "Keeps the display on for a while after locking the Mac"
  homepage "https://github.com/samuelpatro/lock-display-awake"
  url "https://github.com/samuelpatro/lock-display-awake.git",
      tag:      "v1.0.0",
      revision: "32a5d036ff37ac4cc2bf44bbd45ee7f5db2b3906"

  depends_on :macos

  def install
    system "swiftc", "-O", "main.swift", "-o", "lock-display-awake"
    bin.install "lock-display-awake"
  end

  service do
    run opt_bin/"lock-display-awake"
    keep_alive true
  end

  test do
    assert_path_exists bin/"lock-display-awake"
  end
end
