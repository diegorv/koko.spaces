# Issue 06: raw launch timings

`launchprobe.swift` is the probe that produced the logs (run outside the repository; not part of koko). Build: `swiftc -O launchprobe.swift -o launchprobe`. Usage: `launchprobe <bundle-id> <seconds> -- <launch command...>`; it prints one JSON line per event (`launch`, `process`, `front`, `window`, `frame`, `gone`, `koko-joined`, `end`), `t` in seconds from the launch, frames in top-left coordinates.

`logs/` holds one run per app, as summarized in the Issue's Comments. `chrome.jsonl` is the session restore of 4 windows (`--restore-last-session`); the run without a session (one new window) was overwritten and is only in the Comments.
