local session = require "projecteuler.session"

describe("projecteuler.session", function()
  it("normalizes raw cookie headers", function()
    local cookie = session.normalize_cookie [[
      Cookie: PHPSESSID=abc123; DYNSRV=foo;
      keep=1
    ]]

    assert.are.same("PHPSESSID=abc123; DYNSRV=foo; keep=1", cookie)
  end)
end)
