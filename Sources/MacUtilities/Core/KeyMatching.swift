import CoreGraphics

let tabKeyCode: Int64 = 48
let graveKeyCode: Int64 = 50
let qKeyCode: Int64 = 12
let escapeKeyCode: Int64 = 53
let leftArrowKeyCode: Int64 = 123
let rightArrowKeyCode: Int64 = 124
let downArrowKeyCode: Int64 = 125
let upArrowKeyCode: Int64 = 126

/// Whether macOS repeats the key press because the key is held.
func isAutorepeat(_ event: CGEvent) -> Bool {
    return event.getIntegerValueField(.keyboardEventAutorepeat) != 0
}
