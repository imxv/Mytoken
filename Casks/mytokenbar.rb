cask "mytokenbar" do
  version "1.1.0"
  sha256 "21d138dc17406cbccbd7bf1b3bdf8e3426bcc9a03bca9f4e20c64638ee55a13b"

  github_token = ENV.fetch("HOMEBREW_GITHUB_API_TOKEN") do
    raise "Set HOMEBREW_GITHUB_API_TOKEN to a token that can read imxv/Mytoken"
  end

  url "https://api.github.com/repos/imxv/Mytoken/releases/assets/508510838?version=#{version}",
      header: [
        "Accept: application/octet-stream",
        "Authorization: Bearer #{github_token}",
      ]
  name "MytokenBar"
  desc "Menu bar app for viewing MyToken usage"
  homepage "https://github.com/imxv/Mytoken"

  depends_on arch: :arm64
  depends_on macos: :ventura

  app "MytokenBar.app"

  zap trash: [
    "~/Library/Application Support/MytokenBar",
    "~/Library/Preferences/com.sunmozong.mytokenbar.plist",
  ]
end
