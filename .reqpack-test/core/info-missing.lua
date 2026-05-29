return {
  name = "apk info missing package",
  request = {
    action = "info",
    system = "apk",
    prompt = "missing-pkg",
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
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -a -- 'missing-pkg'",
      exitCode = 1,
      stdout = "",
      stderr = "ERROR: missing-pkg: No such package\n",
      success = false,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk policy -- 'missing-pkg'",
      exitCode = 0,
      stdout = "missing-pkg policy:\n",
      stderr = "",
      success = true,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -e -- 'missing-pkg' >/dev/null 2>&1",
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
  },
  expect = {
    success = false,
    commands = {
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -a -- 'missing-pkg'",
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk policy -- 'missing-pkg'",
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -e -- 'missing-pkg' >/dev/null 2>&1",
    },
    resultCount = 0,
    events = { "informed" },
  }
}
