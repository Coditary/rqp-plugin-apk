return {
  name = "apk update selected package",
  request = {
    action = "update",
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
      match = "apk update",
      exitCode = 0,
      stdout = "OK: 12345 distinct packages available\n",
      stderr = "",
      success = true,
    },
    {
      match = "apk upgrade -- 'curl'",
      exitCode = 0,
      stdout = "OK: 12 MiB in 4 packages\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "id -u",
      "apk update",
      "apk upgrade -- 'curl'",
    },
    events = { "updated", "success" },
    eventPayloads = {
      success = "ok",
    },
  }
}
