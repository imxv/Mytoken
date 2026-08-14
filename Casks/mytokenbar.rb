cask "mytokenbar" do
  version "1.2.0"
  sha256 "78f64679e0726bf136650b18d647b2371746fb46b0a1702f689eae7e1ea23de5"

  url "https://github.com/imxv/Mytoken/releases/download/v#{version}/MytokenBar-v#{version}-macos-arm64.zip"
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
