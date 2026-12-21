/// Says what the switcher shows to someone who cannot see it.
protocol SwitcherAnnouncer {
    /// In place of what it is still saying.
    func announce(_ text: String)
    /// Cuts short what it is still saying.
    func stop()
}
