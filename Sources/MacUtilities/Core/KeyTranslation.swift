import Carbon.HIToolbox

/// The character the key types with Cmd held on the current keyboard layout, which is what macOS matches menu shortcuts by: "a" for key code
/// 12 on AZERTY, "q" on a US layout. Takes about a microsecond, so the tap callback may ask; main thread only.
func getCommandCharacter(keyCode: Int64) -> String {
    return translateKey(UInt16(keyCode), modifiers: cmdKey)
}

/// What the key types on the current keyboard layout, or on the last one with Latin letters when the current one has none, with these Carbon
/// modifiers held.
func translateKey(_ keyCode: UInt16, modifiers: Int = 0) -> String {
    let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource().takeRetainedValue()
    let layoutData = Unmanaged<CFData>.fromOpaque(TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)).takeUnretainedValue() as Data
    let modifierState = UInt32(modifiers >> 8) // UCKeyTranslate takes the modifiers' high byte

    return layoutData.withUnsafeBytes { bytes in
        let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress!
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)

        UCKeyTranslate(layout, keyCode, UInt16(kUCKeyActionDisplay), modifierState, UInt32(LMGetKbdType()), UInt32(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, characters.count, &length, &characters)
        return String(utf16CodeUnits: characters, count: length)
    }
}
