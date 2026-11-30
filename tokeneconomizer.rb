class Tokeneconomizer < Formula
  desc "Native experience-driven cost control for coding agents"
  homepage "https://github.com/bric3/TokenEconomizer-native"
  license "Apache-2.0"
  head "https://github.com/bric3/TokenEconomizer-native.git", branch: "main"

  depends_on "rust" => :build

  def fetch
    system "cargo", "fetch", *std_cargo_fetch_args
  end

  def install
    system "cargo", "install", *std_cargo_args(root: buildpath/"binaries"),
           "--bin", "te", "--bin", "te-hook", "--bin", "te-repomap-gen", "--bin", "te-package"
    system buildpath/"binaries/bin/te-package", "--out", libexec/"marketplace"
    bin.install_symlink libexec/"marketplace/tokeneconomizer/scripts/te"
  end

  def caveats
    <<~EOS
      Register the plugin with each installed agent. Homebrew's sandbox prevents
      registration during installation because it writes to your agent configuration.

      When replacing an existing Codex installation or refreshing it after a
      Homebrew upgrade, first remove its old marketplace registration:
        codex plugin marketplace remove tokeneconomizer

      Codex:
        codex plugin marketplace add "#{opt_libexec}/marketplace"
        codex plugin add tokeneconomizer@tokeneconomizer
      Start Codex, review its hooks with /hooks, then restart it.
      Check it with $tokeneconomizer:status in the Codex prompt.

      Claude Code:
        claude plugin marketplace add "#{opt_libexec}/marketplace"
        claude plugin install tokeneconomizer@tokeneconomizer
      Restart Claude Code, then run these in its prompt:
        /tokeneconomizer:status
        /tokeneconomizer:toolprune refresh-catalog

      Rerun the registration commands after upgrades to refresh agent plugin copies.
      Before uninstalling, run te --host codex toolprune restore and
      te --host claude toolprune restore in each repository where pruning was applied,
      then remove the plugin and marketplace through each agent's plugin commands.
      Learned state in ~/.tokeneconomizer is preserved.

      No extra model key is needed. Helper calls use your agent's login and quota.
      Apple's fm is optional; its terms and model availability require manual setup.
      To learn environment facts without helper model calls:
        te config set microskills=envfacts loopguard=off --global
    EOS
  end

  test do
    ENV["TOKENECONOMIZER_HOME"] = (testpath/"state").to_s
    system bin/"te", "--host", "codex", "config", "set",
           "microskills=envfacts", "loopguard=off", "--global"

    %w[claude codex].each do |host|
      config = JSON.parse(shell_output("#{bin}/te --host #{host} config show"))
      assert_equal "envfacts", config.dig("microskills", "microskills")
      assert_equal "off", config.dig("loopguard", "state")
    end

    scripts = libexec/"marketplace/tokeneconomizer/scripts"
    assert_predicate scripts/"te-hook", :executable?
    assert_predicate scripts/"te-repomap-gen", :executable?
    marketplace = JSON.parse((libexec/"marketplace/.claude-plugin/marketplace.json").read)
    assert_equal "./tokeneconomizer", marketplace.fetch("plugins").first.fetch("source")
  end
end
