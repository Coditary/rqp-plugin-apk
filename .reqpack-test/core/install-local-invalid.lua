return {
  name = "apk install local invalid extension",
  request = {
    action = "install",
    system = "apk",
    localPath = "/tmp/curl.tar.gz",
  },
  fakeExec = {
    {
      match = "command -v 'apk' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    }
  },
  expect = {
    success = false,
    commands = {},
    events = { "failed" },
    eventPayloads = {
      failed = "installLocal only supports .apk files",
    },
  }
}
