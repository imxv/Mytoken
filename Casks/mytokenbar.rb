cask "mytokenbar" do
  version "1.3.0"
  sha256 "10cf3467635228fff3a1963e3258fd028daca2d21ab666daec6e97a736177c07"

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
