import Darwin

/// Which copy of the app stays when several run: macOS takes a copy in another folder for something else to open.
public enum Copies {
    /// The others that have to end, or nil if this one has to. The copy opened last stays, because a person just opened it.
    /// Every copy comes to the same answer, so two that start together never end each other.
    public static func ending(this: pid_t, others: [pid_t], started: (pid_t) -> Double? = started) -> [pid_t]? {
        // Without a time, the process has just ended or belongs to another user of this Mac.
        let others = others.compactMap { pid in started(pid).map { (time: $0, pid: pid) } }
        guard let time = started(this) else { return others.map(\.pid) }
        return others.allSatisfy { ($0.time, $0.pid) < (time, this) } ? others.map(\.pid) : nil
    }

    /// When this user's process started, in seconds since 1970.
    public static func started(_ pid: pid_t) -> Double? {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&name, u_int(name.count), &info, &size, nil, 0) == 0, size > 0, info.kp_eproc.e_ucred.cr_uid == getuid() else { return nil }
        let time = info.kp_proc.p_un.__p_starttime
        return Double(time.tv_sec) + Double(time.tv_usec) / 1_000_000
    }
}
