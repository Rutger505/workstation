-- lua test/globals.lua FILE...: syntax errors and globals that nothing defines
local known = { hl = true, vim = true, Snacks = true, ya = true, cx = true, Command = true, bit = true, unpack = true }
local failed = false

for _, path in ipairs(arg) do
  local chunk, problem = loadfile(path)
  if not chunk then
    print(problem)
    failed = true
  else
    local listing = assert(io.popen("luac -l -p -- '" .. path .. "'"))
    for line in listing:lines() do
      local number, name = line:match('%[(%d+)%].*[GS]ETTABUP.*_ENV "([^"]+)"')
      if name and not known[name] and _G[name] == nil then
        print(path .. ":" .. number .. ": unknown global " .. name)
        failed = true
      end
    end
    assert(listing:close())
  end
end

os.exit(not failed)
