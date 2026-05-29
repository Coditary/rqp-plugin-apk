return {
  name = "apk update all packages",
  request = {
    action = "update",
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
      match = "apk upgrade",
      exitCode = 0,
      stdout = "OK: 15 MiB in 5 packages\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "id -u",
      "apk update",
      "apk upgrade",
    },
    events = { "updated", "success" },
    eventPayloads = {
      updated = "{}",
      success = "ok",
    },
  }
}
