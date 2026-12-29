import Foundation

/// Opens the new copy of Oops after an update has replaced the old one.
public enum Reopen {
    /// Run by `/bin/sh` with the app, the process that is ending and an argument for the new copy.
    ///
    /// For about a second macOS may still take the ended copy for a running one. `open` then starts nothing and reports
    /// no error, so the script looks whether this user's Oops really runs and tries again.
    public static func script(open: String = "/usr/bin/open",
                              isRunning: String = isRunning()) -> String {
        """
        while /bin/kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        for try in 1 2 3 4 5 6 7 8 9 10; do
          \(open) -g "$0" --args "$2"
          for tenth in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30; do
            \(isRunning) >/dev/null && exit 0
            sleep 0.1
          done
        done
        exit 1
        """
    }

    /// Looks for the app itself, of this user. The program that Claude starts with `--mcp` has the same name, may outlive
    /// an update, and is not the app.
    public static func isRunning(list: String = "/bin/ps -ww -U \"$(/usr/bin/id -u)\" -o ucomm=,args=") -> String {
        "\(list) | /usr/bin/awk '$1 == \"Oops\" && !/ --mcp *$/ { found = 1 } END { exit !found }'"
    }
}
