cask "mytokenbar" do
  version "1.2.0"
  sha256 "78f64679e0726bf136650b18d647b2371746fb46b0a1702f689eae7e1ea23de5"

  github_token = ENV.fetch("HOMEBREW_GITHUB_API_TOKEN") do
    raise "Set HOMEBREW_GITHUB_API_TOKEN to a token that can read imxv/Mytoken"
  end

  url "https://api.github.com/repos/imxv/Mytoken/releases/assets/513860667?version=#{version}",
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
