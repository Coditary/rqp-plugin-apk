return {
  name = "apk install local artifact with sudo fallback",
  request = {
    action = "install",
    system = "apk",
    localPath = "/tmp/curl-8.10.1-r0.apk",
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
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
    {
      match = "command -v 'sudo' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "sudo -n apk version >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "sudo -n apk add --allow-untrusted -- '/tmp/curl-8.10.1-r0.apk'",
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
      "command -v 'doas' >/dev/null 2>&1",
      "command -v 'sudo' >/dev/null 2>&1",
      "sudo -n apk version >/dev/null 2>&1",
      "sudo -n apk add --allow-untrusted -- '/tmp/curl-8.10.1-r0.apk'",
    },
    events = { "installed", "success" },
    eventPayloads = {
      installed = "{localTarget=true, path=/tmp/curl-8.10.1-r0.apk}",
      success = "ok",
    },
  }
}
