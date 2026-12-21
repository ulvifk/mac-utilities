/// What the user sees of the app itself: the menu bar item, its popover and the settings window. Every view in it observes the controller,
/// which launches it once the features run and hands itself in then.
protocol AppInterface {
    /// Runs after the first launch's login item registration, so a settings window built here starts out showing the status it landed on.
    func launch(controller: AppController)

    /// Brings the settings window to the front on the General pane, for something the user must act on there.
    func openGeneralSettings()
}
