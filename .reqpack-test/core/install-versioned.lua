return {
  name = "apk install versioned package with doas",
  request = {
    action = "install",
    system = "apk",
    packages = {
      { name = "curl", version = "8.10.1-r0" }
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
      stdout = "1000\n",
      stderr = "",
      success = true,
    },
    {
      match = "command -v 'doas' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "doas -n apk version >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "doas -n apk add -- 'curl=8.10.1-r0'",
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
      "command -v 'doas' >/dev/null 2>&1",
      "doas -n apk version >/dev/null 2>&1",
      "doas -n apk add -- 'curl=8.10.1-r0'",
    },
    events = { "installed", "success" },
    eventPayloads = {
      success = "ok",
    },
  }
}
