public enum SessionHostActivation {
    public static func bringForward(_ activate: (_ yieldedByLetItBrew: Bool) -> Bool) -> Bool {
        activate(true) || activate(false)
    }
}
