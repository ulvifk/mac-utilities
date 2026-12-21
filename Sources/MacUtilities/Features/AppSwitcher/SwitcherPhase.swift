/// What the switcher is doing, as the key presses find it.
enum SwitcherPhase {
    case closed
    case opening(SwitcherOpening)
    /// The list is loaded and its selection moves, but the panel comes only after showDelay, so a quick switch never builds it.
    case waitingToShow(SwitcherList)
    /// The panel is up, drawing this list.
    case open(SwitcherList)
}
