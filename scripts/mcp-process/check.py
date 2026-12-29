"""Drives the stand-in from main.swift as Claude Code would, and checks what is left. Run by scripts/test-mcp-process.sh."""
import json, os, plistlib, signal, subprocess, sys, time

work = sys.argv[1]
program = os.path.join(work, "mcp-process")
failures = []


def check(condition, what):
    print(("ok   " if condition else "FAIL ") + what)
    if not condition:
        failures.append(what)


def message(id, method, params=None):
    body = {"jsonrpc": "2.0", "id": id, "method": method}
    if params is not None:
        body["params"] = params
    return (json.dumps(body) + "\n").encode()


START = message(1, "initialize", {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "check", "version": "1"}})


def call(id, tool, arguments):
    return message(id, "tools/call", {"name": tool, "arguments": arguments})


def start():
    return subprocess.Popen([program, "--mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def workers():
    found = subprocess.run(["pgrep", "-f", program + " --mcp"], capture_output=True, text=True).stdout.split()
    return [int(pid) for pid in found]


def wait_gone(limit=20):
    end = time.time() + limit
    while time.time() < end:
        if not workers():
            return True
        time.sleep(0.1)
    return False


def only_protocol(out, what):
    lines = [line for line in out.decode(errors="replace").split("\n") if line]
    fine = all(json.loads(line).get("jsonrpc") == "2.0" for line in lines)
    check(fine, what + ": stdout holds only protocol messages")
    return [json.loads(line) for line in lines]


def rules(folder):
    """The saved rules, or None if the file is not whole."""
    path = os.path.join(folder, "settings.plist")
    if not os.path.exists(path):
        return []
    try:
        return json.loads(plistlib.load(open(path, "rb")).get("rules", b"[]"))
    except Exception:
        return None


def leftovers(folder):
    return [name for name in os.listdir(folder) if name not in ("settings.plist", "rules.lock")] if os.path.isdir(folder) else []


# 1. SIGKILL of the first process in the middle of a change, then Claude closes the input.
for case, wait in (("killed before it began", 600), ("killed while changing", 0)):
    folder = os.path.join(work, "rules-" + str(wait))
    process = start()
    process.stdin.write(START + call(2, "add_rules", {"folder": folder, "count": 200, "name": "k", "wait": wait}))
    process.stdin.flush()
    time.sleep(0.3)
    process.kill()
    process.stdin.close()
    check(wait_gone(), case + ": the second process ends")
    saved = rules(folder)
    check(saved is not None and not leftovers(folder), case + ": the rules are whole and no temporary file stays (%s saved)" % (len(saved) if saved is not None else "none"))
    if wait:
        check(not saved, case + ": nothing new began after the input closed")

# 2. The input closes while an action runs: what has begun is finished and answered.
folder = os.path.join(work, "rules-closed")
process = start()
process.stdin.write(START + call(2, "add_rules", {"folder": folder, "count": 5, "name": "a", "wait": 200})
                    + call(3, "add_rules", {"folder": folder, "count": 5, "name": "b", "wait": 0}))
process.stdin.close()
out, err = process.communicate(timeout=60)
answers = only_protocol(out, "input closed")
check([answer.get("id") for answer in answers] == [1, 2], "input closed: the call that had begun is answered, the next one never begins")
saved = rules(folder)
check(saved is not None and len(saved) <= 5 and not leftovers(folder), "input closed: the rules are whole, no temporary file")
check(wait_gone(), "input closed: the second process ends")

# 3. SIGINT, then SIGTERM after 100 ms, as Claude Code does: a change that has begun is not cut in half.
folder = os.path.join(work, "rules-signals")
process = start()
process.stdin.write(START + call(2, "add_rules", {"folder": folder, "count": 200, "name": "s", "wait": 100}))
process.stdin.flush()
time.sleep(0.3)
process.send_signal(signal.SIGINT)
time.sleep(0.1)
process.send_signal(signal.SIGTERM)
time.sleep(0.4)
process.kill()
process.stdin.close()
check(wait_gone(), "signals: the second process ends")
saved = rules(folder)
check(saved is not None and not leftovers(folder), "signals: the rules are whole, no temporary file")

# 4. Three writers of the rules at once: two programs and a stand-in for the open app.
folder = os.path.join(work, "rules-shared")
processes = [start() for _ in range(3)]
for number, process in enumerate(processes):
    process.stdin.write(START + call(2, "add_rules", {"folder": folder, "count": 40, "name": "w%d" % number}))
    process.stdin.close()
added = 0
for number, process in enumerate(processes):
    out, err = process.communicate(timeout=120)
    for answer in only_protocol(out, "writer %d" % number):
        added += answer.get("result", {}).get("structuredContent", {}).get("added", 0)
saved = rules(folder) or []
check(added == 120 and len(saved) == 120 and len({rule["app"] for rule in saved}) == 120,
      "three writers: all 120 rules are kept (%d answered, %d saved)" % (added, len(saved)))
check(not leftovers(folder), "three writers: no temporary file")

# 5. Nothing but protocol on stdout, whatever comes in.
process = start()
noise = START + b"not json\n" + bytes(range(256)) + b"\n" + b"\xff\xfe\n" + b"[]\n" + b"{\"jsonrpc\":\"2.0\",\"id\":9,\"method\":\"tools/list\"}\n"
out, err = process.communicate(noise, timeout=30)
only_protocol(out, "noise")

print("%d failed" % len(failures) if failures else "all passed")
sys.exit(1 if failures else 0)
