return {
  name = "apk remove package",
  request = {
    action = "remove",
    system = "apk",
    packages = {
      { name = "curl" }
    },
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
      match = "id -u",
      exitCode = 0,
      stdout = "0\n",
      stderr = "",
      success = true,
    },
    {
      match = "apk del -- 'curl'",
      exitCode = 0,
      stdout = "OK: 9 MiB in 3 packages\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "id -u",
      "apk del -- 'curl'",
    },
    events = { "deleted", "success" },
    eventPayloads = {
      success = "ok",
    },
  }
}
