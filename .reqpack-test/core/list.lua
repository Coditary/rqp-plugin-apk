return {
  name = "apk list installed packages",
  request = {
    action = "list",
    system = "apk",
  },
  fakeExec = {
    {
      match = "command -v 'apk' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk list --installed",
      exitCode = 0,
      stdout = "busybox-1.36.1-r16 x86_64 {busybox} (GPL-2.0-only) [installed]\ncurl-8.9.1-r1 x86_64 {curl} (MIT) [installed]\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk list --installed",
    },
    resultCount = 2,
    resultName = "busybox",
    resultVersion = "1.36.1-r16",
    events = { "listed" },
  }
}
