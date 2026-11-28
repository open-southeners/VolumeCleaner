extension Optional {
    /// Lets an optional drive `isPresented`: true while there is a value, and
    /// setting it to false clears the value.
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
