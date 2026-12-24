import Carbon
import Foundation

/// 向系統註冊並啟用輸入法，由安裝腳本以 `OpenArray30 install` 呼叫。
enum InputSourceInstaller {
    static func install() -> Int32 {
        guard let bundleID = Bundle.main.bundleIdentifier else { return fail("找不到 bundle ID") }
        guard TISRegisterInputSource(Bundle.main.bundleURL as CFURL) == noErr else {
            return fail("無法註冊輸入法")
        }
        guard let source = find(bundleID) else {
            return fail("已註冊，但系統還沒列出輸入法；請登出再登入後，到「系統設定 → 鍵盤 → 輸入方式」加入")
        }
        guard TISEnableInputSource(source) == noErr else {
            return fail("無法自動啟用；請到「系統設定 → 鍵盤 → 輸入方式」手動加入")
        }
        print("OpenArray30 已註冊並啟用")
        return 0
    }

    private static func find(_ bundleID: String) -> TISInputSource? {
        let filter = [kTISPropertyBundleID as String: bundleID] as CFDictionary
        let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue()
        return (list as? [TISInputSource])?.first
    }

    private static func fail(_ message: String) -> Int32 {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        return 1
    }
}
