return {
  name = "apk list outdated packages",
  request = {
    action = "outdated",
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
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk list --upgradable",
      exitCode = 0,
      stdout = "curl-8.10.1-r0 x86_64 {curl} (MIT) [upgradable from: curl-8.9.1-r1]\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk list --upgradable",
    },
    resultCount = 1,
    resultName = "curl",
    resultVersion = "8.9.1-r1",
    events = { "outdated" },
  }
}
