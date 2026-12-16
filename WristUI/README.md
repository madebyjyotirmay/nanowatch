# WristUI

Draws streaming [OpenUI Lang](https://www.openui.com/docs/openui-lang/specification) as native Apple Watch UI.

Ask a cooking question on the Watch. The iPhone sends it to [OpenUI Gateway](https://www.openui.com/docs/gateway)
and relays the answer, and the card draws itself while the text arrives. **Play the sample** works without a key or an iPhone.

## Run on your Watch

1. Open `WristUI.xcodeproj` in Xcode 26 with watchOS support installed.
2. For both targets, `WristUI` and `WristUI Watch`, choose your team under Signing & Capabilities.
   If Xcode says the bundle ID is taken, change `APP_ID` in the project's build settings.
3. Pick the `WristUI Watch` scheme and your Watch, then Run.

## Go live

1. Create a key in the [OpenUI console](https://console.thesys.dev/keys).
2. Run the `WristUI` scheme on your iPhone, open the **Key** tab and save the key. It stays in the Keychain.
3. Try a question in the iPhone's **Ask** tab, then on the Watch.

The default model is `google/gemini-4-neon-free`: about 100 calls a day, and requests may be used for training.
Change it in `GatewaySource.defaultModel`.

## Test

    cd WristRenderer && swift test

## Layout

- `WristRenderer/`: the parser wrapper, state and SwiftUI views. `Sources/OpenUILang` is vendored, MIT.
- `Watch/`, `Phone/`: the two apps.
